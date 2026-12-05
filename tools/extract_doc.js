// Extract the embedded overlay document whole, plus byte offsets for patching.
const fs = require("node:fs");
const path = require("node:path");

const BIN = "loader files/RobRunPort.exe";
const OUT = "tools/extracted";
fs.mkdirSync(OUT, { recursive: true });

const data = fs.readFileSync(BIN);
const isText = (b) => b === 9 || b === 10 || b === 13 || (b >= 32 && b <= 126) || b >= 0x80;

// collect maximal text runs, allowing high bytes (UTF-8 continuation of em dashes etc.)
const runs = [];
let start = -1;
for (let i = 0; i <= data.length; i++) {
  const ok = i < data.length && isText(data[i]);
  if (ok && start < 0) start = i;
  if (!ok && start >= 0) {
    if (i - start >= 200) runs.push([start, i]);
    start = -1;
  }
}
console.log("runs>=200:", runs.length);

const pick = (needle) => runs.find(([a, b]) => data.subarray(a, b).toString("utf8").includes(needle));

// main document: from the run containing "<style", walk back to a run holding "<!DOCTYPE" or "<html"
const styleRun = pick("<style");
console.log("style run:", styleRun, "0x" + styleRun[0].toString(16));
const idx = runs.indexOf(styleRun);
for (let j = idx; j >= Math.max(0, idx - 6); j--) {
  const txt = data.subarray(runs[j][0], runs[j][1]).toString("utf8");
  if (/<!DOCTYPE|<html/i.test(txt)) {
    const from = runs[j][0];
    const end = runs[idx][1];
    const blob = data.subarray(from, end);
    fs.writeFileSync(path.join(OUT, "overlay_doc_raw.html"), blob);
    console.log(`doc from 0x${from.toString(16)} to 0x${end.toString(16)} (${blob.length} bytes), run ${j}..${idx}`);
    const s = blob.toString("utf8");
    console.log("tail:", JSON.stringify(s.slice(-120)));
    break;
  }
}

// dump every run >= 300 bytes as its own file with offset, for the CSS override layers
const manifest = [];
for (const [n, [a, b]] of runs.entries()) {
  const txt = data.subarray(a, b).toString("utf8");
  const p = path.join(OUT, `run_${String(n).padStart(3, "0")}_${a.toString(16)}.txt`);
  fs.writeFileSync(p, txt);
  manifest.push({ n, off: "0x" + a.toString(16), len: b - a, head: txt.slice(0, 80).replace(/\s+/g, " ") });
}
fs.writeFileSync(path.join(OUT, "manifest.json"), JSON.stringify(manifest, null, 1));
console.log("manifest written:", manifest.length, "runs");
