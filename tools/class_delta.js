// Per-class field list delta for the classes whose layouts moved, so the report can say what
// was inserted or removed rather than just "everything shifted by 8".
const fs = require("node:fs");
const NEW_DUMP = "C:/Users/smackd/Desktop/Help/ROB RUN/offsets.hpp";
const OLD_DUMP_CS = "C:/Users/smackd/Desktop/Help/ROB RUN/DUMPER/LIVE_20261202_1516/dump.cs";
const CLASSES = process.argv.slice(2);
const norm = (s) => s.replace(/^<(.*)>k__BackingField$/, "$1");
const hex = (n) => "0x" + n.toString(16).toUpperCase();

const today = new Map();
{
  let section = null, cls = null;
  for (const line of fs.readFileSync(NEW_DUMP, "utf8").split(/\r?\n/)) {
    if (/^namespace fields\s*\{/.test(line)) section = "fields";
    else if (/^namespace typeinfo\s*\{/.test(line)) section = "typeinfo";
    else if (section === "fields") {
      const c = line.match(/^    namespace ([A-Za-z0-9_]+) \{$/);
      if (c) { cls = c[1]; continue; }
      if (/^    \}$/.test(line)) { cls = null; continue; }
      const d = line.match(/inline constexpr std::uintptr_t\s+([A-Za-z0-9_]+)\s*=\s*(0x[0-9A-Fa-f]+)\s*;/);
      if (d && cls) today.set(`${cls}.${d[1]}`, parseInt(d[2], 16));
    }
  }
}

const before = new Map();
{
  let cls = null;
  for (const line of fs.readFileSync(OLD_DUMP_CS, "utf8").split(/\r?\n/)) {
    const cd = line.match(/^public (?:sealed |abstract |static |readonly )*(?:class|struct|enum|interface) ([\w.]+)/);
    if (cd && line.includes("TypeDefIndex")) { cls = cd[1].split(".").pop(); continue; }
    if (!cls) continue;
    const fd = line.match(/^\t.*?([A-Za-z0-9_<>`]+); \/\/ (0x[0-9A-Fa-f]+)$/);
    if (fd) {
      const key = `${cls}.${norm(fd[1])}`;
      if (!before.has(key)) before.set(key, parseInt(fd[2], 16));
    }
  }
}

for (const c of CLASSES) {
  const nowKeys = [...today.keys()].filter((k) => k.startsWith(c + "."));
  const wasKeys = [...before.keys()].filter((k) => k.startsWith(c + "."));
  const added = nowKeys.filter((k) => !before.has(k));
  const removed = wasKeys.filter((k) => !today.has(k));
  console.log(`\n== ${c}: ${wasKeys.length} fields before, ${nowKeys.length} now ==`);
  if (added.length) {
    console.log("  inserted:");
    for (const k of added) console.log(`    + ${k.slice(c.length + 1).padEnd(46)} ${hex(today.get(k))}`);
  }
  if (removed.length) {
    console.log("  dropped:");
    for (const k of removed) console.log(`    - ${k.slice(c.length + 1).padEnd(46)} ${hex(before.get(k))}`);
  }
}
