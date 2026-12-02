import { readFileSync, writeFileSync } from "fs";
const path = "C:/Users/smackd/Desktop/Help/RRTool Public/RRTool_Public_NoKey/2_src_port/menu.html";
let s = readFileSync(path, "latin1");
const before = 'all(".row, .srow, .act, .swatch, .bind, .bonewrap, .chips", section)';
const after = 'all(".row, .srow, .act, .swatch, .bind, .bonewrap, .chips, .kv, .credit, .legend", section)';
const before2 = 'all(".row, .srow, .act, .swatch, .bind, .bonewrap, .chips", card)';
const after2 = 'all(".row, .srow, .act, .swatch, .bind, .bonewrap, .chips, .kv, .credit, .legend", card)';
for (const [a, b] of [[before, after], [before2, after2]]) {
  if (s.split(a).length - 1 !== 1) throw new Error("selector anchor: " + a.slice(0, 40));
  s = s.replace(a, b);
}
writeFileSync(path, s, "latin1");
console.log("search selectors widened");
