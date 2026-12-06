#!/usr/bin/env bash
# Installs the systemd user timer that syncs the latest release daily.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
mkdir -p ~/.config/systemd/user
ln -sf "$HERE/anycubic-sync.service" "$HERE/anycubic-sync.timer" ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable --now anycubic-sync.timer
systemctl --user list-timers anycubic-sync.timer
