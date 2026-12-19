#!/usr/bin/env bash
# Ensures Bluetooth is turned off reliably on system startup

# 1. Native GNOME Settings Daemon DBus interface (updates GNOME Quick Settings UI)
gdbus call --session --dest org.gnome.SettingsDaemon.Rfkill \
    --object-path /org/gnome/SettingsDaemon/Rfkill \
    --method org.freedesktop.DBus.Properties.Set \
    org.gnome.SettingsDaemon.Rfkill BluetoothAirplaneMode '<true>' >/dev/null 2>&1 || true

# 2. Resilient retry loop waiting for BlueZ controller to become available
for i in {1..8}; do
    if bluetoothctl power off >/dev/null 2>&1; then
        break
    fi
    sleep 1
done

# 3. Direct rfkill soft-block fallback
rfkill block bluetooth >/dev/null 2>&1 || true
exit 0
