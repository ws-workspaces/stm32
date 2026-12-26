# ws-workspaces / stm32

The complete, containerized environment for STM32-family firmware: toolchain, flash/debug tooling, probe configuration, and serial monitoring. Hosted as its own repository in the `ws-workspaces` organisation and cloned directly into `$WS_ROOT/ws-workspaces/stm32/`. A workspace is never a build dependency of firmware code — it is the environment the project's canonical commands run in.

## Image

- Base: `ubuntu:24.04`, pinned by digest
- Every package comes from one dated [Ubuntu snapshot](https://snapshot.ubuntu.com) (`UBUNTU_SNAPSHOT` in the `Dockerfile`), so a rebuild gives the same compiler and tools
- `gcc-arm-none-eabi` **13.2.x** (project pin: ≥ 13.2), binutils, newlib
- cmake, ninja, make, gcc, clang-tidy, clang-format, gdb-multiarch, git, jq
- **OpenOCD** for flash/debug (pyOCD is Python — ruled out by project constraint)
- No Python tooling (`python3` is only there because clang-tidy and gdb depend on it)

Build and smoke-check (cross-compile test runs at image build):

```sh
docker build -t ws-workspaces-stm32:latest .
```

## Use

From a project root (the project's `scripts/` wrappers call this):

```sh
$WS_ROOT/ws-workspaces/stm32/run.sh "scripts/build.sh target-debug"
```

`run.sh` mounts the project at `/work` and `$WS_ROOT` at `/ws`, forwards `/dev/bus/usb` and `/dev/ttyACM*`/`/dev/ttyUSB*` when present, and passes host `plugdev`/`dialout` GIDs into the container.

It caps container memory at half of host RAM and build jobs at one per 2 GiB of that; override with `WS_MEMORY_LIMIT` (such as `11g`) and `CMAKE_BUILD_PARALLEL_LEVEL`. The cap is per container. A command that fails because processes were killed for memory exits `86` with a `MEMORY LIMIT HIT` message; any other exit code is the command's own.

## Hardware attachment (declared)

- Probe: **on-board ST-Link/V2-1** of the STM32F746G-DISCO, via USB (`0483:3752` / `0483:374b`).
- OpenOCD config: `openocd_stm32f7.cfg` (stlink + stm32f7x target).
- Console: ST-Link virtual COM port (USART1, 115200 8N1 on `/dev/ttyACM0`) — `monitor` streams it.
- Host udev rule: install `/etc/udev/rules.d/49-stlink.rules` for non-root USB/VCP access.

## Notes

- **Versions:** each tag of this repo is one fixed set of tools. A project's CI checks out a tag and builds the image from it. To update the tools, change the digest and the snapshot date together, then tag a new version.
- `arm-none-eabi-gcc` and `openocd` deliberately live ONLY here — the host machine carries neither.
