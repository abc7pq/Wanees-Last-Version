# Database backup — 29 Nov 2026, 08:28

Two files from the local PostgreSQL database `wanees` (localhost:5432, user `wanees`):

| File | What it holds |
|---|---|
| `wanees-full-20261129-0828.dump` | The whole database: all 5 schemas (`public`, `wanees_v11`, `wanees_final`, `wanees_v04`, `qa_e2e`) in pg_dump custom format. Restore with `pg_restore`. |
| `wanees_v11-20261129-0828.sql` | Only `wanees_v11`, the schema this project uses (`DATABASE_URL` … `?schema=wanees_v11`), as plain SQL you can read or run with `psql`. |

Checked when it was made: all 39 `wanees_v11` tables have the same row count in the dump as in the live database (1,298 rows).

Organizer logins for the restored data are in [../CREDENTIALS.md](../CREDENTIALS.md). The database password is not in these files. It is in `DATABASE_URL` in `.env`, `app/.env.local` and `admin/.env.local`.

## Restore

PostgreSQL 17 client tools are in `C:\Program Files\PostgreSQL\17\bin`.

Into an empty database (needs a user that can create databases):

```powershell
& "C:\Program Files\PostgreSQL\17\bin\createdb.exe" -h localhost -U postgres wanees
& "C:\Program Files\PostgreSQL\17\bin\pg_restore.exe" -h localhost -U postgres -d wanees --no-owner --no-privileges wanees-full-20261129-0828.dump
```

Only the project schema, into an existing database:

```powershell
& "C:\Program Files\PostgreSQL\17\bin\psql.exe" -h localhost -U wanees -d wanees -f wanees_v11-20261129-0828.sql
```

The plain SQL creates the `wanees_v11` schema, so drop or rename an existing `wanees_v11` first.

## Run the copy

The env files in this folder point at the same local database, so the copy runs as is:

```powershell
npm --prefix app start      # visitor app  → http://localhost:3100
npm --prefix admin start    # organizer app → http://localhost:3200
```
