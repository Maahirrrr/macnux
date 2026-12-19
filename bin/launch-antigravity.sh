#!/usr/bin/env bash
# Native Wayland 200% HiDPI launcher for Antigravity on 3200x2000 (1600x1000 logical)
# Fixes both the Wayland saved-width right gap AND the X11 22px bottom cut-off bug.
STATE_FILE="$HOME/.config/Antigravity/window_state.json"

mkdir -p "$(dirname "$STATE_FILE")"
cat > "$STATE_FILE" << 'EOF'
{
  "x": 0,
  "y": 28,
  "width": 1600,
  "height": 972,
  "isMaximized": true,
  "isFullScreen": false
}
EOF

exec /snap/bin/antigravity \
  --ozone-platform=wayland \
  --enable-features=WaylandWindowDecorations \
  "$@"
