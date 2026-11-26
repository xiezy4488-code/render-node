#!/bin/sh
# Entrypoint: build Xray config from env, start Xray, then hand over to the wrapper.
set -eu

if [ -z "${UUID:-}" ]; then echo "UUID env is required" >&2; exit 1; fi
if [ -z "${WS_PATH:-}" ]; then echo "WS_PATH env is required" >&2; exit 1; fi
XRAY_PORT="${XRAY_PORT:-10000}"
CONFIG_FILE="${XRAY_CONFIG:-/app/config.json}"
WS_PATH_CLEAN="$(echo "$WS_PATH" | sed 's|^/*||')"

cat > "$CONFIG_FILE" <<EOF
{
  "log": { "loglevel": "warning" },
  "inbounds": [
    {
      "port": $XRAY_PORT,
      "listen": "127.0.0.1",
      "protocol": "vless",
      "settings": {
        "clients": [{ "id": "$UUID" }],
        "decryption": "none"
      },
      "streamSettings": {
        "network": "ws",
        "wsSettings": { "path": "/$WS_PATH_CLEAN" }
      }
    }
  ],
  "outbounds": [{ "protocol": "freedom" }]
}
EOF

./xray -config "$CONFIG_FILE" &
XRAY_PID=$!

# Wait until Xray is actually listening before exposing the wrapper.
# (Plain /dev/tcp does not exist in busybox ash, so probe with Node.)
for i in $(seq 1 30); do
  if node -e "require('net').connect($XRAY_PORT,'127.0.0.1').on('connect',()=>process.exit(0)).on('error',()=>process.exit(1))" 2>/dev/null; then
    echo "Xray $XRAY_PID started"
    break
  fi
  sleep 1
  if [ "$i" = "30" ]; then echo "Xray did not start in time" >&2; exit 1; fi
done

exec node server.js
