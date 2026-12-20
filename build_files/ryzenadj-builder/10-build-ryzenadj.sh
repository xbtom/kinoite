#!/bin/bash

# Builds the pinned RyzenAdj release and installs the binary into
# /out/usr/local/bin/ryzenadj.
#
# Usage: 10-build-ryzenadj.sh
#
# Responsibility: build RyzenAdj only.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/../lib/network.sh"

RYZENADJ_REPO="https://github.com/FlyGoat/RyzenAdj.git"
# Keep both lines together: Renovate updates tag and commit in the same PR.
RYZENADJ_TAG="v0.19.0"
RYZENADJ_COMMIT="ea71739b4a3e1a0a624dfd1c9c268a31cb2a4182"

BUILD_DIR="$(mktemp -d)"
trap 'rm -rf "${BUILD_DIR}"' EXIT

echo "Building RyzenAdj ${RYZENADJ_TAG} (${RYZENADJ_COMMIT})..."

SOURCE_DIR="${BUILD_DIR}/RyzenAdj"
git_fetch_commit "${RYZENADJ_REPO}" "${SOURCE_DIR}" "${RYZENADJ_COMMIT}"

cmake -S "${SOURCE_DIR}" -B "${SOURCE_DIR}/build" -DCMAKE_BUILD_TYPE=Release
cmake --build "${SOURCE_DIR}/build" --parallel "$(nproc)"
install -D -m 0755 "${SOURCE_DIR}/build/ryzenadj" /out/usr/local/bin/ryzenadj
