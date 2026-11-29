#!/usr/bin/env bash
# Build and switch to the current origin/main on the Hetzner host, then prune old releases.
# Run as root: bash deploy/hetzner/deploy.sh   (KEEP=3 by default; set PROTECT="sha1 sha2" to never delete those)
set -euo pipefail
RUNTIME=/srv/wanees-runtime
SRC=$RUNTIME/src/Wanees-Last-Version
KEEP=${KEEP:-3}
PROTECT=${PROTECT:-}

cd "$SRC" && git fetch -q origin && git checkout -q origin/main
SHA=$(git rev-parse HEAD); R=$RUNTIME/releases/$SHA
echo "deploying $SHA"
if [ ! -f "$R/app/.next/BUILD_ID" ] || [ ! -f "$R/admin/.next/BUILD_ID" ]; then
  rm -rf "$R"; mkdir -p "$R"; git archive HEAD | tar -x -C "$R"; chown -R wanees:wanees "$R"
  sudo -u wanees env -i HOME=/tmp/wanees-build-home TMPDIR=/tmp/wanees-build-tmp PATH=/opt/wanees-node/bin:/usr/bin:/bin \
    NEXT_PUBLIC_APP_URL=https://wanees.win ADMIN_APP_URL=https://admin.wanees.win WANEES_ORGANIZATION_SLUG=wanees-demo NEXT_TELEMETRY_DISABLED=1 \
    bash -c "mkdir -p \$HOME \$TMPDIR && cd '$R' && npm ci --no-audit --no-fund --loglevel=error && npm --prefix app ci --no-audit --no-fund --loglevel=error \
      && npm --prefix admin ci --no-audit --no-fund --loglevel=error && npm run db:generate --silent \
      && npm --prefix app run build >/tmp/wanees-build-app.log 2>&1 && npm --prefix admin run build >/tmp/wanees-build-admin.log 2>&1"
fi

PREVIOUS=$(readlink -f $RUNTIME/current || true)
ln -sfn "$R" $RUNTIME/current.new && mv -Tf $RUNTIME/current.new $RUNTIME/current
systemctl restart wanees-web@app wanees-web@admin
for i in $(seq 1 60); do curl -sf -o /dev/null http://127.0.0.1:3100/api/health && curl -sf -o /dev/null http://127.0.0.1:3200/api/health && break; sleep 1; done
if ! curl -sf -o /dev/null http://127.0.0.1:3100/api/health; then
  echo "health check failed, rolling back to $PREVIOUS"
  [ -n "$PREVIOUS" ] && ln -sfn "$PREVIOUS" $RUNTIME/current.new && mv -Tf $RUNTIME/current.new $RUNTIME/current && systemctl restart wanees-web@app wanees-web@admin
  exit 1
fi
echo "live: $SHA"

# Prune: keep the newest $KEEP releases, always the live one, the previous one and anything in PROTECT.
cd $RUNTIME/releases
ls -1t | tail -n +$((KEEP + 1)) | while read -r old; do
  case " $PROTECT $(basename "$R") $(basename "${PREVIOUS:-x}") " in *" $old "*) continue ;; esac
  echo "removing old release $old"; rm -rf "$old"
done
df -h / | tail -1
