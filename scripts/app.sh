#!/bin/sh
# scripts/app.sh — Provision app1 (Alpine Linux)
# Installs: nginx, prometheus-node-exporter, Grafana Alloy
# Called by Vagrant during: vagrant up app1

set -e

echo "==> [app1] Starting provisioning..."

# ─── Ensure only stable repos are present (remove any stale edge entries) ────
grep -v 'edge' /etc/apk/repositories > /tmp/apkrepos && mv /tmp/apkrepos /etc/apk/repositories
apk update --no-cache

# ─── Install nginx and node_exporter ────────────────────────────────────────
apk add --no-cache nginx prometheus-node-exporter curl

# ─── Configure nginx with a simple demo page ────────────────────────────────
mkdir -p /var/www/localhost/htdocs

cat > /var/www/localhost/htdocs/index.html <<'HTML'
<!DOCTYPE html>
<html lang="en">
<head><meta charset="UTF-8"><title>App Node 1</title>
<style>body{font-family:sans-serif;max-width:600px;margin:4rem auto;padding:0 1rem}
h1{color:#1976d2}code{background:#f5f5f5;padding:2px 6px;border-radius:3px}</style>
</head>
<body>
  <h1>App Node 1 — CNV Monitoring Demo</h1>
  <p>This page is served by <strong>nginx</strong> on <strong>Alpine Linux</strong>.</p>
  <p>Metrics: <a href="http://192.168.56.10:9100/metrics">node_exporter :9100/metrics</a></p>
  <p>Grafana: <a href="http://192.168.56.20:3000">http://192.168.56.20:3000</a></p>
</body>
</html>
HTML

# Basic nginx config (listen on all interfaces)
cat > /etc/nginx/http.d/default.conf <<'NGINX'
server {
    listen 80 default_server;
    root /var/www/localhost/htdocs;
    index index.html;

    access_log /var/log/nginx/access.log;
    error_log  /var/log/nginx/error.log;

    location / {
        try_files $uri $uri/ =404;
    }
}
NGINX

# ─── Enable and start nginx + node_exporter + syslog ───────────────────────
rc-update add nginx default || true
rc-update add node-exporter default || true
rc-update add syslog default || true
service nginx start || service nginx restart
service node-exporter start || service node-exporter restart
service syslog start || service syslog restart || true

# ─── Install Grafana Alloy for log shipping ──────────────────────────────────
# Alloy releases are glibc-linked; gcompat provides the shim for Alpine (musl)
ALLOY_VERSION="v1.7.5"
ALLOY_URL="https://github.com/grafana/alloy/releases/download/${ALLOY_VERSION}/alloy-linux-amd64.zip"

apk add --no-cache unzip gcompat

if [ ! -x /usr/local/bin/alloy ]; then
  echo "==> [app1] Downloading Grafana Alloy ${ALLOY_VERSION}..."
  # Stream directly to disk — avoids filling Alpine's RAM-backed /tmp tmpfs
  curl -fsSL "${ALLOY_URL}" | funzip > /usr/local/bin/alloy
  chmod +x /usr/local/bin/alloy
else
  echo "==> [app1] Grafana Alloy already downloaded, skipping."
fi

# Config — file was pushed by Vagrant's file provisioner
mkdir -p /etc/alloy
cp /home/vagrant/alloy-app.alloy /etc/alloy/config.alloy

# OpenRC init script
cat > /etc/init.d/alloy <<'INITD'
#!/sbin/openrc-run
name="alloy"
description="Grafana Alloy log shipper"
command="/usr/local/bin/alloy"
command_args="run /etc/alloy/config.alloy"
command_background=true
pidfile="/run/alloy.pid"
output_log="/var/log/alloy.log"
error_log="/var/log/alloy.log"
depend() {
  need net
  after network-online
}
INITD
chmod +x /etc/init.d/alloy

rc-update add alloy default || true
service alloy start || service alloy restart
echo "==> [app1] Grafana Alloy installed and started."

echo ""
echo "==> [app1] Provisioning complete!"
echo "    nginx:          http://192.168.56.10/"
echo "    node_exporter:  http://192.168.56.10:9100/metrics"
