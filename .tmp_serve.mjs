const root = "C:/Users/smackd/Desktop/Help/RRTool Public/RRTool_Public_NoKey/2_src_port/";
const server = Bun.serve({
  hostname: "127.0.0.1",
  port: 8791,
  fetch(req) {
    const path = new URL(req.url).pathname;
    const name = path === "/" ? "menu.html" : path.slice(1);
    return new Response(Bun.file(root + name));
  }
});
console.log("serving", server.url.href);
