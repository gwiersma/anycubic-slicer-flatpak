#!/usr/bin/env bash
# Installeert de systemd user-timer die dagelijks de nieuwste release synct.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
mkdir -p ~/.config/systemd/user
ln -sf "$HERE/anycubic-sync.service" "$HERE/anycubic-sync.timer" ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable --now anycubic-sync.timer
systemctl --user list-timers anycubic-sync.timer
