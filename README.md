# homelab-arch
homelab.sh

One script for Arch Linux. Installs Docker and Tailscale, then runs Jellyfin, Pi-hole and a Homarr dashboard.

chmod +x homelab.sh && ./homelab.sh

Then once: sudo tailscale up.

Service	URL
Dashboard	http://localhost:7575
Jellyfin	http://localhost:8096
Pi-hole	http://localhost:8081/admin

Everything lives in ~/homelab (override with HOMELAB_DIR). The Pi-hole password is in ~/homelab/.env. Re-running the script is safe.

Read before using
Port 53 must be free. If systemd-resolved holds it: sudo systemctl disable --now systemd-resolved.
Try Pi-hole on one device first. If you set your router's DNS to it and it goes down, nothing resolves.
Do not run this on a machine with a public IP. Pi-hole listens on all interfaces and would become an open DNS resolver.
If you use a firewall (ufw/nftables), open 53, 7575, 8096 and 8081 for your LAN yourself.
Arch only. Windows is not supported.
