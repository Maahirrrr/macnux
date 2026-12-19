#!/usr/bin/env bash
# ==============================================================================
# macnux Restore Installer
# Restores GNOME extensions, Isle + custom patches, themes, icons, fonts,
# wallpapers, shaders/effects, PipeWire/EasyEffects audio presets, Photo Booth,
# background helpers, dconf settings, and optional system/Legion tuning.
# ==============================================================================
set -euo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

DO_USER=0
DO_PACKAGES=0
DO_SYSTEM=0
DO_DCONF=1
DO_VOICE=0
KEEP_BLUETOOTH=0
EXPLICIT_MODE=0

usage() {
    cat << 'EOF'
Usage: ./install.sh [OPTIONS]

Modes (defaults to --user if no mode flag is passed):
  --user             Restore user desktop assets, extensions, configs, units, and dconf
  --packages         Install APT runtime packages listed in packages/apt-packages.txt (uses sudo)
  --system           Install /etc & /usr/local/bin hardware/kernel/Legion tweaks (uses sudo)
  --all              Run --packages + --user + --system

Modifiers:
  --no-dconf         Restore files without overwriting existing GNOME dconf settings
  --voice            Also download Isle's Whisper medium speech model (~786 MB)
  --keep-bluetooth   Install bluetooth-turnoff.service without enabling it on startup
  -h, --help         Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --user)
            DO_USER=1
            EXPLICIT_MODE=1
            ;;
        --packages)
            DO_PACKAGES=1
            EXPLICIT_MODE=1
            ;;
        --system)
            DO_SYSTEM=1
            EXPLICIT_MODE=1
            ;;
        --all)
            DO_PACKAGES=1
            DO_USER=1
            DO_SYSTEM=1
            EXPLICIT_MODE=1
            ;;
        --no-dconf)
            DO_DCONF=0
            ;;
        --voice)
            DO_VOICE=1
            ;;
        --keep-bluetooth)
            KEEP_BLUETOOTH=1
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            printf 'Unknown option: %s\n\n' "$1" >&2
            usage >&2
            exit 1
            ;;
    esac
    shift
done

if [[ $EXPLICIT_MODE -eq 0 ]]; then
    DO_USER=1
fi

TMP_FILES=()
cleanup() {
    for f in "${TMP_FILES[@]:-}"; do
        [[ -n "$f" && -f "$f" ]] && rm -f "$f"
    done
}
trap cleanup EXIT

