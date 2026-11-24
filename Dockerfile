# stm32 workspace image — the pinned environment for all STM32-family firmware work.
# Toolchain policy: pin at build time; the image name+tag is the project's environment lock.
FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive

# gcc-arm-none-eabi on Ubuntu 24.04 is 13.2.x — meets the project's >= 13.2 pin.
# No Python in this image (project constraint): tooling is C/bash; OpenOCD is the flash/debug tool (never pyOCD).
RUN apt-get update && apt-get install -y --no-install-recommends \
        gcc-arm-none-eabi binutils-arm-none-eabi libnewlib-arm-none-eabi libstdc++-arm-none-eabi-newlib \
        cmake ninja-build make gcc clang-tidy clang-format gdb-multiarch \
        openocd git jq ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# sanity: the image is not published without a cross-compiler smoke check at build time
RUN printf 'int main(void){return 0;}\n' > /tmp/smoke.c \
    && arm-none-eabi-gcc -mcpu=cortex-m7 -mthumb -c /tmp/smoke.c -o /tmp/smoke.o \
    && arm-none-eabi-gcc --version | head -1 \
    && rm /tmp/smoke.c /tmp/smoke.o

WORKDIR /work
CMD ["/bin/bash"]
