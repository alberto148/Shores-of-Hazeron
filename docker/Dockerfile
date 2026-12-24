# Portions copyright (c) 2026 OpenShores
# Adapted from https://github.com/Open-Shores/OpenShoresMain (063e763). See LICENSE.

FROM ubuntu:22.04 AS toolchain
ARG DEBIAN_FRONTEND=noninteractive
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        build-essential \
        cmake \
        libgl1-mesa-dev \
        libglu1-mesa-dev \
        libopenal-dev \
        libqt5opengl5-dev \
        libsdl2-dev \
        ninja-build \
        qtbase5-dev \
        qtbase5-dev-tools \
    && rm -rf /var/lib/apt/lists/*

FROM toolchain AS build
ARG BUILD_TYPE=Release
COPY . /src
# The cache mount keeps object files between builds, so a source change only
# recompiles what it affects.
RUN --mount=type=cache,target=/build,sharing=locked \
    cmake -S /src -B /build -G Ninja -DCMAKE_BUILD_TYPE=${BUILD_TYPE} \
    && cmake --build /build --target servers AuLoginTest \
    && mkdir -p /out/lib \
    && cp -r /build/bin /out/bin \
    && cp -a /build/lib/*.so* /out/lib/

FROM ubuntu:22.04 AS runtime
ARG DEBIAN_FRONTEND=noninteractive
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        libgl1 \
        libglu1-mesa \
        libopenal1 \
        libqt5network5 \
        libqt5opengl5 \
        libqt5sql5-psql \
        libsdl2-2.0-0 \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --create-home --uid 1000 hazeron \
    && install -d -o hazeron -g hazeron /var/lib/hazeron
COPY --from=build /out/ /opt/hazeron/
COPY motds /var/lib/hazeron/motds
# Skips the scene master's 3 minute shutdown countdown.
COPY --chown=hazeron:hazeron docker/shutdown.conf /var/lib/hazeron/shutdown.conf
COPY --chmod=0755 docker/health-port.sh /opt/hazeron/bin/health-port
ENV PATH=/opt/hazeron/bin:$PATH QT_QPA_PLATFORM=offscreen
WORKDIR /var/lib/hazeron
USER hazeron
