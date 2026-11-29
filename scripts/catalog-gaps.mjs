// Knowledge-base gap report for an event catalog (persona v9 «destination awareness»).
//
// The guide treats every zone as its own place: where to eat, where to sit with a coffee, what to buy,
// where to take a photo. This report lists, per zone, which of those the published catalog has no
// record for, and which activities have a description too thin to picture, so the organizer can fill
// them in. It never fills a gap itself: the assistant stays on published records.
//
// Usage:
//   node scripts/catalog-gaps.mjs [catalog.json] [--json=report.json] [--strict]
//   default catalog: app/data/boulevard_world_2026.json. --strict exits 1 when a zone has no place to eat.
import { readFileSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

const positional = process.argv.slice(2).filter((arg) => !arg.startsWith("--"));
const flag = (name) => process.argv.find((arg) => arg.startsWith(`--${name}=`))?.split("=").slice(1).join("=");
const path = positional[0] ?? fileURLToPath(new URL("../app/data/boulevard_world_2026.json", import.meta.url));
const catalog = JSON.parse(readFileSync(path, "utf8"));

const CAFE = /قهوة|كافيه|كوفي|مقهى|café|cafe|coffee|حلويات|حلا|شوكولات/i;
const PHOTO = /تصوير|صور|photo/i;
const tagsOf = (activity) => [...(activity.tags ?? []), ...(activity.interests ?? [])];
const text = (activity) => `${activity.name} ${activity.name_en ?? ""} ${activity.description ?? ""}`;
/** Same rule as app/lib/proactive-guide.ts thinDescription: short, or the generic catalog line. */
const thin = (description) => {
  const value = (description ?? "").trim();
  return value.length < 20 || /^(?:مطعم ومأكولات|محلات|متجر|نشاط) في منطقة/.test(value);
};

const kinds = {
  food: { label: "مطاعم وأكل", has: (a) => a.type === "food" || tagsOf(a).includes("أكل") },
  cafe: { label: "مقهى أو حلويات", has: (a) => (a.type === "food" || tagsOf(a).includes("أكل")) && CAFE.test(text(a)) },
  shopping: { label: "محلات وتسوّق", has: (a) => a.type === "shopping" || tagsOf(a).includes("تسوق") },
  photo: { label: "زاوية تصوير", has: (a) => tagsOf(a).includes("تصوير") || PHOTO.test(a.name) },
};

const zones = catalog.zones.map((zone) => {
  const here = catalog.activities.filter((activity) => activity.zone === zone.id);
  const missing = Object.entries(kinds).filter(([, kind]) => !here.some(kind.has)).map(([key]) => key);
  const genericFood = here.filter((activity) => activity.type === "food" && /^مطاعم /.test(activity.name)).map((activity) => activity.id);
  return { id: zone.id, name: zone.name, activities: here.length, missing, genericFood };
});
const thinDescriptions = catalog.activities.filter((activity) => thin(activity.description)).map((activity) => ({ id: activity.id, name: activity.name, description: activity.description ?? "" }));
const unknownPrice = catalog.activities.filter((activity) => activity.price_known === false || activity.price == null).map((activity) => activity.id);
const noEnglish = catalog.activities.filter((activity) => !activity.name_en).map((activity) => activity.id);

console.log(`Catalog gaps: ${catalog.site?.name ?? path}`);
console.log(`${catalog.zones.length} zones, ${catalog.activities.length} activities\n`);
for (const zone of zones) {
  if (!zone.missing.length && !zone.genericFood.length) continue;
  const parts = [
    zone.missing.length ? `no ${zone.missing.map((key) => kinds[key].label).join("، ")}` : null,
    zone.genericFood.length ? `food is one generic record (${zone.genericFood.join(", ")}): no dishes or named restaurants` : null,
  ].filter(Boolean);
  console.log(`- ${zone.name} (${zone.id}, ${zone.activities} activities): ${parts.join("; ")}`);
}
const totals = Object.fromEntries(Object.keys(kinds).map((key) => [key, zones.filter((zone) => zone.missing.includes(key)).length]));
console.log(`\nZones without: ${Object.entries(totals).map(([key, count]) => `${kinds[key].label} ${count}/${zones.length}`).join(" · ")}`);
console.log(`Thin or generic descriptions: ${thinDescriptions.length}/${catalog.activities.length} activities (the guide describes these from type, tags and zone)`);
if (unknownPrice.length) console.log(`Unknown price: ${unknownPrice.length} (${unknownPrice.slice(0, 10).join(", ")}${unknownPrice.length > 10 ? ", …" : ""})`);
if (noEnglish.length) console.log(`No English name: ${noEnglish.length}`);

const jsonPath = flag("json");
if (jsonPath) {
  writeFileSync(jsonPath, JSON.stringify({ catalog: catalog.site?.name ?? path, at: new Date().toISOString(), zones, totals, thinDescriptions, unknownPrice, noEnglish }, null, 2));
  console.log(`report: ${jsonPath}`);
}
if (process.argv.includes("--strict") && totals.food > 0) process.exitCode = 1;
