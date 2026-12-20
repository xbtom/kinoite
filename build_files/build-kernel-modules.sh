#!/bin/bash

# Orchestrates the kernel module build stage.
#
# This script intentionally contains no build logic of its own: it resolves the
# target kernel version, then runs the focused step scripts and records the
# built kernel version for the final image stage.
#
# Responsibility: sequence the kernel module build steps only.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILDER_STEPS="${SCRIPT_DIR}/kernel-builder"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/lib/kernel.sh"

KERNEL_VERSION="$(get_kernel_version)"
echo "===> Building kernel modules for kernel: ${KERNEL_VERSION}"

bash "${BUILDER_STEPS}/10-install-kernel-build-deps.sh" "${KERNEL_VERSION}"
bash "${BUILDER_STEPS}/20-build-mechrevo-modules.sh" "${KERNEL_VERSION}"
bash "${BUILDER_STEPS}/30-build-ryzen-smu-module.sh" "${KERNEL_VERSION}"

printf '%s\n' "${KERNEL_VERSION}" > /out/kernel-version
