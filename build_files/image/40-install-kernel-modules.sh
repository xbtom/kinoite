#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/../lib/kernel.sh"

KERNEL_VERSION="$(< /kernel-out/kernel-version)"
IMAGE_KERNEL_VERSION="${1:-$(get_kernel_version)}"

if [[ "${KERNEL_VERSION}" != "${IMAGE_KERNEL_VERSION}" ]]; then
    echo "Mechrevo modules were built for ${KERNEL_VERSION}, but the image uses ${IMAGE_KERNEL_VERSION}." >&2
    exit 1
fi

if [[ -z "$(find /kernel-out/modules -type f -name '*.ko' -print -quit)" ]]; then
    echo "No Mechrevo kernel modules were found in /kernel-out/modules." >&2
    exit 1
fi

MODULE_DIR="/usr/lib/modules/${KERNEL_VERSION}/extra/mechrevo"
mkdir -p "${MODULE_DIR}"
install -m 0644 /kernel-out/modules/*.ko "${MODULE_DIR}/"

RYZEN_SMU_MODULE_DIR="/usr/lib/modules/${KERNEL_VERSION}/extra/ryzen_smu"
mkdir -p "${RYZEN_SMU_MODULE_DIR}"
install -m 0644 /kernel-out/ryzen_smu.ko "${RYZEN_SMU_MODULE_DIR}/"
modinfo -k "${KERNEL_VERSION}" "${RYZEN_SMU_MODULE_DIR}/ryzen_smu.ko" >/dev/null

mkdir -p /usr/lib/modules-load.d
printf '%s\n' ryzen_smu > /usr/lib/modules-load.d/ryzen_smu.conf
depmod -a "${KERNEL_VERSION}"