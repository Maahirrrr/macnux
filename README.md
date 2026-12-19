# macnux

Complete backup and one-command restore of this customized Ubuntu GNOME desktop: animations, shaders, top notch (`isle`), frosted `liquid-glass` UI, `Tahoe-Dark` / `WhiteSur` styling, fonts, wallpapers, audio DSP, Photo Booth, trackpad/input tuning, systemd user daemons, and optional kernel/hardware optimizations.

## Quick Restore on a Fresh Machine

```bash
git clone https://github.com/Maahirrrr/macnux.git
cd macnux

# Restore full user desktop, extensions, themes, icons, fonts, audio, helpers & dconf:
./install.sh

# Or full system restore (APT dependencies + user desktop + /etc hardware/kernel tweaks):
./install.sh --all

# Also download Isle's ~786 MB Whisper speech recognition model (omitted due to GitHub's 100 MB limit):
./install.sh --all --voice
```

Log out and log back in (or reboot after `--system`) so GNOME Shell reloads extensions, schemas, fonts, and kernel parameters.

### Installer Flags

| Flag | Effect |
| :--- | :--- |
| `--user` *(default)* | Restores extensions (compiling `gschemas`), themes, icons, fonts, wallpapers, binaries, configs, user services, and `dconf`. |
| `--packages` | Installs runtime dependencies from [`packages/apt-packages.txt`](packages/apt-packages.txt) via `apt-get`. |
| `--system` | Installs `/etc` modprobe/sysctl/NetworkManager/rsyslog/udev configs, `/usr/local/bin` power tools, and system units (guarded for Legion ACPI where applicable). |
| `--all` | Runs `--packages`, `--user`, and `--system` together. |
| `--no-dconf` | Updates files/assets without overwriting your existing GNOME `dconf` settings. |
| `--voice` | Downloads `ggml-medium-q8_0.bin` via `isle-setup-voice medium`. |
| `--keep-bluetooth` | Installs `bluetooth-turnoff.service` without enabling auto-off on boot. |

---

## What's Included

### 1. GNOME Shell Extensions (`extensions/`)
- **`isle@zickrian.github.io`** — Dynamic top notch (`notch-depth=24`, glass theme, compact date clock), media/calendar shelf, hardware camera-shutter & mic D-Bus indicators, `2%` volume step sync, and custom `BrightnessStepHook` for smooth brightness hold/tap parity with volume.
- **`liquid-glass@thinkingcoding1231.gmail.com`** — Real-time frosted blur (`blur-method=1`) across top bar islands (`#17181b` hairline outline), dock, menus, notifications, quick settings, and whitelisted apps (`Nautilus`, `Settings`, `Photo Booth`), with `enable-osd-glass=false` to keep Isle's HUD clean.
- **`lockscreen-glass-clock@maahir`** — Custom frosted liquid-glass lock screen clock (`EB Garamond Medium`).
- **`hidetopbar@mathieu.bidon.ca`** — Intellihide top bar (`0.2s` animation) tuned to stay clear of window titlebar controls.
- **`rounded-window-corners@fxgn`** — Uniform rounded corners (`borderRadius=12`, `smoothing=0.6`, subtle hairline border).
- **`compiz-alike-magic-lamp-effect@hermes83.github.com`** — `280ms` (`18x18` grid) minimize genie effect.
- **`blur-my-shell@aunetx` & `search-light@icedman.github.com`** — Bundled alongside their saved preferences (currently toggled off in `disabled-extensions`).

### 2. Themes, Icons, Fonts & Wallpapers (`themes/`, `icons/`, `fonts/`, `wallpapers/`)
- **GTK / Shell Themes (`~/.themes/`):** `Tahoe-Dark` (active), plus `WhiteSur-Dark-solid`, `WhiteSur-Dark-solid-hdpi`, and `WhiteSur-Dark-solid-xhdpi`.
- **Icons & Cursors (`~/.local/share/icons/`):** `WhiteSur`, `WhiteSur-dark` (active), `WhiteSur-light`, and `WhiteSur-cursors` (active), preserving ~24k internal relative symlinks.
- **GTK3 & GTK4 Overrides (`config/gtk-3.0/`, `config/gtk-4.0/`):** Traffic-light `:minimize,maximize,close` controls, dark obsidian CSD/SSD titlebars, rounded corners.
- **Fonts & Rendering (`fonts/`, `config/fontconfig/`):** Apple `SF Pro` / `SF Pro Text` / `SF Pro Display` / `SF Mono` / `SF Compact` / `New York`, `InterVariable`, and `EBGaramond.ttf`, with Retina-style grayscale unhinted fontconfig (`hintnone`, `lcdnone`) and `-apple-system`/`system-ui`/`sans-serif`/`monospace` aliases.
- **Wallpapers (`wallpapers/`):** `2026-12-11-22-35-14-smithsonian-LRMquJnge_4-unsplash.jpg` (desktop + lock screen) and `2026-12-11-22-31-39-mike-iukhtenko-wfh8dDlNFOk-unsplash.jpg`.

