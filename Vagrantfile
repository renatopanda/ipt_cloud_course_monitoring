# Vagrantfile — CNV Monitoring & Observability Demo
# Two VMs: app1 (Alpine) + monitor (Ubuntu with PLG stack)
# Usage: vagrant up
# Grafana: http://192.168.56.20:3000 (admin/admin)
# Prometheus: http://192.168.56.20:9090

Vagrant.configure("2") do |config|

  # ─────────────────────────────────────────────────────────
  # App Node — Alpine Linux (lightweight, 256 MB)
  # Runs: nginx + node_exporter + Grafana Alloy (log shipper)
  # ─────────────────────────────────────────────────────────
  config.vm.define "app1" do |app|
    app.vm.box      = "generic/alpine319"
    app.vm.hostname = "app1"
    app.vm.network  "private_network", ip: "192.168.56.10"

    app.vm.provider "virtualbox" do |vb|
      vb.name   = "cnv-app1"
      vb.memory = 512
      vb.cpus   = 1
    end

    # Push config files directly — Alpine has no VirtualBox Guest Additions
    # so the default /vagrant synced folder does not mount.
    app.vm.provision "file",  source: "config/alloy-app.alloy",
                              destination: "/home/vagrant/alloy-app.alloy"
    app.vm.provision "shell", path: "scripts/app.sh"
  end

  # ─────────────────────────────────────────────────────────
  # Monitoring VM — Ubuntu 22.04 (1 GB)
  # Runs: Prometheus + Loki + Alertmanager + Grafana
  # ─────────────────────────────────────────────────────────
  config.vm.define "monitor" do |mon|
    mon.vm.box      = "ubuntu/jammy64"
    mon.vm.hostname = "monitor"
    mon.vm.network  "private_network", ip: "192.168.56.20"

    mon.vm.provider "virtualbox" do |vb|
      vb.name   = "cnv-monitor"
      vb.memory = 1024
      vb.cpus   = 2
    end

    mon.vm.provision "shell", path: "scripts/monitor.sh"
  end

end
