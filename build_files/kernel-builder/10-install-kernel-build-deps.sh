#!/bin/bash

# Installs the toolchain needed to build out-of-tree kernel modules.
#
# Usage: 10-install-kernel-build-deps.sh [KERNEL_VERSION]
#
# Responsibility: install kernel build dependencies only.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/../lib/kernel.sh"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/../lib/network.sh"

KERNEL_VERSION="${1:-$(get_kernel_version)}"

echo "Installing kernel build dependencies for ${KERNEL_VERSION}..."

if ! dnf5 install -y \
    "kernel-devel-${KERNEL_VERSION}" \
    gcc \
    make \
    patch \
    git \
    tar \
    xz; then
    echo "WARNING: dnf5 could not install kernel-devel-${KERNEL_VERSION}; trying Kojipkgs fallback..." >&2
    install_kernel_devel_from_koji "${KERNEL_VERSION}"
    dnf5 install -y \
        gcc \
        make \
        patch \
        git \
        tar \
        xz
fi
