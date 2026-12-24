FROM gcr.io/oss-fuzz-base/base-builder:ubuntu-24-04

RUN apt-get update \
    && apt-get install -y --no-install-recommends git zip \
    && rm -rf /var/lib/apt/lists/*

RUN git clone --depth 1 https://github.com/KernelGhost-gif/lunaos-desktop.git "$SRC/lunaos-desktop"

COPY build.sh "$SRC/build.sh"
WORKDIR "$SRC/lunaos-desktop"
