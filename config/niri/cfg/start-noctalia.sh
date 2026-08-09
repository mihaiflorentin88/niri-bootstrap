#!/usr/bin/env bash
set -Eeuo pipefail

# Let BlueZ settle when it is present so the shell sees Bluetooth on its first
# scan. Systems without BlueZ start Noctalia immediately.
if command -v bluetoothctl >/dev/null 2>&1 && command -v systemctl >/dev/null 2>&1; then
  for _ in $(seq 1 40); do
    if systemctl is-active --quiet bluetooth.service \
      && bluetoothctl show >/dev/null 2>&1; then
      bluetoothctl power on >/dev/null 2>&1 || true
      break
    fi
    sleep 0.25
  done
fi

exec noctalia
