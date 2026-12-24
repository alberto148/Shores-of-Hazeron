# Portions copyright (c) 2026 OpenShores
# Adapted from https://github.com/Open-Shores/OpenShoresMain (063e763). See LICENSE.
#
# Builds the Linux game client into dist/:
#   docker build -f docker/client.Dockerfile --output dist .
# Guide: docker/README.md

FROM ubuntu:22.04 AS build
ARG DEBIAN_FRONTEND=noninteractive
COPY deploy/packages-build.txt /tmp/packages.txt
RUN apt-get update \
    && xargs -a /tmp/packages.txt apt-get install -y --no-install-recommends \
    && rm -rf /var/lib/apt/lists/*
ARG BUILD_TYPE=Release
COPY . /src
RUN --mount=type=cache,target=/build,id=hazeron-client,sharing=locked \
    cmake -S /src -B /build -G Ninja -DCMAKE_BUILD_TYPE=${BUILD_TYPE} \
    && cmake --build /build --target clients \
    && /src/docker/package-client.sh /build /out

FROM scratch
COPY --from=build /out/ /