### 3. Audio DSP (`config/pipewire/`, `config/wireplumber/`, `config/easyeffects/`)
- **PipeWire & WirePlumber:** Resample quality `10`; native `48 kHz` rules (`S24_3LE` + `headroom=256` for USB-C EarPods, `S32LE` for Realtek ALC257 internal speakers).
- **EasyEffects:** `Headphones` and `Built-in Speakers` EQ/crossfeed/limiter output presets with autoload mappings and `easyeffects.service` (`--service-mode --hide-window`).

### 4. Apps, Daemons & Helper Scripts (`apps/`, `bin/`, `config/systemd-user/`)
- **Photo Booth (`apps/photo-booth/`):** Custom standalone GTK/GStreamer Photo Booth (`io.github.maahir.PhotoBooth`) + desktop launcher.
- **Isle Runtime (`apps/isle-bin/`, `apps/isle-doc/`):** `isled`, `isle-shelf`, `isle-whisper`, `isle-charge-limit`, `isle-setup-voice`, `isle-uninstall`, plus Silero VAD model (`ggml-silero-v5.1.2.bin`). *(Run `isle-setup-voice medium` after setup to fetch the ~786 MB `ggml-medium-q8_0.bin` model.)*
- **User Helpers (`bin/` & `config/systemd-user/`):**
  - `legion-camera-shutter-watch` — Instant `POLLPRI` V4L2 camera privacy-shutter & `/dev/video0` inotify D-Bus watcher for Isle.
  - `prewarm-desktop-assets` + `org.gnome.Shell@.service.d/10-preload.conf` — Preloads themes, fonts, shaders, icons, and `dconf` into kernel page cache ahead of GNOME Shell.
  - `turn-off-bluetooth.sh` — Disables Bluetooth on startup (`--keep-bluetooth` skips enabling).
  - `launch-antigravity.sh` & `apps/antigravity/antigravity_antigravity.desktop` — Native Wayland 200% HiDPI launch wrapper.
  - `gnome-theme-switcher`, `daily-maintenance-check.sh` (+ `daily-maintenance.timer`), and `update-system.sh`.
- **Startup Hygiene (`config/autostart/`):** Disables noisy/unused background autostarts (`geoclue-demo-agent`, `orca`, `spice-vdagent`, `update-notifier`, `nvidia-settings-autostart`, `ubuntu-advantage-notification`, `ubuntu-report-on-upgrade`) and masks `ubuntu-insights-*` user units.

### 5. Input, Browser & Desktop Defaults (`dconf/`, `config/brave/`)
- **Touchpad & Keys (`dconf/desktop-settings.ini`):** Two-finger right-click (`click-method='fingers'`), `200 ms` disable-while-typing timeout, `0.18` speed, tap-to-click/drag, `Super+Tab` app switcher, `Alt+Tab` window switcher, `volume-step=2`, night light manual control, Ptyxis `Pro` palette.
- **Brave Browser (`config/brave/brave-flags.conf`):** Wayland auto-ozone, `TouchpadOverscrollHistoryNavigation`, smooth scrolling, GPU rasterization & zero-copy.

### 6. Optional System / Hardware Tweaks (`system/`, installed via `--system` or `--all`)
- **`system/modprobe.d/`:** `i915-smooth-165hz.conf` (`enable_psr=0`), `rtw89-no-spam.conf` (`disable_aspm_l1=y disable_aspm_l1ss=y`).
- **`system/rsyslog.d/`:** `10-drop-rtw89-spam.conf` log filter.
- **`system/sysctl.d/`:** `99-max-performance.conf` (TCP BBR, `fq`, VFS cache/dirty ratio tuning) & `99-swappiness.conf` (`vm.swappiness=10`).
- **`system/NetworkManager/` & `system/udev/`:** `wifi-powersave-off.conf` (`wifi.powersave = 2`) and `50-bluetooth-no-autosuspend.rules` (`0bda:5852` Realtek BT radio).
- **`system/usr-local-bin/` & `system/systemd/`:** `brightness.service` (boot 50% restore) and Lenovo Legion dynamic thermal/power daemon (`legion-smart-powerd`, `power-mode`, `legion-smart-power.service`).

---

## Re-exporting Changes After Future Tweaks

To refresh `dconf` snapshots after changing settings locally:

```bash
dconf dump / > dconf/desktop-settings.ini
dconf dump /org/gnome/shell/ > dconf/extensions-settings.ini
```
*(Replace `$HOME` paths inside any dumped INI with `__HOME__` and remove personal history/location keys before committing.)*
