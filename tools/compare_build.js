// Compare the build's generated offset headers with today's IL2CPP dump, and diff the pre-update
// dump (Dec 2) against today's to separate "what the patch changed" from "what the build misses".
const fs = require("node:fs");
const path = require("node:path");

const BASE = "C:/Users/smackd/Desktop/Help/RRTool Public/RRTool_Public_NoKey";
const SRC = `${BASE}/2_src_port`;
const NEW_DUMP = "C:/Users/smackd/Desktop/Help/ROB RUN/offsets.hpp";
const OLD_DUMP_CS = "C:/Users/smackd/Desktop/Help/ROB RUN/DUMPER/LIVE_20261202_1516/dump.cs";
const OUT = "tools/out";
fs.mkdirSync(OUT, { recursive: true });

const hex = (n) => "0x" + n.toString(16).toUpperCase();

// ---------------------------------------------------------------------------
// today's dump: sdk::fields::Class.Field
// ---------------------------------------------------------------------------
const todayFields = new Map(); // Class.Field -> offset
const todayClasses = new Set();
{
  let section = null;
  let cls = null;
  for (const line of fs.readFileSync(NEW_DUMP, "utf8").split(/\r?\n/)) {
    if (/^namespace fields\s*\{/.test(line)) { section = "fields"; continue; }
    if (/^namespace typeinfo\s*\{/.test(line)) { section = "typeinfo"; continue; }
    const c = line.match(/^    namespace ([A-Za-z0-9_]+) \{$/);
    if (c && section === "fields") { cls = c[1]; todayClasses.add(cls); continue; }
    if (/^    \}$/.test(line) && cls) { cls = null; continue; }
    const d = line.match(/inline constexpr std::uintptr_t\s+([A-Za-z0-9_]+)\s*=\s*(0x[0-9A-Fa-f]+)\s*;/);
    if (d && cls) todayFields.set(`${cls}.${d[1]}`, parseInt(d[2], 16));
  }
}
console.log(`today: ${todayFields.size} fields on ${todayClasses.size} classes`);

// ---------------------------------------------------------------------------
// build headers: #define RR_X 0x..u /* path.Class.Field (notes) */
// ---------------------------------------------------------------------------
const build = new Map(); // macro -> {macro, cls, field, value, file, line}
for (const f of ["robrun_offsets.h", "robrun_sdk_offsets.h"]) {
  const text = fs.readFileSync(path.join(SRC, f), "utf8");
  text.split(/\r?\n/).forEach((line, i) => {
    const m = line.match(/^#define\s+(RR_[A-Z0-9_]+)\s+(0x[0-9A-Fa-f]+)u?\s*(?:\/\*\s*([^*]+?)\s*\*\/)?/);
    if (!m) return;
    const note = (m[3] || "").trim();
    const target = note.split(/\s+/)[0];
    const parts = target.split(".");
    if (parts.length < 2) return;
    build.set(m[1], {
      macro: m[1],
      cls: parts[parts.length - 2],
      field: parts[parts.length - 1],
      value: parseInt(m[2], 16),
      file: f,
      line: i + 1,
      note,
    });
  });
}
console.log(`build headers: ${build.size} macros`);

// ---------------------------------------------------------------------------
// source usage
// ---------------------------------------------------------------------------
const usage = new Map();
for (const f of fs.readdirSync(SRC).filter((x) => /\.(c|h|cpp|hpp)$/.test(x))) {
  fs.readFileSync(path.join(SRC, f), "utf8").split(/\r?\n/).forEach((code, i) => {
    for (const m of code.matchAll(/\bRR_[A-Z0-9_]+/g)) {
      if (!usage.has(m[0])) usage.set(m[0], []);
      usage.get(m[0]).push({ file: f, line: i + 1, code: code.trim().slice(0, 140) });
    }
  });
}

// ---------------------------------------------------------------------------
// build vs today
// ---------------------------------------------------------------------------
const buildDiff = { changed: [], missing: [], renamed: [], ok: 0, unresolved: [] };
const normName = (s) => s.replace(/^<(.*)>k__BackingField$/, "$1");

for (const [macro, b] of build) {
  const key = `${b.cls}.${b.field}`;
  if (todayFields.has(key)) {
    const now = todayFields.get(key);
    const row = { ...b, key, now, delta: now - b.value, usage: usage.get(macro) || [] };
    if (now !== b.value) buildDiff.changed.push(row);
    else buildDiff.ok++;
    continue;
  }
  // maybe the field is still there under the dump's duplicate-name suffix (_1, _2) or backing name
  const candidates = [...todayFields.keys()].filter(
    (k) => k.startsWith(b.cls + ".") && normName(k.split(".")[1]) === normName(b.field),
  );
  const anyField = [...todayFields.keys()].filter((k) => k.startsWith(b.cls + "."));
  if (candidates.length) {
    const k = candidates[0];
    buildDiff.renamed.push({ ...b, key, foundAs: k, now: todayFields.get(k), usage: usage.get(macro) || [] });
  } else if (anyField.length) {
    buildDiff.missing.push({ ...b, key, classFields: anyField.length, usage: usage.get(macro) || [] });
  } else {
    buildDiff.unresolved.push({ ...b, key, usage: usage.get(macro) || [] });
  }
}

// ---------------------------------------------------------------------------
// Dec 2 dump.cs vs today: what the patch changed league-wide
// ---------------------------------------------------------------------------
const oldFields = new Map();
const oldClasses = new Set();
{
  const lines = fs.readFileSync(OLD_DUMP_CS, "utf8").split(/\r?\n/);
  const nsStack = [];
  let cls = null;
  let depth = 0;
  let pendingCls = null;
  for (const line of lines) {
    const ns = line.match(/^namespace ([\w.]+)$/);
    if (ns) { nsStack.push(ns[1]); pendingCls = null; continue; }
    const cd = line.match(/^public (?:sealed |abstract |static |readonly )*(?:class|struct|enum|interface) ([\w.]+)/);
    if (cd && line.includes("TypeDefIndex")) {
      const simple = cd[1].split(".").pop();
      pendingCls = simple;
      oldClasses.add(simple);
      cls = simple;
      depth = 0;
      continue;
    }
    if (pendingCls && line.trim() === "{") { pendingCls = null; depth = 1; continue; }
    if (cls) {
      const fd = line.match(/^\t.*?([A-Za-z0-9_<>`]+); \/\/ (0x[0-9A-Fa-f]+)$/);
      if (fd) {
        const name = normName(fd[1]);
        const key = `${cls}.${name}`;
        if (!oldFields.has(key)) oldFields.set(key, parseInt(fd[2], 16));
      }
    }
  }
}
console.log(`dec2 dump: ${oldFields.size} fields on ${oldClasses.size} classes`);

const patch = { changed: [], added: [], removed: [], classAdded: [], totals: {} };
for (const [key, now] of todayFields) {
  if (!oldFields.has(key)) { patch.added.push({ key, now }); continue; }
  const was = oldFields.get(key);
  if (was !== now) patch.changed.push({ key, was, now, delta: now - was });
}
for (const [key, was] of oldFields) if (!todayFields.has(key)) patch.removed.push({ key, was });
for (const c of todayClasses) if (!oldClasses.has(c)) patch.classAdded.push(c);

patch.changed.sort((a, b) => a.key.localeCompare(b.key));
patch.added.sort((a, b) => a.key.localeCompare(b.key));

// ---------------------------------------------------------------------------
// interesting slices
// ---------------------------------------------------------------------------
const watched = [
  "WorldModel", "WorldEntitiesModel", "BattleCharacterModel", "BattleCharacterData",
  "BattleCharacterCommonData", "BattleCharacterPrivateData", "BattleCharacterPublicData",
  "BattleCharacterStateModel", "BattleCameraModel", "WeaponModel", "CrouchModel",
  "BattleStanceModel", "PlayerBattleModel", "HealthModel", "TransformModel",
  "CharacterTransformModel", "CharacterReplicatedTransformModel", "BlindedStateModel",
  "PrimitiveModel", "BasePrimitiveData", "VehicleModel", "ContainerModel",
];
const watchedAdded = patch.added.filter((r) => watched.includes(r.key.split(".")[0]));
const watchedRemoved = patch.removed.filter((r) => watched.includes(r.key.split(".")[0]));
const watchedChanged = patch.changed.filter((r) => watched.includes(r.key.split(".")[0]));
const gameClasses = patch.classAdded.filter((c) => /^(Battle|World|Weapon|Vehicle|Player|Inventory|Item|Map|Building|Npc|Loot|Shop|Project|Skin|Container|Hitbox|Damage)/.test(c));

fs.writeFileSync(`${OUT}/update_diff.json`, JSON.stringify({
  meta: {
    newDump: NEW_DUMP,
    oldDump: OLD_DUMP_CS,
    buildHeaders: ["robrun_offsets.h", "robrun_sdk_offsets.h"],
  },
  buildVsToday: {
    changed: buildDiff.changed, missing: buildDiff.missing, renamed: buildDiff.renamed,
    unresolved: buildDiff.unresolved, ok: buildDiff.ok,
  },
  patch: {
    totals: {
      fieldsToday: todayFields.size, fieldsBefore: oldFields.size,
      changed: patch.changed.length, added: patch.added.length, removed: patch.removed.length,
      classesToday: todayClasses.size, classesBefore: oldClasses.size, classesAdded: patch.classAdded.length,
    },
    watchedAdded, watchedRemoved, watchedChanged,
    gameClassesAdded: gameClasses,
    changed: patch.changed, added: patch.added, removed: patch.removed, classAdded: patch.classAdded,
  },
}, null, 1));

console.log("\n=== BUILD vs TODAY ===");
console.log(`ok ${buildDiff.ok}, changed ${buildDiff.changed.length}, missing ${buildDiff.missing.length}, renamed ${buildDiff.renamed.length}, unresolved-class ${buildDiff.unresolved.length}`);
for (const r of buildDiff.changed) console.log(`  CHANGED ${r.macro.padEnd(28)} ${r.key.padEnd(56)} ${hex(r.value)} -> ${hex(r.now)} (${r.delta > 0 ? "+" : ""}${r.delta}) use:${r.usage.length}`);
for (const r of buildDiff.missing) console.log(`  MISSING ${r.macro.padEnd(28)} ${r.key.padEnd(56)} was ${hex(r.value)} (class has ${r.classFields} fields) use:${r.usage.length}`);
for (const r of buildDiff.renamed) console.log(`  RENAMED ${r.macro.padEnd(28)} ${r.key.padEnd(56)} -> ${r.foundAs} @ ${hex(r.now)}`);
for (const r of buildDiff.unresolved) console.log(`  NO CLASS ${r.macro.padEnd(28)} ${r.key.padEnd(56)} use:${r.usage.length}`);

console.log("\n=== PATCH (Dec 2 -> today) ===");
console.log(JSON.stringify({
  fieldsToday: todayFields.size, fieldsBefore: oldFields.size,
  changed: patch.changed.length, added: patch.added.length, removed: patch.removed.length,
  classesToday: todayClasses.size, classesBefore: oldClasses.size, classesAdded: patch.classAdded.length,
}, null, 1));
console.log(`watched: changed ${watchedChanged.length}, added ${watchedAdded.length}, removed ${watchedRemoved.length}`);
for (const r of watchedAdded) console.log(`  + ${r.key} ${hex(r.now)}`);
for (const r of watchedRemoved) console.log(`  - ${r.key} ${hex(r.was)}`);
for (const r of watchedChanged) console.log(`  ~ ${r.key} ${hex(r.was)} -> ${hex(r.now)} (${r.delta > 0 ? "+" : ""}${r.delta})`);
