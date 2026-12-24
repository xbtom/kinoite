# Base Image
#
# FEDORA_MAJOR_VERSION is the Fedora release this image is built on. Only the Renovate
# "Fedora release" pull request changes it (GA releases from endoflife.date), and that
# pull request is never merged automatically. The build fails if the base image is not
# this release (see the check in the `base` stage).
#
# BASE_IMAGE is the upstream image. Renovate pins it by digest (tag@sha256:...) and keeps
# the digest current; those digest updates are merged automatically. Its tag has to match
# FEDORA_MAJOR_VERSION, so Renovate bumps both in the same pull request. Keep the value
# on one line: Renovate reads it from here (see .github/renovate.json5).
ARG FEDORA_MAJOR_VERSION=45
ARG BASE_IMAGE=quay.io/fedora/fedora-kinoite:45@sha256:84997d5707b96ec75e84e1f6519f95fe6b72de874958ef114dc95eb877471957

# Allow build scripts to be referenced without being copied into the final image
FROM scratch AS ctx
COPY build_files /
COPY system_files /system_files
COPY enroll_keys /enroll_keys

FROM ${BASE_IMAGE} AS base
ARG FEDORA_MAJOR_VERSION
RUN test "$(rpm -E %fedora)" = "${FEDORA_MAJOR_VERSION}"

# Build mechrevo drivers
FROM base AS kernel-builder

RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=cache,dst=/var/cache \
    --mount=type=tmpfs,dst=/tmp \
    bash /ctx/build-kernel-modules.sh

# Build RyzenAdj
FROM base AS ryzenadj-builder
RUN dnf5 install -y cmake curl gcc-c++ git jq make pciutils-devel

RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    bash /ctx/ryzenadj-builder/10-build-ryzenadj.sh

# Build and publish image
FROM base

# Keep /opt as an image-owned directory rather than inheriting a /var/opt symlink.
RUN rm /opt && mkdir /opt

COPY --from=ryzenadj-builder /out/usr/local/bin/ryzenadj /usr/bin/ryzenadj

RUN --mount=type=secret,id=mok_key,required=true \
    --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=bind,from=kernel-builder,source=/out,target=/kernel-out \
    --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    --mount=type=tmpfs,dst=/tmp \
    /ctx/build.sh

### LINTING
## Verify final image and contents are correct.
RUN bootc container lint
