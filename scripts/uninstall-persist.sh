#!/bin/bash
# Uninstall the optional root-owned systemd persistence companion.
set -euo pipefail

service="asus-fan-mode-persist.service"
state_dir="/var/lib/asus-fan-mode-persist"
state_file="$state_dir/mode"

usage() {
  echo "Usage: $0 [--purge]" >&2
}

purge=0
for arg in "$@"; do
  case $arg in
    --purge)
      purge=1
      ;;
    -h|--help)
      echo "Usage: $0 [--purge]"
      exit 0
      ;;
    *)
      echo "error: unknown argument: $arg" >&2
      usage
      exit 2
      ;;
  esac
done

if [[ $(id -u) -eq 0 ]]; then
  run_root() {
    "$@"
  }
else
  sudo -v
  run_root() {
    sudo "$@"
  }
fi

run_root systemctl disable --now "$service" || true
run_root systemctl reset-failed "$service" || true
run_root rm -f -- /etc/systemd/system/asus-fan-mode-persist.service /usr/local/libexec/asus-fan-mode-persist
run_root systemctl daemon-reload

if [[ $purge -eq 1 ]]; then
  run_root rm -rf -- /var/lib/asus-fan-mode-persist
fi

echo "Removed $service and its root-owned helper."
if [[ $purge -eq 1 ]]; then
  echo "Purged saved state: $state_file"
else
  echo "Preserved saved state: $state_file"
  echo "Run $0 --purge to remove it."
fi
