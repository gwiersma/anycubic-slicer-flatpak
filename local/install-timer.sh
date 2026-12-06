#!/usr/bin/env bash
# Installs the systemd user timer that syncs the latest release daily.
# Works from any clone location; rerun after moving the repo.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
UNITS=~/.config/systemd/user
mkdir -p "$UNITS"
rm -f "$UNITS/anycubic-sync.service"  # may be an old symlink
sed "s|@SYNC_SCRIPT@|$HERE/sync-repo.sh|" "$HERE/anycubic-sync.service" > "$UNITS/anycubic-sync.service"
ln -sf "$HERE/anycubic-sync.timer" "$UNITS/"
systemctl --user daemon-reload
systemctl --user enable --now anycubic-sync.timer
systemctl --user list-timers anycubic-sync.timer
