// Diff the new IL2CPP dump (offsets.hpp) against the offset sets the current build was generated
// from, and map every macro to where the source uses it.
const fs = require("node:fs");
const path = require("node:path");

const NEW_DUMP = "C:/Users/smackd/Desktop/Help/ROB RUN/offsets.hpp";
const BASE = "C:/Users/smackd/Desktop/Help/RRTool Public/RRTool_Public_NoKey";
const OLD_JSON = `${BASE}/offsets/robrun_offsets.json`;
const OLD_SDK = `${BASE}/offsets/robrun_sdk_offsets.json`;
const HEADER = `${BASE}/2_src_port/robrun_offsets.h`;
const SRC_DIR = `${BASE}/2_src_port`;

// ---------------------------------------------------------------------------
// parse the dump
// ---------------------------------------------------------------------------
const lines = fs.readFileSync(NEW_DUMP, "utf8").split(/\r?\n/);
const typeinfo = new Map();
const fields = new Map(); // "Class.Field" -> offset
let section = null;
let curClass = null;

const declRe = /^\s*inline constexpr std::uintptr_t\s+([A-Za-z0-9_]+)\s*=\s*(0x[0-9A-Fa-f]+)\s*;/;

for (const line of lines) {
  if (/^namespace fields\s*\{/.test(line)) { section = "fields"; continue; }
  if (/^namespace typeinfo\s*\{/.test(line)) { section = "typeinfo"; continue; }
  const cls = line.match(/^    namespace ([A-Za-z0-9_]+) \{$/);
  if (cls && section === "fields") { curClass = cls[1]; continue; }
  if (/^    \}$/.test(line) && curClass) { curClass = null; continue; }
  const d = line.match(declRe);
  if (!d) continue;
  const value = parseInt(d[2], 16);
  if (section === "typeinfo") typeinfo.set(d[1], value);
  else if (section === "fields" && curClass) fields.set(`${curClass}.${d[1]}`, value);
}

console.log(`parsed: ${typeinfo.size} typeinfo, ${fields.size} fields, ${new Set([...fields.keys()].map(k => k.split(".")[0])).size} classes`);

// ---------------------------------------------------------------------------
// old offset sets
// ---------------------------------------------------------------------------
const oldA = JSON.parse(fs.readFileSync(OLD_JSON, "utf8"));
const oldB = JSON.parse(fs.readFileSync(OLD_SDK, "utf8"));
const headerText = fs.readFileSync(HEADER, "utf8");

const headerDefines = new Map();
for (const m of headerText.matchAll(/^#define (RR_[A-Z0-9_]+)\s+(0x[0-9A-Fa-f]+)u/g)) {
  headerDefines.set(m[1], parseInt(m[2], 16));
}

const old = new Map(); // macro -> { macro, cls, field, value, origin }
for (const [macro, e] of Object.entries(oldA.fields || {})) {
  old.set(macro, { macro, cls: e.class, field: e.field, value: e.value, decl: e.declaration, origin: "robrun_offsets.json" });
}
for (const [macro, e] of Object.entries(oldB.fields || {})) {
  const cls = String(e.type || "").split(".").pop();
  if (old.has(macro)) {
    const prev = old.get(macro);
    old.set(macro, { ...prev, sdk: { cls, field: e.field, value: e.offset, size: e.instance_size, decl: e.declaration } });
  } else {
    old.set(macro, { macro, cls, field: e.field, value: e.offset, decl: e.declaration, size: e.instance_size, origin: "robrun_sdk_offsets.json" });
  }
}
console.log(`old offsets: ${old.size} (${Object.keys(oldA.fields || {}).length} + ${Object.keys(oldB.fields || {}).length})`);

// ---------------------------------------------------------------------------
// source usage per macro
// ---------------------------------------------------------------------------
const srcFiles = fs.readdirSync(SRC_DIR).filter((f) => /\.(c|h|cpp|hpp)$/.test(f));
const usage = new Map(); // macro -> [{file, line, code}]
for (const f of srcFiles) {
  const text = fs.readFileSync(path.join(SRC_DIR, f), "utf8");
  text.split(/\r?\n/).forEach((code, i) => {
    for (const m of code.matchAll(/\bRR_[A-Z0-9_]+/g)) {
      const macro = m[0];
      if (!usage.has(macro)) usage.set(macro, []);
      usage.get(macro).push({ file: f, line: i + 1, code: code.trim().slice(0, 150) });
    }
  });
}
console.log(`usage index: ${usage.size} macros referenced in ${srcFiles.length} files`);

// ---------------------------------------------------------------------------
// compare
// ---------------------------------------------------------------------------
const result = { changed: [], unchanged: [], missing: [], moved: [], newFields: [], sizeChanges: [] };

for (const [macro, o] of old) {
  const key = `${o.cls}.${o.field}`;
  if (!fields.has(key)) {
    result.missing.push({ macro, key, old: o.value, decl: o.decl, usage: usage.get(macro) || [] });
    continue;
  }
  const now = fields.get(key);
  const row = { macro, key, old: o.value, new: now, delta: now - o.value, decl: o.decl, usage: usage.get(macro) || [] };
  if (now !== o.value) result.changed.push(row);
  else result.unchanged.push(row);
}

result.changed.sort((a, b) => a.macro.localeCompare(b.macro));

// watched gameplay classes: what appeared / what moved
const watched = [
  "WorldModel", "WorldEntitiesModel", "BattleCharacterModel", "BattleCharacterData",
  "BattleCharacterCommonData", "BattleCharacterPrivateData", "BattleCharacterPublicData",
  "BattleCharacterStateModel", "BattleCameraModel", "WeaponModel", "CrouchModel",
  "BattleStanceModel", "PlayerBattleModel", "HealthModel", "TransformModel",
  "CharacterTransformModel", "CharacterReplicatedTransformModel", "BlindedStateModel",
  "PrimitiveModel", "BasePrimitiveData", "VehicleModel", "ContainerModel",
];
const oldKeysByClass = new Map();
for (const o of old.values()) {
  if (!oldKeysByClass.has(o.cls)) oldKeysByClass.set(o.cls, new Set());
  oldKeysByClass.get(o.cls).add(o.field);
}
for (const cls of watched) {
  const oldFields = oldKeysByClass.get(cls) || new Set();
  const nowFields = [...fields.keys()].filter((k) => k.startsWith(cls + ".")).map((k) => k.split(".")[1]);
  for (const f of nowFields) {
    if (!oldFields.has(f)) result.newFields.push({ cls, field: f, offset: fields.get(`${cls}.${f}`) });
  }
}

// instance_size changes between the two dumps (only classes present in the sdk file)
for (const [macro, e] of Object.entries(oldB.fields || {})) {
  const declCls = String(e.type || "").split(".").pop();
  void declCls;
  void macro;
}

// typeinfo churn: how many of today's types are ones the old build knew about
const oldTypeinfoNames = new Set();
for (const o of old.values()) void o;

// ---------------------------------------------------------------------------
// write outputs
// ---------------------------------------------------------------------------
fs.mkdirSync("tools/out", { recursive: true });
fs.writeFileSync("tools/out/offsets_diff.json", JSON.stringify({
  summary: { oldSets: old.size, changed: result.changed.length, unchanged: result.unchanged.length, missing: result.missing.length },
  ...result,
}, null, 1));

const line = (r) => `| \`${r.macro}\` | ${r.key} | 0x${r.old.toString(16).toUpperCase()} | 0x${r.new.toString(16).toUpperCase()} | ${r.delta > 0 ? "+" : ""}0x${Math.abs(r.delta).toString(16).toUpperCase()} |`;
let md = `# Offset diff: new dump vs build\n\n`;
md += `changed ${result.changed.length} / unchanged ${result.unchanged.length} / missing ${result.missing.length}\n\n| macro | class.field | old | new | delta |\n|---|---|---|---|---|\n`;
md += result.changed.map(line).join("\n");
if (result.missing.length) {
  md += `\n\n## Missing from the new dump\n\n| macro | class.field | old |\n|---|---|---|\n`;
  md += result.missing.map((r) => `| \`${r.macro}\` | ${r.key} | 0x${r.old.toString(16)} |`).join("\n");
}
md += `\n\n## New fields on watched classes\n\n| class | field | offset |\n|---|---|---|\n`;
md += result.newFields.map((r) => `| ${r.cls} | ${r.field} | 0x${r.offset.toString(16)} |`).join("\n");
fs.writeFileSync("tools/out/offsets_diff.md", md);

console.log(`\nRESULT: ${result.changed.length} changed, ${result.unchanged.length} unchanged, ${result.missing.length} missing, ${result.newFields.length} new watched fields`);
console.log("\nchanged:");
for (const r of result.changed) console.log(`  ${r.macro.padEnd(30)} ${r.key.padEnd(58)} 0x${r.old.toString(16)} -> 0x${r.new.toString(16)} (${r.delta > 0 ? "+" : ""}${r.delta}) used:${r.usage.length}`);
console.log("\nmissing:");
for (const r of result.missing) console.log(`  ${r.macro.padEnd(30)} ${r.key} (old 0x${r.old.toString(16)}) used:${r.usage.length}`);
