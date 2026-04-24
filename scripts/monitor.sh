#!/bin/bash
# scripts/monitor.sh — Provision monitor (Ubuntu 22.04)
# Installs: Prometheus, Alertmanager, Loki, Grafana
# Called by Vagrant during: vagrant up monitor

set -e

echo "==> [monitor] Starting provisioning..."

# ─── System updates ──────────────────────────────────────────────────────────
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq apt-transport-https curl gnupg2 software-properties-common

# ─── Add Grafana APT repository (grafana, loki, alloy) ──────────────────────
echo "==> [monitor] Adding Grafana APT repo..."
if [ ! -f /usr/share/keyrings/grafana.gpg ]; then
  curl -fsSL https://apt.grafana.com/gpg.key \
    | gpg --batch --no-tty --dearmor -o /usr/share/keyrings/grafana.gpg
  echo "deb [signed-by=/usr/share/keyrings/grafana.gpg] \
  https://apt.grafana.com stable main" \
    > /etc/apt/sources.list.d/grafana.list
fi

apt-get update -qq

# ─── Install Prometheus + Alertmanager (Ubuntu repos) ───────────────────────
echo "==> [monitor] Installing Prometheus + Alertmanager..."
apt-get install -y -qq prometheus prometheus-alertmanager

# ─── Install Grafana + Loki (Grafana repo) ──────────────────────────────────
echo "==> [monitor] Installing Grafana + Loki..."
apt-get install -y -qq grafana loki

# ─── Deploy Prometheus configuration ────────────────────────────────────────
echo "==> [monitor] Configuring Prometheus..."
cp /vagrant/config/prometheus.yml        /etc/prometheus/prometheus.yml
cp /vagrant/config/alert_rules.yml       /etc/prometheus/alert_rules.yml
# Note: Ubuntu packages default prometheus config dir varies; ensure it exists
mkdir -p /etc/prometheus
chown -R prometheus:prometheus /etc/prometheus

# ─── Deploy Alertmanager configuration ──────────────────────────────────────
echo "==> [monitor] Configuring Alertmanager..."
mkdir -p /etc/prometheus
cp /vagrant/config/alertmanager.yml /etc/prometheus/alertmanager.yml
# Point the alertmanager service at our config
if [ -f /etc/default/prometheus-alertmanager ]; then
  sed -i 's|^ARGS=.*|ARGS="--config.file=/etc/prometheus/alertmanager.yml"|' \
    /etc/default/prometheus-alertmanager
fi

# ─── Deploy Loki configuration ──────────────────────────────────────────────
echo "==> [monitor] Configuring Loki..."
# Overwrite the package's default config in-place so the stock unit picks it up
# (avoids override.conf timing issues when apt starts loki before provisioning)
mkdir -p /var/lib/loki/{chunks,rules,tsdb,compactor}
chown -R loki:nogroup /var/lib/loki
cp /vagrant/config/loki-config.yaml /etc/loki/config.yml
# Remove any leftover override from previous provision runs
rm -f /etc/systemd/system/loki.service.d/override.conf

# ─── Deploy Grafana provisioning (auto-configure data sources) ───────────────
echo "==> [monitor] Configuring Grafana data sources..."
mkdir -p /etc/grafana/provisioning/datasources
cp /vagrant/config/grafana-datasources.yaml \
   /etc/grafana/provisioning/datasources/ds.yaml

# ─── Enable and start all services ──────────────────────────────────────────
echo "==> [monitor] Starting services..."
systemctl daemon-reload
systemctl enable prometheus prometheus-alertmanager loki grafana-server
# Use restart so re-provisioning re-applies config even when services are already running
systemctl restart prometheus prometheus-alertmanager loki grafana-server

# ─── Wait for Grafana to start ───────────────────────────────────────────────
echo "==> [monitor] Waiting for Grafana to start..."
for i in $(seq 1 30); do
  if curl -s -o /dev/null -w "%{http_code}" http://localhost:3000/api/health \
     | grep -q "200"; then
    echo "==> [monitor] Grafana is up!"
    break
  fi
  sleep 2
done

echo ""
echo "==> [monitor] Provisioning complete!"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  Service        URL                              Notes"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  Grafana        http://192.168.56.20:3000        admin / admin"
echo "  Prometheus     http://192.168.56.20:9090"
echo "  Alertmanager   http://192.168.56.20:9093"
echo "  Loki (API)     http://192.168.56.20:3100/ready  no browser UI"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "  Quick start in Grafana:"
echo "  1. Dashboards → Import → ID 1860  (Node Exporter Full metrics)"
echo "  2. Explore → Loki datasource → label filter: instance = app1"
echo "     → Run query to see nginx + system logs from app1"
echo ""
echo "  NOTE: Loki has no browser UI — http://:3100 returns 404 by design."
echo "        Use Grafana Explore to query logs."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
