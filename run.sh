#!/usr/bin/env bash
# run.sh — run a command inside the stm32 workspace container.
# This is the ONLY sanctioned way to build, flash, debug, or monitor firmware:
#   run.sh "scripts/build.sh debug"   (from the project root)
# Mounts the project at /work and $WS_ROOT at /ws (the container sees the shared root).
set -eu
WS_ROOT="${WS_ROOT:-$HOME/ws}"
IMG="ws-workspaces-stm32:latest"
PROJ="$(pwd)"

USB_ARGS=()
if [ -d /dev/bus/usb ]; then
    USB_ARGS+=(--device /dev/bus/usb)   # ST-Link/V2-1 access for OpenOCD
else
    echo "run.sh: note — /dev/bus/usb absent; flashing will not work in this container" >&2
fi
for tty_dev in /dev/ttyACM* /dev/ttyUSB*; do
    [ -e "$tty_dev" ] && USB_ARGS+=(--device "$tty_dev")
done
for grp in plugdev dialout; do
    gid="$(getent group "$grp" 2>/dev/null | cut -d: -f3 || true)"
    [ -n "$gid" ] && USB_ARGS+=(--group-add "$gid")
done

TTY=""; [ -t 0 ] && TTY="-t"; exec docker run --rm -i $TTY --user "$(id -u):$(id -g)" -e HOME=/tmp \
    -v "$PROJ":/work -v "$WS_ROOT":/ws \
    -e WS_ROOT=/ws -e WS_WORKSPACE=stm32 \
    "${USB_ARGS[@]}" \
    "$IMG" bash -c "$*"
