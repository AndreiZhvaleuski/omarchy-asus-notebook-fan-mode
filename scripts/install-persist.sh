#!/bin/bash
# Install or upgrade the optional root-owned systemd persistence companion.
set -euo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
helper_src="$repo_root/packaging/libexec/asus-fan-mode-persist"
unit_src="$repo_root/packaging/systemd/asus-fan-mode-persist.service"
save_unit_src="$repo_root/packaging/systemd/asus-fan-mode-persist-save.service"
path_unit_src="$repo_root/packaging/systemd/asus-fan-mode-persist-watch.path"

helper_dest="/usr/local/libexec/asus-fan-mode-persist"
unit_dest="/etc/systemd/system/asus-fan-mode-persist.service"
save_unit_dest="/etc/systemd/system/asus-fan-mode-persist-save.service"
path_unit_dest="/etc/systemd/system/asus-fan-mode-persist-watch.path"
state_file="/var/lib/asus-fan-mode-persist/mode"
sysfs_attr="/sys/devices/platform/asus-nb-wmi/fan_boost_mode"
persist_service="asus-fan-mode-persist.service"
save_service="asus-fan-mode-persist-save.service"
watch_unit="asus-fan-mode-persist-watch.path"

die() {
  echo "error: $*" >&2
  exit 1
}

for file in "$helper_src" "$unit_src" "$save_unit_src" "$path_unit_src"; do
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
This will install or upgrade the ASUS fan mode boot persistence companion:

  helper: $helper_src
       -> $helper_dest (0755 root:root)
  units:  $unit_src
       -> $unit_dest (0644 root:root)
          $save_unit_src
       -> $save_unit_dest (0644 root:root)
          $path_unit_src
       -> $path_unit_dest (0644 root:root)

It will enable and start "$persist_service" and "$watch_unit".
Mode changes are saved through "$save_service".
Saved state is kept at: $state_file
EOF

if [[ $(id -u) -eq 0 ]]; then
  run_root() {
    "$@"
  }
else
  echo
  echo "sudo will be requested to install the root-owned files and manage the services."
  echo "Press Ctrl-C to cancel."
  sudo -v
  run_root() {
    sudo "$@"
  }
fi

run_root install -D -o root -g root -m 0755 "$helper_src" "$helper_dest"
run_root install -D -o root -g root -m 0644 "$unit_src" "$unit_dest"
run_root install -D -o root -g root -m 0644 "$save_unit_src" "$save_unit_dest"
run_root install -D -o root -g root -m 0644 "$path_unit_src" "$path_unit_dest"

# Best-effort: minimal environments may emit unrelated warnings.
for unit in "$unit_dest" "$save_unit_dest" "$path_unit_dest"; do
  run_root systemd-analyze verify "$unit" || true
done

run_root systemctl daemon-reload
run_root systemctl enable "$persist_service"
run_root systemctl enable "$watch_unit"

for unit in "$persist_service" "$save_service" "$watch_unit"; do
  run_root systemctl reset-failed "$unit" 2>/dev/null || true
done

# Record the current mode before restarting the main unit so upgrades preserve
# the active session mode even if the old service was stopped. On a fresh
# install this also seeds state; it is a no-op when the saved mode matches.
run_root "$helper_dest" save

# Restarting the main unit on an existing install first runs ExecStop=save,
# which is now a no-op, then restore verifies the same current mode.
run_root systemctl restart "$persist_service"
run_root systemctl restart "$watch_unit"

echo
echo "Installed and started $persist_service and $watch_unit."
echo "State file: $state_file"
echo
systemctl --no-pager --full status "$persist_service" "$watch_unit" || true
