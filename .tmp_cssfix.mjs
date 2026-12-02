import { readFileSync, writeFileSync } from "fs";
const path = "C:/Users/smackd/Desktop/Help/RRTool Public/RRTool_Public_NoKey/2_src_port/menu.html";
let s = readFileSync(path, "latin1");
const before = "#pages section[data-group] .card[data-group]:not([data-group=\"\"]){display:none}";
const after = "#pages section[data-group] .card[data-group]{display:none}";
if (s.split(before).length - 1 !== 1) throw new Error("hide rule not found");
s = s.replace(before, after);
writeFileSync(path, s, "latin1");
console.log("hide rule lowered");
