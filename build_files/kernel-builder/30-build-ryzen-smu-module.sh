#!/bin/bash

# Builds the ryzen_smu kernel module and installs it into /out/ryzen_smu.ko.
#
# Usage: 30-build-ryzen-smu-module.sh KERNEL_VERSION
#
# Responsibility: build the ryzen_smu kernel module only.

set -euo pipefail

KERNEL_VERSION="${1:?Expected the target kernel version}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/../lib/network.sh"

RYZEN_SMU_REPO="https://github.com/amkillam/ryzen_smu.git"
# renovate: datasource=git-refs depName=https://github.com/amkillam/ryzen_smu.git branch=main
RYZEN_SMU_COMMIT="d2983668300dd2a598e5a7dc40e71ce0678cc270"

echo "Building ryzen_smu module for kernel: ${KERNEL_VERSION} (${RYZEN_SMU_COMMIT})"

BUILD_DIR="$(mktemp -d)"
trap 'rm -rf "${BUILD_DIR}"' EXIT

RYZEN_SMU_DIR="${BUILD_DIR}/ryzen_smu"
git_fetch_commit "${RYZEN_SMU_REPO}" "${RYZEN_SMU_DIR}" "${RYZEN_SMU_COMMIT}"
make -C "${RYZEN_SMU_DIR}" TARGET="${KERNEL_VERSION}"
install -m 0644 "${RYZEN_SMU_DIR}/ryzen_smu.ko" /out/ryzen_smu.ko
modinfo /out/ryzen_smu.ko >/dev/null
