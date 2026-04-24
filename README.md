# CNV Monitoring & Observability Demo

A self-contained two-VM monitoring stack using **Vagrant + VirtualBox**. Part of the Cloud Computing & Virtualization (CNV) curriculum of the MEI-IoT program at ipt.pt (Instituto Politécnico de Tomar). Contact at renato.panda@ipt.pt.

| VM | Box | IP | RAM | Role |
|---|---|---|---|---|
| `app1` | Alpine 3.19 | 192.168.56.10 | 512 MB | nginx + node_exporter + Grafana Alloy |
| `monitor` | Ubuntu 22.04 | 192.168.56.20 | 1 GB | Prometheus + Loki + Alertmanager + Grafana |

---

## Prerequisites

- [Vagrant](https://developer.hashicorp.com/vagrant/install) ≥ 2.3
- [VirtualBox](https://www.virtualbox.org/wiki/Downloads) ≥ 7.0

---

## Quick Start

```bash
# Start both VMs and provision from scratch
vagrant up

# Re-provision if you change config files
vagrant provision

# Destroy and rebuild completely
vagrant destroy -f && vagrant up
```

### Individual VMs

```bash
vagrant up app1          # start only app node
vagrant up monitor       # start only monitor node
vagrant provision app1   # re-run app1 provisioning script
vagrant provision monitor
vagrant ssh app1         # open a shell inside app1
vagrant ssh monitor
vagrant halt             # graceful shutdown
vagrant destroy -f       # delete VMs entirely
```

---

## Services & URLs

| Service | URL | Credentials | Notes |
|---|---|---|---|
| **Grafana** | http://192.168.56.20:3000 | admin / admin | Main dashboard UI |
| **Prometheus** | http://192.168.56.20:9090 | - | Metrics query UI |
| **Alertmanager** | http://192.168.56.20:9093 | - | Alert routing UI |
| **Loki** (API only) | http://192.168.56.20:3100/ready | - | No browser UI - use Grafana |
| **nginx** (app1) | http://192.168.56.10 | - | Demo web page |
| **node_exporter** (app1) | http://192.168.56.10:9100/metrics | - | Raw Prometheus metrics |

> **Why does `:3100` return 404?**  
> Loki has no web UI. The root path `/` is not served. This is normal.  
> Use `http://192.168.56.20:3100/ready` to check if Loki is healthy,  
> and Grafana Explore to query logs.

---

## Viewing Metrics in Grafana

1. Open **http://192.168.56.20:3000** → login `admin` / `admin`
2. Go to **Dashboards → Import**
3. Enter ID **`1860`** → Load → select **Prometheus** datasource → Import
4. You now have the *Node Exporter Full* dashboard showing CPU, memory, disk, and network for both VMs

---

## Viewing Logs in Grafana (Loki)

1. Open **http://192.168.56.20:3000** → **Explore**
2. Select the **Loki** datasource (top-left dropdown)
3. Use the label browser or type a LogQL query:

```logql
# All logs from app1
{instance="app1"}

# nginx access logs only
{instance="app1", job="nginx", log_type="access"}

# nginx error logs only
{instance="app1", job="nginx", log_type="error"}

# Alpine system logs (syslog/messages)
{instance="app1", job="system"}

# Filter nginx logs for HTTP 404s
{job="nginx", log_type="access"} |= "404"

# Count log lines per minute
count_over_time({instance="app1"}[1m])
```

**Generate test log lines** - SSH into app1 and hit nginx a few times:

```bash
vagrant ssh app1
for i in $(seq 1 20); do wget -qO- http://localhost/ > /dev/null; done
exit
```

Then refresh the Explore view - lines should appear within a few seconds.

---

## Architecture

```
┌─────────────────────────────┐     ┌──────────────────────────────────────┐
│  app1 (192.168.56.10)       │     │  monitor (192.168.56.20)             │
│                             │     │                                      │
│  nginx (:80)                │     │  Grafana (:3000)                     │
│  node_exporter (:9100) ─────┼────►│  Prometheus (:9090) ◄── scrapes      │
│  Grafana Alloy              │     │  Loki (:3100)                        │
│    ├─ nginx access.log ─────┼────►│  Alertmanager (:9093)                │
│    ├─ nginx error.log ──────┼────►│                                      │
│    └─ /var/log/messages ────┼────►│                                      │
└─────────────────────────────┘     └──────────────────────────────────────┘
```

- **Grafana Alloy** on app1 tails log files and ships them to Loki via HTTP push
- **Prometheus** on monitor scrapes node_exporter on both VMs every 15 s
- **Alertmanager** handles alert routing (rules defined in `config/alert_rules.yml`)
- **Grafana** auto-provisions Prometheus and Loki as datasources on startup

---

## File Layout

```
Vagrantfile                    VM definitions
config/
  prometheus.yml               Prometheus scrape + alert config
  alert_rules.yml              Alerting rules (node down, high CPU…)
  alertmanager.yml             Alert routing / notification config
  loki-config.yaml             Loki single-binary config
  alloy-app.alloy              Grafana Alloy pipeline (logs → Loki)
  grafana-datasources.yaml     Grafana auto-provisioned datasources
scripts/
  app.sh                       app1 provisioning (Alpine)
  monitor.sh                   monitor provisioning (Ubuntu)
```

---

## Troubleshooting

### Loki returns 404 in the browser
Expected. Loki has no UI. Check `http://192.168.56.20:3100/ready` for health status.

### No logs in Grafana Explore
- Check Alloy is running: `vagrant ssh app1 -- service alloy status`
- Check Alloy logs: `vagrant ssh app1 -- cat /var/log/alloy.log`
- Check Loki is ready: `curl http://192.168.56.20:3100/ready`
- Generate traffic on nginx (see above) then wait ~10 seconds

### Prometheus shows app1 as DOWN
- Verify node_exporter is running: `vagrant ssh app1 -- service node-exporter status`
- Check connectivity: `vagrant ssh monitor -- curl http://192.168.56.10:9100/metrics`

### Re-provision a single VM

```bash
vagrant provision app1
vagrant provision monitor
```

### Full rebuild

```bash
vagrant destroy -f && vagrant up
```
