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

KERNEL_VERSION="${1:-$(get_kernel_version)}"

echo "Installing kernel build dependencies for ${KERNEL_VERSION}..."

dnf5 install -y \
    "kernel-devel-${KERNEL_VERSION}" \
    gcc \
    make \
    patch \
    git \
    tar \
    xz
