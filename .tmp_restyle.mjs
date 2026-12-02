import { readFileSync, writeFileSync } from "fs";

const base = "C:/Users/smackd/Desktop/Help/RRTool Public/RRTool_Public_NoKey/2_src_port/";
const path = base + "menu.html";
const E = "\r\n";
const crlf = text => text.replace(/\r?\n/g, E);

let s = readFileSync(path, "latin1");
const css = crlf(readFileSync(".tmp_css.txt", "utf8")).replace(/\r\n$/, "");
const head = crlf(readFileSync(".tmp_head.txt", "utf8")).replace(/\r\n$/, "");
const nav = crlf(readFileSync(".tmp_nav.txt", "utf8")).replace(/\r\n$/, "");
const js = crlf(readFileSync(".tmp_js.txt", "utf8"));

function spliceBetween(src, open, close, replacement) {
  const a = src.indexOf(open);
  if (a < 0) throw new Error("missing open: " + open);
  const b = src.indexOf(close, a);
  if (b < 0) throw new Error("missing close: " + close);
  return src.slice(0, a) + replacement + src.slice(b + close.length);
}

/* 1. stylesheet */
s = s.replace(/<style>[\s\S]*?<\/style>/, "<style>" + E + css + E + "</style>");

/* 2. header */
const headerStart = s.indexOf('  <header id="head">');
const headerEnd = s.indexOf("  </header>", headerStart);
if (headerStart < 0 || headerEnd < 0) throw new Error("header not found");
s = s.slice(0, headerStart) + head + s.slice(headerEnd + "  </header>".length);

/* 3. sidebar */
const navStart = s.indexOf('    <nav id="rail"');
const navEnd = s.indexOf("    </nav>", navStart);
if (navStart < 0 || navEnd < 0) throw new Error("nav not found");
s = s.slice(0, navStart) + nav + s.slice(navEnd + "    </nav>".length);

/* 4. search + grouping script, injected before the page wiring */
const anchor = 'if (!bridge) document.body.dataset.preview = "1";';
if (s.split(anchor).length - 1 !== 1) throw new Error("preview anchor");
s = s.replace(anchor, anchor + E + js);

/* 5. clear the search when the page changes */
const scrollAnchor = '  $("pages").scrollTop = 0;';
if (s.split(scrollAnchor).length - 1 !== 1) throw new Error("scroll anchor");
s = s.replace(scrollAnchor, scrollAnchor + E + '  if (findBox) { findBox.value = ""; clearSearch(); }');

/* 6. data-group on every card, so a page can hold sub-tabs */
const plan = {
  combat:  ["assist", "assist", "assist", "filter", "response"],
  trigger: ["rules", "rules"],
  friends: ["list", "list"],
  visuals: ["players", "players", "marker", "marker", "extras"],
  skin:    ["skin", "skin", "skin"],
  world:   ["map", "loot", "loot", "map", "radar", "radar"],
  screen:  ["reticle", "text", "text", "capture"],
  colors:  ["markers", "labels", "markers", "markers", "labels", "roles", "sky", "presets", "presets"],
  roulette:["table", "table"],
  model:   ["model", "model"],
  config:  ["setup", "setup", "info", "info"],
  about:   ["build", "build", "credits", "credits"]
};

for (const id of Object.keys(plan)) {
  const start = s.indexOf('<section id="' + id + '"');
  if (start < 0) throw new Error("no section " + id);
  const end = s.indexOf("</section>", start) + "</section>".length;
  let text = s.slice(start, end);
  let index = 0;
  text = text.replace(/class="card( accent)?"/g, match => {
    const group = plan[id][index++];
    if (!group) throw new Error(id + ": more cards than groups");
    return match + ' data-group="' + group + '"';
  });
  if (index !== plan[id].length) throw new Error(id + ": plan has " + plan[id].length + ", cards " + index);
  s = s.slice(0, start) + text + s.slice(end);
  console.log(id, "->", plan[id].join(","));
}

writeFileSync(path, s, "latin1");
console.log("menu.html rewritten,", s.length, "bytes");
