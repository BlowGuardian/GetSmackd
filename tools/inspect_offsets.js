// Report the shape of the old offset JSONs.
const fs = require("node:fs");
const DIR = "C:/Users/smackd/Desktop/Help/RRTool Public/RRTool_Public_NoKey/offsets";

for (const f of ["robrun_sdk_offsets.json", "robrun_rig.json"]) {
  const j = JSON.parse(fs.readFileSync(`${DIR}/${f}`, "utf8"));
  console.log(`\n=== ${f} ===`);
  for (const [k, v] of Object.entries(j)) {
    if (Array.isArray(v)) {
      console.log(`  ${k}: array(${v.length}) sample=${JSON.stringify(v[0])?.slice(0, 200)}`);
    } else if (v && typeof v === "object") {
      const keys = Object.keys(v);
      console.log(`  ${k}: object(${keys.length}) keys=${keys.slice(0, 4).join(", ")}`);
      const s = v[keys[0]];
      console.log(`      [${keys[0]}] = ${JSON.stringify(s)?.slice(0, 240)}`);
    } else {
      console.log(`  ${k}: ${JSON.stringify(v)}`);
    }
  }
}
