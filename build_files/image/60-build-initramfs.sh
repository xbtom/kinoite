#!/bin/bash

# Builds the initramfs for the installed kernel.
#
# Usage: 60-build-initramfs.sh [KERNEL_VERSION]
#
# Responsibility: generate the initramfs only.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/../lib/kernel.sh"

KERNEL_VERSION="${1:-$(get_kernel_version)}"
INITRAMFS_PATH="/usr/lib/modules/${KERNEL_VERSION}/initramfs.img"

export DRACUT_NO_XATTR=1

echo "Building initramfs for kernel: ${KERNEL_VERSION}"

dracut \
    --force \
    --no-hostonly \
    --kver "${KERNEL_VERSION}" \
    --reproducible \
    --add ostree \
    --verbose --show-modules \
    "${INITRAMFS_PATH}"
chmod 0600 "${INITRAMFS_PATH}"
test -s "${INITRAMFS_PATH}"
