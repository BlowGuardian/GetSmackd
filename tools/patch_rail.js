// Patch the embedded overlay document inside RobRunPort.exe so every rail tab fits.
//
// The document is a NUL-terminated C string at a fixed file offset, followed directly by a PNG
// resource, so the replacement must keep the exact same byte length. New CSS is paid for by
// collapsing CRLF to LF inside the <style> block, which changes no CSS or JS semantics.
const fs = require("node:fs");

const EXE = "loader files/RobRunPort.exe";
const OUT = "loader files/RobRunPort.patched.exe";
const DOC_OFF = 0x1c2ae0;
const DOC_LEN = 324519;

const buf = fs.readFileSync(EXE);
const doc = buf.subarray(DOC_OFF, DOC_OFF + DOC_LEN).toString("latin1");

if (!doc.startsWith("<!DOCTYPE html>")) throw new Error("doc start mismatch");
if (buf[DOC_OFF + DOC_LEN] !== 0x00) throw new Error("doc is not NUL-terminated at expected offset");
if (!doc.endsWith("</html>\r\n")) throw new Error("doc end mismatch: " + JSON.stringify(doc.slice(-20)));

// ---------------------------------------------------------------------------
// 1. in-place rule rewrites (each padded with spaces to its original length)
// ---------------------------------------------------------------------------
const edits = [
  {
    name: "body grid: rail row may grow when tabs wrap",
    re: /grid-template-rows:58px minmax\(0,1fr\)!important/g,
    make: () => "grid-template-rows:auto minmax(0,1fr)!important",
  },
  {
    name: "rail: wrap onto a second row instead of scrolling past the window edge",
    re: /nav#rail\{(?=[^}]*height:58px!important)[^}]*\}/g,
    make: () =>
      "nav#rail{width:100%!important;height:auto!important;min-height:52px!important;" +
      "flex-direction:row!important;flex-wrap:wrap!important;align-items:center!important;" +
      "align-content:center!important;gap:5px!important;padding:9px 14px!important;" +
      "overflow:visible!important;border-right:0!important;" +
      "border-bottom:1px solid #263957!important;background:#0d1729!important;" +
      "scrollbar-width:none!important}",
  },
  {
    name: "rail buttons: tighter metrics so all eleven fit before wrapping",
    re: /nav#rail button\{(?=[^}]*height:39px!important)[^}]*\}/g,
    make: () =>
      "nav#rail button{height:34px!important;min-width:max-content!important;" +
      "padding:0 10px!important;gap:7px!important;border-radius:11px!important;" +
      "color:#91a6c5!important;font-weight:650!important;font-size:11px!important;" +
      "white-space:nowrap!important}",
  },
];

let patched = doc;
const report = [];
for (const edit of edits) {
  const matches = [...patched.matchAll(edit.re)];
  if (matches.length !== 1) throw new Error(`${edit.name}: expected 1 match, got ${matches.length}`);
  const m = matches[0];
  const replacement = edit.make();
  if (replacement.length > m[0].length) {
    throw new Error(`${edit.name}: replacement ${replacement.length} > original ${m[0].length}`);
  }
  patched = patched.slice(0, m.index) + replacement.padEnd(m[0].length, " ") + patched.slice(m.index + m[0].length);
  report.push({ name: edit.name, oldLen: m[0].length, newLen: replacement.length });
}
if (patched.length !== doc.length) throw new Error("rule rewrite changed document length");

// ---------------------------------------------------------------------------
// 2. icons come off below the one-row fit threshold (~955 px) so the strip stays a single row
// ---------------------------------------------------------------------------
const INSERT_CSS = "@media(max-width:955px){nav#rail button svg{display:none!important}}";
const styleEnd = patched.indexOf("</style>");
if (styleEnd < 0) throw new Error("no </style> in document");

let result = patched.slice(0, styleEnd) + INSERT_CSS + patched.slice(styleEnd);
let deficit = result.length - doc.length;
let cursor = result.indexOf("<style>");
while (deficit > 0) {
  const crlf = result.indexOf("\r\n", cursor);
  if (crlf < 0 || crlf >= styleEnd) throw new Error(`cannot reclaim ${deficit} bytes inside the style block`);
  result = result.slice(0, crlf) + "\n" + result.slice(crlf + 2);
  deficit--;
  cursor = crlf;
}
if (result.length !== doc.length) throw new Error(`length drifted: ${result.length} vs ${doc.length}`);

// ---------------------------------------------------------------------------
// 3. verify nothing but the intended CSS moved
// ---------------------------------------------------------------------------
const norm = (s) => s.replace(/\r\n/g, "\n");
if (norm(result).replace(INSERT_CSS, "") !== norm(patched)) throw new Error("unexpected text change outside the rail rules");
if ((result.match(/data-tab="/g) || []).length !== 11) throw new Error("tab markup changed");
if (!result.trimEnd().endsWith("</html>")) throw new Error("document tail lost");

const outBuf = Buffer.from(buf);
Buffer.from(result, "latin1").copy(outBuf, DOC_OFF);
fs.writeFileSync(OUT, outBuf);

console.log("wrote", OUT, `(${outBuf.length} bytes, original ${buf.length})`);
for (const r of report) console.log(` - ${r.name}: ${r.oldLen} -> ${r.newLen} bytes`);
console.log(` - added ${INSERT_CSS.length} bytes of media query, reclaimed ${INSERT_CSS.length} by CRLF collapse`);
console.log("tabs:", (result.match(/data-tab="/g) || []).length, "| braces balanced:", (result.match(/\{/g) || []).length === (result.match(/\}/g) || []).length);
