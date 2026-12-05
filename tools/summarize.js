// Honest digest: restrict added/removed to classes that exist in both dumps, so class-name
// collisions and generics do not inflate the numbers.
const fs = require("node:fs");

const NEW_DUMP = "C:/Users/smackd/Desktop/Help/ROB RUN/offsets.hpp";
const OLD_DUMP_CS = "C:/Users/smackd/Desktop/Help/ROB RUN/DUMPER/LIVE_20261202_1516/dump.cs";
const j = JSON.parse(fs.readFileSync("tools/out/update_diff.json", "utf8"));
const norm = (s) => s.replace(/^<(.*)>k__BackingField$/, "$1");

// today's class names
const today = new Set();
{
  let section = null;
  for (const line of fs.readFileSync(NEW_DUMP, "utf8").split(/\r?\n/)) {
    if (/^namespace fields\s*\{/.test(line)) { section = "fields"; continue; }
    if (/^namespace typeinfo\s*\{/.test(line)) { section = "typeinfo"; continue; }
    if (section !== "fields") continue;
    const c = line.match(/^    namespace ([A-Za-z0-9_]+) \{$/);
    if (c) today.add(c[1]);
  }
}

// yesterday's class names
const before = new Set();
for (const line of fs.readFileSync(OLD_DUMP_CS, "utf8").split(/\r?\n/)) {
  const cd = line.match(/^public (?:sealed |abstract |static |readonly )*(?:class|struct|enum|interface) ([\w.]+)/);
  if (cd && line.includes("TypeDefIndex")) before.add(cd[1].split(".").pop());
}
void norm;

const shared = new Set([...today].filter((c) => before.has(c)));
const cls = (r) => r.key.split(".")[0];

const addedShared = j.patch.added.filter((r) => shared.has(cls(r)));
const removedShared = j.patch.removed.filter((r) => shared.has(cls(r)));

const group = (rows) => {
  const m = new Map();
  for (const r of rows) m.set(cls(r), (m.get(cls(r)) || 0) + 1);
  return [...m.entries()].sort((a, b) => b[1] - a[1]);
};

const changedByClass = group(j.patch.changed);
const addedByClass = group(addedShared);
const removedByClass = group(removedShared);

const out = {
  classCounts: { today: today.size, before: before.size, shared: shared.size },
  fieldCounts: {
    today: j.patch.totals.fieldsToday,
    before: j.patch.totals.fieldsBefore,
    changed: j.patch.changed.length,
    addedShared: addedShared.length,
    removedShared: removedShared.length,
    addedRaw: j.patch.added.length,
    removedRaw: j.patch.removed.length,
  },
  changedByClass,
  addedByClass: addedByClass.slice(0, 40),
  removedByClass: removedByClass.slice(0, 40),
  newGameClasses: j.patch.gameClassesAdded,
};
fs.writeFileSync("tools/out/summary.json", JSON.stringify(out, null, 1));

console.log(JSON.stringify(out.classCounts), JSON.stringify(out.fieldCounts));
console.log("\nchanged by class:", changedByClass.length, "classes");
for (const [c, n] of changedByClass.slice(0, 30)) console.log(`  ${c.padEnd(44)}${n}`);
console.log("\nadded (shared classes) by class:");
for (const [c, n] of addedByClass.slice(0, 20)) console.log(`  ${c.padEnd(44)}${n}`);
console.log("\nremoved (shared classes) by class:");
for (const [c, n] of removedByClass.slice(0, 20)) console.log(`  ${c.padEnd(44)}${n}`);
