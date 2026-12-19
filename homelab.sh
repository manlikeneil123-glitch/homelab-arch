#!/usr/bin/env bash
# One-file homelab for Arch Linux: Jellyfin + Pi-hole + Homarr dashboard (Docker) + Tailscale (host).
# Usage: ./homelab.sh        (run as your normal user; it asks for sudo when needed)
set -euo pipefail

DIR="${HOMELAB_DIR:-$HOME/homelab}"
TZ_NAME="$(timedatectl show -p Timezone --value 2>/dev/null || echo UTC)"

[ "$(id -u)" -ne 0 ] || { echo "Run as your normal user, not root."; exit 1; }
command -v pacman >/dev/null || { echo "This script is for Arch (pacman not found)."; exit 1; }

echo "==> Installing docker, compose and tailscale"
sudo pacman -S --needed --noconfirm docker docker-compose tailscale

echo "==> Starting services"
sudo systemctl enable --now docker tailscaled
sudo usermod -aG docker "$USER"   # takes effect next login; we use sudo below

# Pi-hole needs port 53. Stop here rather than fail halfway through (skipped on re-runs, when our own Pi-hole holds it).
if [ -z "$(sudo docker ps -q --filter name=pihole 2>/dev/null)" ] && ss -H -lntu 2>/dev/null | awk '{print $5}' | grep -Eq '(:|\])53$'; then
  echo "Port 53 is already in use (often systemd-resolved)."
  echo "Free it first: sudo systemctl disable --now systemd-resolved   (then re-run)"
  exit 1
fi


mkdir -p "$DIR/media" "$DIR/jellyfin/config" "$DIR/pihole" "$DIR/homarr"
cd "$DIR"

# Secrets are generated once and kept in .env (only you can read it).
if [ ! -f .env ]; then
  umask 077
  {
    echo "PIHOLE_PASSWORD=$(openssl rand -base64 18 | tr -d '/+=')"
    echo "HOMARR_KEY=$(openssl rand -hex 32)"
  } > .env
fi

cat > docker-compose.yml <<EOF
services:
  jellyfin:
    image: jellyfin/jellyfin
    restart: unless-stopped
    ports: ["8096:8096"]
    volumes:
      - ./jellyfin/config:/config
      - ./media:/media
  pihole:
    image: pihole/pihole
    restart: unless-stopped
    ports: ["53:53/tcp", "53:53/udp", "8081:80/tcp"]
    environment:
      TZ: ${TZ_NAME}
      FTLCONF_webserver_api_password: \${PIHOLE_PASSWORD}
      FTLCONF_dns_listeningMode: all
    volumes: ["./pihole:/etc/pihole"]
  homarr:
    image: ghcr.io/homarr-labs/homarr:v2
    restart: unless-stopped
    ports: ["7575:7575"]
    environment:
      SECRET_ENCRYPTION_KEY: \${HOMARR_KEY}
    volumes: ["./homarr:/appdata"]
EOF

sudo docker compose up -d

echo "==> Waiting for services"
for u in 7575 8096 8081/admin/login; do
  ok=0; for _ in $(seq 30); do curl -fsS -o /dev/null "http://localhost:$u" && { ok=1; break; }; sleep 2; done
  [ $ok = 1 ] && echo "  up:   localhost:$u" || echo "  DOWN: localhost:$u  (see: cd $DIR && sudo docker compose logs)"
done
echo
echo "Done. Open these (replace localhost with this machine's IP from other devices):"
echo "  Dashboard : http://localhost:7575   (add the other two as tiles)"
echo "  Jellyfin  : http://localhost:8096   (put films/shows in $DIR/media)"
echo "  Pi-hole   : http://localhost:8081/admin   (password is in $DIR/.env)"
echo
echo "Last step, once: sudo tailscale up   (opens a login link, then reach all of this from anywhere)"
