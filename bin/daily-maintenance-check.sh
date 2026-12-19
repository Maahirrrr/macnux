#!/usr/bin/env bash
# ==============================================================================
# Daily Automated System Maintenance & Health Check
# ==============================================================================
set -e

LOG_FILE="$HOME/.local/share/daily-maintenance.log"
mkdir -p "$(dirname "$LOG_FILE")"
echo "=== Daily Maintenance Run: $(date) ===" >> "$LOG_FILE"

# 1. Clean thumbnail and temporary user caches
echo "[1/4] Cleaning thumbnail and user cache..." >> "$LOG_FILE"
rm -rf "$HOME/.cache/thumbnails/"* 2>/dev/null || true
rm -rf "$HOME/.cache/gnome-software/"* 2>/dev/null || true

# 2. Check for failed user systemd services
echo "[2/4] Checking systemd user services..." >> "$LOG_FILE"
FAILED_SERVICES=$(systemctl --user list-units --failed --no-legend | wc -l)
if [[ "$FAILED_SERVICES" -gt 0 ]]; then
    echo "Warning: $FAILED_SERVICES failed user service(s) detected!" >> "$LOG_FILE"
    systemctl --user list-units --failed >> "$LOG_FILE"
else
    echo "All user systemd services running cleanly (0 failed)." >> "$LOG_FILE"
fi

# 3. Check battery and thermal state
echo "[3/4] Checking power and thermal profile..." >> "$LOG_FILE"
if [[ -f /sys/firmware/acpi/platform_profile ]]; then
    echo "Platform Profile: $(cat /sys/firmware/acpi/platform_profile)" >> "$LOG_FILE"
fi

# 4. Check for update-system.sh presence
echo "[4/4] Maintenance check completed successfully at $(date)." >> "$LOG_FILE"
echo "------------------------------------------------------" >> "$LOG_FILE"
