#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="$ROOT_DIR/.env"
ENV_EXAMPLE="$ROOT_DIR/.env.example"

cd "$ROOT_DIR"

if [[ ! -f "$ENV_FILE" ]]; then
  cp "$ENV_EXAMPLE" "$ENV_FILE"
fi

docker compose stop n8n >/dev/null 2>&1 || true
docker compose up -d --build postgres cloudflared

echo "Waiting for Cloudflare quick tunnel URL..."

tunnel_url=""
for _ in {1..60}; do
  tunnel_url="$(
    docker compose logs --no-color cloudflared 2>/dev/null \
      | sed -nE 's/.*(https:\/\/[-a-zA-Z0-9]+\.trycloudflare\.com).*/\1/p' \
      | tail -n 1
  )"

  if [[ -n "$tunnel_url" ]]; then
    break
  fi

  sleep 1
done

if [[ -z "$tunnel_url" ]]; then
  echo "Could not find Cloudflare quick tunnel URL in cloudflared logs." >&2
  echo "Check logs with: docker compose logs -f cloudflared" >&2
  exit 1
fi

tunnel_host="${tunnel_url#https://}"

tmp_env="$(mktemp)"
awk -v host="$tunnel_host" -v url="$tunnel_url/" '
  BEGIN {
    seen_host = 0
    seen_protocol = 0
    seen_webhook = 0
  }
  /^N8N_HOST=/ {
    print "N8N_HOST=" host
    seen_host = 1
    next
  }
  /^N8N_PROTOCOL=/ {
    print "N8N_PROTOCOL=https"
    seen_protocol = 1
    next
  }
  /^WEBHOOK_URL=/ {
    print "WEBHOOK_URL=" url
    seen_webhook = 1
    next
  }
  {
    print
  }
  END {
    if (!seen_host) {
      print "N8N_HOST=" host
    }
    if (!seen_protocol) {
      print "N8N_PROTOCOL=https"
    }
    if (!seen_webhook) {
      print "WEBHOOK_URL=" url
    }
  }
' "$ENV_FILE" > "$tmp_env"
mv "$tmp_env" "$ENV_FILE"

docker compose up -d --build --force-recreate n8n

lan_ip=""
if command -v hostname >/dev/null 2>&1; then
  lan_ip="$(hostname -I 2>/dev/null | awk '{print $1}')" || true
fi
if [[ -z "$lan_ip" ]] && command -v ip >/dev/null 2>&1; then
  lan_ip="$(ip route get 1.1.1.1 2>/dev/null | awk '{for (i = 1; i <= NF; i++) if ($i == "src") { print $(i + 1); exit }}')" || true
fi

echo "n8n is running."
echo
cat <<EOF
Local URL:
  http://localhost:5678/
EOF

if [[ -n "$lan_ip" ]]; then
  cat <<EOF

LAN URL:
  http://$lan_ip:5678/
EOF
fi

cat <<EOF

Cloudflare URL:
  $tunnel_url

.env was updated with:
  N8N_HOST=$tunnel_host
  N8N_PROTOCOL=https
  WEBHOOK_URL=$tunnel_url/
EOF