log()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mWARN:\033[0m %s\n' "$*" >&2; }

render_template() {
    local src="$1" dst="$2"
    mkdir -p "$(dirname "$dst")"
    if command -v python3 >/dev/null 2>&1; then
        python3 - "$src" "$dst" "$HOME" << 'PY'
import sys
src, dst, home = sys.argv[1], sys.argv[2], sys.argv[3]
with open(src, "r", encoding="utf-8") as f:
    content = f.read().replace("__HOME__", home)
with open(dst, "w", encoding="utf-8") as f:
    f.write(content)
PY
    else
        local escaped_home="${HOME//\\/\\\\}"
        escaped_home="${escaped_home//|/\\|}"
        escaped_home="${escaped_home//&/\\&}"
        sed "s|__HOME__|${escaped_home}|g" "$src" > "$dst"
    fi
}

replace_dir_entries() {
    local src_parent="$1" dst_parent="$2"
    mkdir -p "$dst_parent"
    shopt -s nullglob dotglob
    local item name
    for item in "$src_parent"/*; do
        name="$(basename "$item")"
        [[ "$name" == "." || "$name" == ".." ]] && continue
        rm -rf "${dst_parent:?}/$name"
        cp -a "$item" "$dst_parent/"
    done
    shopt -u nullglob dotglob
}

install_packages() {
    log "Installing APT runtime dependencies from packages/apt-packages.txt..."
    local pkgs=() line
    while IFS= read -r line; do
        line="${line%%#*}"
        line="${line//[[:space:]]/}"
        [[ -n "$line" ]] && pkgs+=("$line")
    done < "$REPO_DIR/packages/apt-packages.txt"

    if [[ ${#pkgs[@]} -gt 0 ]]; then
        sudo apt-get update
        sudo apt-get install -y "${pkgs[@]}"
    fi
}

install_user() {
    local data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
    local config_home="${XDG_CONFIG_HOME:-$HOME/.config}"

    log "Installing GNOME Shell extensions..."
    local ext_dst="$data_home/gnome-shell/extensions"
    replace_dir_entries "$REPO_DIR/extensions" "$ext_dst"
    if command -v glib-compile-schemas >/dev/null 2>&1; then
        local ext_dir
        for ext_dir in "$ext_dst"/*; do
            if [[ -d "$ext_dir/schemas" ]]; then
                glib-compile-schemas "$ext_dir/schemas"
            fi
        done
    else
        warn "glib-compile-schemas not found; install libglib2.0-bin if extension schemas fail to load."
    fi

    log "Installing GTK / GNOME Shell themes to $HOME/.themes..."
    replace_dir_entries "$REPO_DIR/themes" "$HOME/.themes"

    log "Installing WhiteSur icons & cursors (preserving relative symlinks)..."
    local icon_dst="$data_home/icons"
    replace_dir_entries "$REPO_DIR/icons" "$icon_dst"
    if command -v gtk-update-icon-cache >/dev/null 2>&1; then
        local icon_dir
        for icon_dir in "$REPO_DIR/icons"/*; do
            local icon_name
            icon_name="$(basename "$icon_dir")"
            gtk-update-icon-cache -f -t "$icon_dst/$icon_name" 2>/dev/null || true
        done
    fi

    log "Installing Apple SF, InterVariable, and EB Garamond fonts..."
    mkdir -p "$data_home/fonts"
    cp -a "$REPO_DIR/fonts/." "$data_home/fonts/"
    if command -v fc-cache >/dev/null 2>&1; then
        fc-cache -rf
    fi

    log "Installing wallpapers to $data_home/backgrounds..."
    mkdir -p "$data_home/backgrounds"
    cp -a "$REPO_DIR/wallpapers/." "$data_home/backgrounds/"

    log "Installing user binaries, Isle daemons, and Photo Booth..."
    local bin_dst="$HOME/.local/bin"
    mkdir -p "$bin_dst" "$data_home/isle/models" "$data_home/doc/isle" "$data_home/applications"
    cp -a "$REPO_DIR/bin/." "$bin_dst/"
    cp -a "$REPO_DIR/apps/photo-booth/photo-booth" "$bin_dst/photo-booth"

    local f
    for f in "$REPO_DIR/apps/isle-bin/"*; do
        if [[ -f "$f" ]]; then
            cp -a "$f" "$bin_dst/"
        fi
    done
    chmod +x "$bin_dst"/* 2>/dev/null || true

    cp -a "$REPO_DIR/apps/isle-bin/models/." "$data_home/isle/models/"
    cp -a "$REPO_DIR/apps/isle-doc/." "$data_home/doc/isle/"

    render_template "$REPO_DIR/apps/photo-booth/photo-booth.desktop" "$data_home/applications/photo-booth.desktop"
    if [[ -x /snap/bin/antigravity ]] || command -v antigravity >/dev/null 2>&1; then
        render_template "$REPO_DIR/apps/antigravity/antigravity_antigravity.desktop" "$data_home/applications/antigravity_antigravity.desktop"
    fi
    if command -v update-desktop-database >/dev/null 2>&1; then
        update-desktop-database "$data_home/applications" 2>/dev/null || true
    fi

    log "Installing Fontconfig, GTK, PipeWire, WirePlumber, EasyEffects, Brave, and autostart configs..."
    mkdir -p \
        "$config_home/fontconfig/conf.d" \
        "$config_home/gtk-3.0" \
        "$config_home/gtk-4.0" \
        "$config_home/pipewire" \
        "$config_home/wireplumber" \
        "$config_home/easyeffects/db" \
        "$config_home/autostart" \
        "$config_home/systemd/user" \
        "$data_home/easyeffects"

    cp -a "$REPO_DIR/config/fontconfig/conf.d/." "$config_home/fontconfig/conf.d/"
    cp -a "$REPO_DIR/config/gtk-3.0/." "$config_home/gtk-3.0/"
    cp -a "$REPO_DIR/config/gtk-4.0/." "$config_home/gtk-4.0/"
    cp -a "$REPO_DIR/config/pipewire/." "$config_home/pipewire/"
    cp -a "$REPO_DIR/config/wireplumber/." "$config_home/wireplumber/"
    cp -a "$REPO_DIR/config/easyeffects/db/." "$config_home/easyeffects/db/"
    chmod 644 "$config_home/easyeffects/db/"* 2>/dev/null || true
    cp -a "$REPO_DIR/config/easyeffects/data/." "$data_home/easyeffects/"
    cp -a "$REPO_DIR/config/autostart/." "$config_home/autostart/"

    cp -a "$REPO_DIR/config/brave/brave-flags.conf" "$config_home/brave-flags.conf"
    if [[ -d "$HOME/snap/brave/current" ]]; then
        mkdir -p "$HOME/snap/brave/current/.config"
        cp -a "$REPO_DIR/config/brave/brave-flags.conf" "$HOME/snap/brave/current/.config/brave-flags.conf"
    fi

    cp -a "$REPO_DIR/config/systemd-user/." "$config_home/systemd/user/"

    if command -v systemctl >/dev/null 2>&1 && systemctl --user show-environment >/dev/null 2>&1; then
        log "Enabling user systemd services and refreshing PipeWire / Isle..."
        systemctl --user daemon-reload
        systemctl --user enable --now \
            isled.service \
            easyeffects.service \
            legion-camera-shutter-watch.service \
            prewarm-desktop-assets.service \
            daily-maintenance.timer 2>/dev/null || true

        if [[ $KEEP_BLUETOOTH -eq 0 ]]; then
            systemctl --user enable bluetooth-turnoff.service 2>/dev/null || true
        else
            systemctl --user disable bluetooth-turnoff.service 2>/dev/null || true
        fi

        local telemetry_unit
        for telemetry_unit in \
            ubuntu-insights-collect.service \
            ubuntu-insights-collect.timer \
            ubuntu-insights-upload.service \
            ubuntu-insights-upload.timer; do
            systemctl --user mask "$telemetry_unit" 2>/dev/null || true
        done

        systemctl --user try-restart wireplumber pipewire pipewire-pulse easyeffects isled legion-camera-shutter-watch 2>/dev/null || true
    else
        warn "User systemd session D-Bus unavailable; skipping systemctl --user enable/restart."
    fi

    if [[ $DO_DCONF -eq 1 ]]; then
        if command -v dconf >/dev/null 2>&1; then
            log "Loading GNOME dconf desktop and extension settings..."
            local tmp_desktop tmp_ext
            tmp_desktop="$(mktemp)"
            tmp_ext="$(mktemp)"
            TMP_FILES+=("$tmp_desktop" "$tmp_ext")

            render_template "$REPO_DIR/dconf/desktop-settings.ini" "$tmp_desktop"
            render_template "$REPO_DIR/dconf/extensions-settings.ini" "$tmp_ext"

            dconf load / < "$tmp_desktop"
            dconf load /org/gnome/shell/ < "$tmp_ext"

            if command -v gsettings >/dev/null 2>&1; then
                gsettings set org.gnome.mutter experimental-features "['scale-monitor-framebuffer', 'xwayland-native-scaling']" 2>/dev/null || true
            fi
        else
            warn "dconf command not found; skipping dconf settings import."
        fi
    fi

    if [[ $DO_VOICE -eq 1 ]] && [[ -x "$bin_dst/isle-setup-voice" ]]; then
        log "Downloading Whisper medium model for Isle voice assistant..."
        "$bin_dst/isle-setup-voice" medium
    fi
}

install_system() {
    log "Installing system hardware, kernel, network, and power tweaks (requires sudo)..."
    sudo mkdir -p \
        /etc/modprobe.d \
        /etc/sysctl.d \
        /etc/NetworkManager/conf.d \
        /etc/rsyslog.d \
        /etc/udev/rules.d \
        /etc/systemd/system \
        /usr/local/bin

    sudo cp -a "$REPO_DIR/system/modprobe.d/." /etc/modprobe.d/
    sudo cp -a "$REPO_DIR/system/sysctl.d/." /etc/sysctl.d/
    sudo cp -a "$REPO_DIR/system/NetworkManager/." /etc/NetworkManager/conf.d/
    sudo cp -a "$REPO_DIR/system/rsyslog.d/." /etc/rsyslog.d/
    sudo cp -a "$REPO_DIR/system/udev/." /etc/udev/rules.d/
    sudo cp -a "$REPO_DIR/system/usr-local-bin/." /usr/local/bin/
    sudo chmod 755 /usr/local/bin/legion-smart-powerd /usr/local/bin/power-mode
    sudo cp -a "$REPO_DIR/system/systemd/." /etc/systemd/system/

    sudo sysctl --system >/dev/null || true
    sudo udevadm control --reload-rules 2>/dev/null || true
    sudo systemctl daemon-reload

    if command -v brightnessctl >/dev/null 2>&1; then
        sudo systemctl enable brightness.service 2>/dev/null || true
    fi

    if [[ -f /sys/firmware/acpi/platform_profile ]]; then
        sudo systemctl enable --now legion-smart-power.service 2>/dev/null || true
    else
        warn "/sys/firmware/acpi/platform_profile not detected; installed legion-smart-power.service without enabling it."
    fi

    sudo systemctl try-restart rsyslog 2>/dev/null || true
    if command -v nmcli >/dev/null 2>&1; then
        sudo nmcli general reload conf 2>/dev/null || true
    fi
}

if [[ $DO_PACKAGES -eq 1 ]]; then
    install_packages
fi

if [[ $DO_USER -eq 1 ]]; then
    install_user
fi

if [[ $DO_SYSTEM -eq 1 ]]; then
    install_system
fi

log "Done!"
if [[ ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
    warn "Add '$HOME/.local/bin' to your PATH in ~/.bashrc or ~/.profile if not already present."
fi
if [[ $DO_USER -eq 1 && $DO_VOICE -eq 0 ]]; then
    printf "Note: Run '%s/.local/bin/isle-setup-voice medium' later to download the 786 MB Whisper speech model.\n" "$HOME"
fi
if [[ $DO_USER -eq 1 ]]; then
    printf "Log out and log back in (or reboot if --system was used) for GNOME Shell extensions, fonts, and kernel parameters to take full effect.\n"
fi
