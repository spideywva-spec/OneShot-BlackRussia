# Black Russia DoH redirect on Render

Render Web Service implementation of the FunRussia-style DNS-over-HTTPS redirect (RFC 8484 wire-format).

- `GET /dns-query?dns=<base64url DNS wire query>`
- `POST /dns-query` with `application/dns-message`
- A query for `play.blackrussia.online` returns `TARGET_IPV4`
- Other DNS requests are forwarded to Cloudflare DoH
- `GET /healthz` is a health check

Render service settings:
- Runtime: Node
- Root Directory: `doh-render`
- Build Command: `npm install`
- Start Command: `npm start`
- Health Check Path: `/healthz`

Environment:
- `TARGET_DOMAIN=play.blackrussia.online`
- `TARGET_IPV4=185.207.214.14` (replace with your own server IP)
- `UPSTREAM_DOH=https://cloudflare-dns.com/dns-query`
- `CACHE_TTL_SECONDS=60`

Use the deployed HTTPS endpoint ending in `/dns-query` as the DoH URL in an iOS DNS profile. This service changes DNS A answers only; it does not change a game port.
