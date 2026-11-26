# render-node

Xray (VLESS + WebSocket) behind a tiny Node wrapper, deployed as a Render free
web service in Singapore. Render terminates TLS at the edge; Xray runs plain
WebSocket internally on localhost.

## Files

- `Dockerfile` — multi-stage: downloads official Xray-core v25.10.15, copies it
  into a `node:20-alpine` image with the wrapper.
- `server.js` — Node wrapper (no dependencies). `GET /` or `/healthz` returns
  200; WebSocket upgrades on the secret path are raw-proxied to Xray.
- `entrypoint.sh` — builds `config.json` from `UUID` / `WS_PATH` env vars,
  starts Xray, then hands over to the wrapper.
- `.github/workflows/keepalive.yml` — pings the health endpoint every 5 minutes
  so the free service never spins down (Render's idle trigger is 15 minutes
  without inbound traffic).

## Configuration (Render Dashboard → Environment)

- `UUID` — VLESS client id (generate a fresh UUID, never commit it)
- `WS_PATH` — WebSocket path without leading slash
- `PORT` — injected automatically by Render
- `XRAY_PORT` — default `10000` (internal only)

## Known limits of the Render free tier

- Outbound traffic about 5 GB/month (third-party verified figure; Render's free
  docs don't state a number). Exceeding it with no card suspends the workspace's
  free services until month end.
- 750 instance hours/month per workspace — this must be the only free service
  in the workspace.
- Render may restart free services at any time; keep-alive re-wakes it within
  about a minute.
- Render's free docs reserve suspension for services initiating an uncommonly
  high volume of outbound traffic — a proxy's traffic shape. Light personal
  use only.

## No secrets in this repo

UUID and WS_PATH live only in Render environment variables and in a local
protected file. Never commit them.
