import http from "node:http";

const server = http.createServer((req, res) => {
  console.log(`test-appservice: ${req.method} ${req.url}`);
  res.writeHead(200, { "Content-Type": "application/json" });
  res.end("{}");
});

console.log("test-appservice: Started receiver on port 8000");
server.listen(8000);

process.on("SIGTERM", () => {
  console.log("test-appservice: Received SIGTERM. Terminating");
  server.close();
});
