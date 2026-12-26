# stm32 workspace image — the pinned environment for all STM32-family firmware work.
# Pinned twice, so every build gets the same tools: the base image by digest, and every package by a
# dated Ubuntu archive snapshot. To update the tools, change both and tag a new version of this repo.
# This archive holds x86-64 packages only, so build the image on an x86-64 machine.
FROM ubuntu:24.04@sha256:008173c23f95b170204355c12626cb5a965d779a7e1283b09e9cffbb1bf33ca3

ENV DEBIAN_FRONTEND=noninteractive
ENV UBUNTU_SNAPSHOT=20261220T000000Z

# Use the snapshot for everything. The base image has no CA certificates, so this one step cannot
# check the server's TLS certificate; apt still checks Ubuntu's signature on every package.
RUN sed -i "s|^URIs: .*|URIs: https://snapshot.ubuntu.com/ubuntu/$UBUNTU_SNAPSHOT/|" /etc/apt/sources.list.d/ubuntu.sources \
    && apt-get -o Acquire::https::Verify-Peer=false update \
    && apt-get -o Acquire::https::Verify-Peer=false install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# gcc-arm-none-eabi on Ubuntu 24.04 is 13.2.x — meets the project's >= 13.2 pin.
# Tooling is C/bash (project constraint); python3 is only here because clang-tidy and gdb pull it in.
# OpenOCD is the flash/debug tool (never pyOCD).
RUN apt-get update && apt-get install -y --no-install-recommends \
        gcc-arm-none-eabi binutils-arm-none-eabi libnewlib-arm-none-eabi libstdc++-arm-none-eabi-newlib \
        cmake ninja-build make gcc clang-tidy clang-format gdb-multiarch \
        openocd git jq \
    && rm -rf /var/lib/apt/lists/*

# sanity: the image is not published without a cross-compiler smoke check at build time
RUN printf 'int main(void){return 0;}\n' > /tmp/smoke.c \
    && arm-none-eabi-gcc -mcpu=cortex-m7 -mthumb -c /tmp/smoke.c -o /tmp/smoke.o \
    && arm-none-eabi-gcc --version | head -1 \
    && rm /tmp/smoke.c /tmp/smoke.o

WORKDIR /work
CMD ["/bin/bash"]
