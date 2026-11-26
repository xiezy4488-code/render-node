# syntax=docker/dockerfile:1
# Stage 1: fetch the official Xray-core release (never build Xray from source here)
FROM alpine:3.20 AS fetch
RUN apk add --no-cache curl unzip
WORKDIR /tmp
RUN curl -fsSL -o Xray-linux-64.zip \
      https://github.com/XTLS/Xray-core/releases/download/v25.10.15/Xray-linux-64.zip \
    && unzip Xray-linux-64.zip \
    && ls -l xray geoip.dat geosite.dat

# Stage 2: runtime — Node wrapper in front of Xray
FROM node:20-alpine
WORKDIR /app
COPY --from=fetch /tmp/xray /app/xray
COPY --from=fetch /tmp/geoip.dat /app/geoip.dat
COPY --from=fetch /tmp/geosite.dat /app/geosite.dat
COPY package.json server.js entrypoint.sh ./
RUN chmod +x entrypoint.sh ./xray
# Render injects $PORT at runtime; Xray listens only on localhost internally.
ENV XRAY_PORT=10000
CMD ["./entrypoint.sh"]
