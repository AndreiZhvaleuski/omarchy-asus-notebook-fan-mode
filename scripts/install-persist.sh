#!/bin/bash
# Install the optional root-owned systemd persistence companion.
set -euo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
helper_src="$repo_root/packaging/libexec/asus-fan-mode-persist"
unit_src="$repo_root/packaging/systemd/asus-fan-mode-persist.service"

helper_dest="/usr/local/libexec/asus-fan-mode-persist"
unit_dest="/etc/systemd/system/asus-fan-mode-persist.service"
state_file="/var/lib/asus-fan-mode-persist/mode"
sysfs_attr="/sys/devices/platform/asus-nb-wmi/fan_boost_mode"
service="asus-fan-mode-persist.service"

die() {
  echo "error: $*" >&2
  exit 1
}

for file in "$helper_src" "$unit_src"; do
  if [[ ! -f $file ]]; then
    die "missing packaging source file: $file
Run this installer from a complete repository checkout (packaging/ must be present)."
  fi
done

if [[ ! -e $sysfs_attr ]]; then
  die "fan boost attribute not found: $sysfs_attr
Either the asus_nb_wmi module is not loaded yet, or this laptop is unsupported.
  - Check whether the platform device exists:
      ls /sys/bus/platform/devices/ | grep asus
  - Try loading the module, then rerun this installer:
      sudo modprobe asus_nb_wmi
  - If the attribute still does not appear, this laptop is not supported."
fi

cat <<EOF
This will install the ASUS fan mode boot persistence companion:

  helper: $helper_src
       -> $helper_dest (0755 root:root)
  unit:   $unit_src
       -> $unit_dest (0644 root:root)

It will enable and start the systemd service "$service".
Saved state is kept at: $state_file
EOF

if [[ $(id -u) -eq 0 ]]; then
  run_root() {
    "$@"
  }
else
  echo
  echo "sudo will be requested to install the root-owned files and manage the service."
  echo "Press Ctrl-C to cancel."
  sudo -v
  run_root() {
    sudo "$@"
  }
fi

run_root install -D -o root -g root -m 0755 "$helper_src" "$helper_dest"
run_root install -D -o root -g root -m 0644 "$unit_src" "$unit_dest"

# Best-effort: minimal environments may emit unrelated warnings.
run_root systemd-analyze verify "$unit_dest" || true
run_root systemctl daemon-reload
run_root systemctl enable "$service"
run_root systemctl reset-failed "$service" 2>/dev/null || true
run_root systemctl restart "$service"

echo
echo "Installed and started $service."
echo "State file: $state_file"
echo
systemctl --no-pager --full status "$service" || true
