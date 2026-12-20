#!/bin/bash

# Builds the Mechrevo (TUXEDO) kernel modules from the AUR DKMS package and
# copies the resulting .ko files into /out/modules.
#
# Usage: 20-build-mechrevo-modules.sh KERNEL_VERSION
#
# Responsibility: build the Mechrevo kernel modules only.

set -euo pipefail

KERNEL_VERSION="${1:?Expected the target kernel version}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/../lib/network.sh"

MECHREVO_AUR_REPO="https://aur.archlinux.org/mechrevo-drivers-dkms.git"
# renovate: datasource=git-refs depName=https://aur.archlinux.org/mechrevo-drivers-dkms.git branch=master
MECHREVO_AUR_COMMIT="c503cd5e14c51f2251e3c465af496c108eb64b98"

echo "Building Mechrevo drivers for kernel: ${KERNEL_VERSION} (AUR ${MECHREVO_AUR_COMMIT})"

BUILD_DIR="$(mktemp -d)"
trap 'rm -rf "${BUILD_DIR}"' EXIT

cd "${BUILD_DIR}"

git_fetch_commit "${MECHREVO_AUR_REPO}" aur-repo "${MECHREVO_AUR_COMMIT}"
cd aur-repo
PKGVER=$(grep -E '^pkgver=' PKGBUILD | head -n1 | cut -d= -f2 | tr -d "'\" ")

# Extract source names and sha256sums without executing the PKGBUILD.
mapfile -t SRC_ENTRIES < <(
    awk '
        /^source=\(/ { in_arr=1; sub(/^source=\(/, "") }
        in_arr {
            if (sub(/\).*$/, "")) { print; exit }
            print
        }
    ' PKGBUILD | tr -s '[:space:]' '\n' | sed '/^$/d'
)
mapfile -t SHA256_SUMS < <(
    awk '
        /^sha256sums=\(/ { in_arr=1; sub(/^sha256sums=\(/, "") }
        in_arr {
            if (sub(/\).*$/, "")) { print; exit }
            print
        }
    ' PKGBUILD | tr -d "'\" " | tr -s '[:space:]' '\n' | sed '/^$/d'
)

TARBALL_SHA256=""
PATCH_SHA256=""
for i in "${!SRC_ENTRIES[@]}"; do
    entry="${SRC_ENTRIES[$i]}"
    sum="${SHA256_SUMS[$i]:-}"
    case "${entry}" in
        *tuxedo-drivers*.tar.gz*) TARBALL_SHA256="${sum}" ;;
        patch.diff) PATCH_SHA256="${sum}" ;;
    esac
done

if [[ ! "${TARBALL_SHA256}" =~ ^[a-f0-9]{64}$ ]]; then
    echo "ERROR: could not extract valid sha256sum for tuxedo-drivers tarball from PKGBUILD." >&2
    exit 1
fi
if [[ ! "${PATCH_SHA256}" =~ ^[a-f0-9]{64}$ ]]; then
    echo "ERROR: could not extract valid sha256sum for patch.diff from PKGBUILD." >&2
    exit 1
fi

fetch "https://gitlab.com/tuxedocomputers/development/packages/tuxedo-drivers/-/archive/v${PKGVER}/tuxedo-drivers-v${PKGVER}.tar.gz" "tuxedo-drivers.tar.gz" --retry-all-errors
printf '%s  %s\n' "${TARBALL_SHA256}" "tuxedo-drivers.tar.gz" "${PATCH_SHA256}" "patch.diff" | sha256sum -c -
tar -xzf tuxedo-drivers.tar.gz
cd "tuxedo-drivers-v${PKGVER}"

patch -Np1 -i ../patch.diff

make -C "/usr/lib/modules/${KERNEL_VERSION}/build" M="$(pwd)" modules

mkdir -p /out/modules
find . -name "*.ko" -exec cp {} /out/modules/ \;

if [[ -z "$(find /out/modules -type f -name '*.ko' -print -quit)" ]]; then
    echo "No Mechrevo kernel modules were built." >&2
    exit 1
fi
