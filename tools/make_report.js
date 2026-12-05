// Render the diff data into markdown tables for the report.
const fs = require("node:fs");
const j = JSON.parse(fs.readFileSync("tools/out/update_diff.json", "utf8"));
const s = JSON.parse(fs.readFileSync("tools/out/summary.json", "utf8"));
const hex = (n) => "0x" + n.toString(16).toUpperCase();
const signed = (d) => (d > 0 ? "+" + d : String(d));

// changed offsets grouped by class, sorted by new offset
const byClass = new Map();
for (const r of j.patch.changed) {
  const [cls] = r.key.split(".");
  if (!byClass.has(cls)) byClass.set(cls, []);
  byClass.get(cls).push(r);
}
const classOrder = [...byClass.entries()].sort((a, b) => b[1].length - a[1].length || a[0].localeCompare(b[0]));

let md = "";
for (const [cls, rows] of classOrder) {
  rows.sort((a, b) => a.now - b.now);
  md += `### ${cls} (${rows.length})\n\n| field | before | after | delta |\n|---|---|---|---|\n`;
  for (const r of rows) {
    md += `| ${r.key.slice(cls.length + 1)} | ${hex(r.was)} | ${hex(r.now)} | ${signed(r.delta)} |\n`;
  }
  md += "\n";
}
fs.writeFileSync("tools/out/changed_tables.md", md);

// new gameplay classes, bucketed by subsystem for readability
const buckets = {
  "Vehicles": /^Vehicle/,
  "Weapons": /^Weapon/,
  "Loot / containers": /^(Loot|Container|BuildingLoot)/,
  "Inventory": /^Inventory/,
  "Battle / party / modes": /^(Battle|PlayerRole|PlayerRoles|PlayerBox|PlayerHull|PlayerPlayer|PlayerTerrain|PlayerTriangle|PlayerContext)/,
  "Map": /^Map/,
  "Skins / shop": /^(Skin|ShopPack|Skins)/,
  "Misc": /./,
};
let cls_md = "";
const used = new Set();
for (const [label, re] of Object.entries(buckets)) {
  const list = j.patch.gameClassesAdded.filter((c) => !used.has(c) && re.test(c));
  list.forEach((c) => used.add(c));
  if (!list.length) continue;
  cls_md += `**${label}** (${list.length}): ${list.map((c) => `\`${c}\``).join(", ")}\n\n`;
}
fs.writeFileSync("tools/out/new_classes.md", cls_md);

console.log("changed classes:", classOrder.length, "rows:", j.patch.changed.length);
console.log("changed_tables.md bytes:", md.length, "| new_classes.md bytes:", cls_md.length);
console.log("summary:", JSON.stringify(s.fieldCounts));
