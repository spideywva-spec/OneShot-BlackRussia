import http from "node:http";

const PORT = Number(process.env.PORT || 10000);
const TARGET_DOMAIN = (process.env.TARGET_DOMAIN || "play.blackrussia.online").toLowerCase();
const TARGET_IPV4 = process.env.TARGET_IPV4 || "185.207.214.14";
const UPSTREAM_DOH = process.env.UPSTREAM_DOH || "https://cloudflare-dns.com/dns-query";
const TTL = Number(process.env.CACHE_TTL_SECONDS || 60);

function parseQuestion(buf) {
  if (!buf || buf.length < 17) return null;
  const qd = buf.readUInt16BE(4);
  if (qd < 1) return null;
  let p = 12, labels = [];
  while (p < buf.length) {
    const len = buf[p++];
    if (len === 0) break;
    if ((len & 0xc0) !== 0 || p + len > buf.length) return null;
    labels.push(buf.subarray(p, p + len).toString("ascii"));
    p += len;
  }
  if (p + 4 > buf.length) return null;
  return { name: labels.join(".").toLowerCase(), type: buf.readUInt16BE(p), end: p + 4 };
}
function isTarget(name) {
  return name === TARGET_DOMAIN || name.endsWith("." + TARGET_DOMAIN);
}
function responseHeader(query, answerCount) {
  const header = Buffer.from(query.subarray(0, 12));
  header.writeUInt16BE((query.readUInt16BE(2) | 0x8000 | 0x0080) & ~0x0200, 2);
  header.writeUInt16BE(1, 4);
  header.writeUInt16BE(answerCount, 6);
  header.writeUInt16BE(0, 8);
  header.writeUInt16BE(0, 10);
  return header;
}
function answerA(query, ip) {
  const q = parseQuestion(query);
  if (!q) throw new Error("Malformed DNS query");
  const octets = ip.split(".").map(Number);
  if (octets.length !== 4 || octets.some(n => !Number.isInteger(n) || n < 0 || n > 255)) throw new Error("TARGET_IPV4 must be IPv4");
  const header = responseHeader(query, 1);
  const question = query.subarray(12, q.end);
  const rr = Buffer.alloc(16);
  rr.writeUInt16BE(0xc00c, 0); rr.writeUInt16BE(1, 2); rr.writeUInt16BE(1, 4);
  rr.writeUInt32BE(Math.max(1, TTL), 6); rr.writeUInt16BE(4, 10);
  Buffer.from(octets).copy(rr, 12);
  return Buffer.concat([header, question, rr]);
}
function emptyAAAA(query) {
  const q = parseQuestion(query);
  if (!q) throw new Error("Malformed DNS query");
  return Buffer.concat([responseHeader(query, 0), query.subarray(12, q.end)]);
}
async function upstream(query) {
  const url = UPSTREAM_DOH + "?dns=" + query.toString("base64url");
  const response = await fetch(url, { headers: { accept: "application/dns-message" } });
  if (!response.ok) throw new Error("Upstream DoH returned " + response.status);
  return Buffer.from(await response.arrayBuffer());
}
const server = http.createServer(async (req, res) => {
  if (req.url === "/healthz") { res.writeHead(200, {"content-type":"text/plain"}); return res.end("ok"); }
  if (req.url.split("?")[0] !== "/dns-query") { res.writeHead(404); return res.end("Not found"); }
  try {
    let query;
    if (req.method === "GET") {
      const dns = new URL(req.url, "http://localhost").searchParams.get("dns");
      if (!dns) { res.writeHead(400); return res.end("Missing dns query"); }
      query = Buffer.from(dns, "base64url");
    } else if (req.method === "POST") {
      const chunks = [];
      for await (const chunk of req) chunks.push(chunk);
      query = Buffer.concat(chunks);
    } else { res.writeHead(405, {allow:"GET, POST"}); return res.end(); }
    const q = parseQuestion(query);
    if (q && isTarget(q.name) && q.type === 1) {
      const out = answerA(query, TARGET_IPV4);
      res.writeHead(200, {"content-type":"application/dns-message","cache-control":`public, max-age=${TTL}`});
      return res.end(out);
    }
    // Match FunRussia's IPv4-only game routing: avoid an upstream AAAA answer
    // sending iOS to the official IPv6 endpoint instead of our custom IPv4.
    if (q && isTarget(q.name) && q.type === 28) {
      const out = emptyAAAA(query);
      res.writeHead(200, {"content-type":"application/dns-message","cache-control":`public, max-age=${TTL}`});
      return res.end(out);
    }
    const out = await upstream(query);
    res.writeHead(200, {"content-type":"application/dns-message","cache-control":"no-store"});
    return res.end(out);
  } catch (e) {
    console.error("DoH request failed:", e?.stack || e);
    res.writeHead(502, {"content-type":"text/plain"});
    res.end("DoH upstream error");
  }
});
server.listen(PORT, "0.0.0.0", () => console.log(`DoH listening on ${PORT}; override ${TARGET_DOMAIN} => ${TARGET_IPV4}`));
