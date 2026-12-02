import { readFileSync, writeFileSync } from "fs";
const root = "C:/Users/smackd/Desktop/Help/RRTool Public/RRTool_Public_NoKey";
const repo = "C:/Users/smackd/.config/freebuff-desktop/local-projects/1dced49c-9365-40ed-8ebc-259fef8f0837";
const E = "\r\n";
const L = (...l) => l.join(E);

function edit(path, pairs, enc = "latin1") {
  let s = readFileSync(path, enc);
  for (const [a, b] of pairs) {
    const n = s.split(a).length - 1;
    if (n !== 1) throw new Error(path + ": expected 1, got " + n);
    s = s.replace(a, b);
  }
  writeFileSync(path, s, enc);
  console.log("ok", path);
}

edit(root + "/2_src_port/menu.html", [
  ['<span class="badge" id="ver-badge">v4.4.0</span>', '<span class="badge" id="ver-badge">v4.6.6</span>'],
  ["<b>#GetSmackd 4.4.0 test</b>", "<b>#GetSmackd 4.6.6 test</b>"],
  ['<div class="v"><b class="cur">4.4.0</b>',
   L('              <div>',
     '                <div class="v"><b class="cur">4.6.6</b><span>new menu layout</span></div>',
     "                <ul>",
     "                  <li><b>A new menu.</b> Every page is rebuilt on one flat dark layout with a grouped sidebar, in-page tabs for the settings that belong together (Assist / Response / Target filter, Players / Marker text / Extra markers, Loot / Map / Radar, Marker / Label / Role colours / Sky / Presets, Setup / Info, Build / Credits) and a search box that narrows the open page.</li>",
     "                  <li>The pages, switches, sliders, colours, binds and files are the same ones as before; only where they sit and how they look has changed.</li>",
     "                </ul>",
     "              </div>",
     '              <div>',
     '                <div class="v"><b>4.4.0</b>')],
]);

edit(root + "/6_src_loader/getsmackd.c", [
  ['#define SMACKD_VERSION L"4.6.5"', '#define SMACKD_VERSION L"4.6.6"'],
]);

edit(repo + "/README.md", [
  ["**Version 4.6.5 test build**", "**Version 4.6.6 test build**"],
  [L("## Versions", "", "- **4.6.5 (test, not released)**"),
   L("## Versions", "",
     "- **4.6.6 (test, not released)** \u2014 **A new menu.** The whole interface is rebuilt on one flat dark layout: a grouped sidebar (Aiming, Players, World, Interface, System), in-page tabs that put related settings together (Assist / Response / Target filter, Players / Marker text / Extra markers, Loot / Map / Radar, Marker / Label / Role colours / Sky / Presets, Setup / Info, Build / Credits), and a search box in the header that narrows the page you are on. Every page, switch, slider, colour, bind and file is the same one as before \u2014 only the layout changed.", "- **4.6.5 (test, not released)**")],
]);
