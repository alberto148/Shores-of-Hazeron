# Portions copyright (c) 2026 OpenShores
# Adapted from https://github.com/Open-Shores/OpenShoresMain (063e763). See LICENSE.

FROM ubuntu:22.04 AS toolchain
ARG DEBIAN_FRONTEND=noninteractive
COPY deploy/packages-build.txt /tmp/packages.txt
RUN apt-get update \
    && apt-get install -y --no-install-recommends eatmydata \
    && xargs -a /tmp/packages.txt eatmydata apt-get install -y --no-install-recommends \
    && rm -rf /var/lib/apt/lists/*

FROM toolchain AS build
ARG BUILD_TYPE=Release
COPY . /src
# The cache mount keeps object files between builds, so a source change only
# recompiles what it affects.
RUN --mount=type=cache,target=/build,sharing=locked \
    cmake -S /src -B /build -G Ninja -DCMAKE_BUILD_TYPE=${BUILD_TYPE} -DAU_BUILD_CLIENTS=OFF \
    && cmake --build /build --target servers AuLoginTest \
    && mkdir -p /out/lib \
    && cp -r /build/bin /out/bin \
    && cp -a /build/lib/*.so* /out/lib/

FROM ubuntu:22.04 AS runtime
ARG DEBIAN_FRONTEND=noninteractive
COPY deploy/packages-runtime.txt /tmp/packages.txt
RUN apt-get update \
    && apt-get install -y --no-install-recommends eatmydata \
    && xargs -a /tmp/packages.txt eatmydata apt-get install -y --no-install-recommends \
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
