#!/usr/bin/env bash
# run.sh — run a command inside the stm32 workspace container.
# This is the ONLY sanctioned way to build, flash, debug, or monitor firmware:
#   run.sh "scripts/build.sh debug"   (from the project root)
# Mounts the project at /work and $WS_ROOT at /ws (the container sees the shared root).
# Optional env vars:
#   WS_MEMORY_LIMIT — memory cap in bytes or docker units (default: half of host RAM)
#   CMAKE_BUILD_PARALLEL_LEVEL — build jobs (default: one per 2 GiB of the default cap)
# Exits 86 with a "MEMORY LIMIT HIT" message when a command fails because processes
# were killed for memory. Any other exit code is the command's own.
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

# Cap memory so a runaway build is killed inside its container instead of taking
# down the host.
HOST_KB="$(awk '/^MemTotal:/ { print $2 }' /proc/meminfo)"
MEMORY_LIMIT="${WS_MEMORY_LIMIT:-$((HOST_KB / 2))k}"
BUILD_JOBS="${CMAKE_BUILD_PARALLEL_LEVEL:-$((HOST_KB / 2 / 2097152))}"
[ "$BUILD_JOBS" -ge 1 ] || BUILD_JOBS=1
EXIT_MEMORY_LIMIT=86

TTY=""
[ -t 0 ] && TTY="-t"

# Docker removes the container on exit, so memory kills are read from its event log.
STATE_DIR="$(mktemp -d)"
trap 'rm -rf "$STATE_DIR"' EXIT
STARTED="$(date +%s)"
docker run --rm -i ${TTY:+$TTY} --cidfile "$STATE_DIR/cid" --user "$(id -u):$(id -g)" -e HOME=/tmp \
    --memory "$MEMORY_LIMIT" --memory-swap "$MEMORY_LIMIT" --oom-score-adj 500 \
    -v "$PROJ":/work -v "$WS_ROOT":/ws \
    -e WS_ROOT=/ws -e WS_WORKSPACE=stm32 -e "CMAKE_BUILD_PARALLEL_LEVEL=$BUILD_JOBS" \
    "${USB_ARGS[@]}" \
    "$IMG" bash -c "$*" <&0 &
DOCKER_PID=$!
for sig in INT TERM HUP; do
    # shellcheck disable=SC2064
    trap "SIGNALLED=1; kill -$sig $DOCKER_PID 2>/dev/null || true" "$sig"
done
# A forwarded signal interrupts wait before docker exits, so wait again.
SIGNALLED=1
while [ "$SIGNALLED" -eq 1 ]; do
    SIGNALLED=0
    wait "$DOCKER_PID" && STATUS=0 || STATUS=$?
done

if [ "$STATUS" -ne 0 ] && [ -s "$STATE_DIR/cid" ]; then
    OOM_EVENTS="$(docker events --since "$STARTED" --until "$(($(date +%s) + 1))" \
        --filter "container=$(cat "$STATE_DIR/cid")" --filter event=oom --format x 2>/dev/null || true)"
    if [ -n "$OOM_EVENTS" ]; then
        echo "[run.sh] MEMORY LIMIT HIT: processes were killed for memory, so the command failed (its exit code was $STATUS)." >&2
        echo "[run.sh] Container limit: $MEMORY_LIMIT; build jobs: $BUILD_JOBS." >&2
        echo "[run.sh] Retry with a lower CMAKE_BUILD_PARALLEL_LEVEL or a higher WS_MEMORY_LIMIT." >&2
        exit "$EXIT_MEMORY_LIMIT"
    fi
fi
exit "$STATUS"
