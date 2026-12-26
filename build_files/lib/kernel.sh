#!/bin/bash

# Shared helpers for resolving the target kernel version installed in the image
# or build stage, and fetching signed kernel-devel RPMs from Fedora Kojipkgs
# when public mirrors have not yet synced the matching version.
#
# This file is meant to be sourced by the step scripts, not executed. It only
# defines functions and has no side effects.
#
# Responsibility: kernel version lookup and kernel-devel fallback install only.

# get_kernel_version
#
# Prints the VERSION-RELEASE.ARCH of the installed kernel-core package. Fails
# clearly if kernel-core is not installed or produces an empty result.
get_kernel_version() {
    local kver
    kver="$(rpm -q --qf '%{VERSION}-%{RELEASE}.%{ARCH}\n' kernel-core)" || {
        echo "ERROR: could not determine installed kernel-core version." >&2
        return 1
    }
    kver="$(printf '%s\n' "${kver}" | head -n 1)"
    if [[ -z "${kver}" ]]; then
        echo "ERROR: could not determine installed kernel-core version." >&2
        return 1
    fi
    printf '%s\n' "${kver}"
}

# install_kernel_devel_from_koji [KERNEL_VERSION]
#
# Downloads and installs the signed kernel-devel (and kernel-devel-matched, when
# available) RPMs for KERNEL_VERSION directly from Fedora Kojipkgs, enforcing
# OpenPGP signature verification against the image's trusted Fedora keyring
# (`localpkg_gpgcheck=1`).
#
# Requires network.sh to be sourced by the caller (uses `fetch`).
install_kernel_devel_from_koji() {
    local kver="${1:-$(get_kernel_version)}"
    local ver="" rel="" arch=""
    local cand_ver cand_rel cand_arch
    local base_url signed_index tmpdir devel_rpm matched_rpm key_id selected_key=""
    local -a key_ids=() rpms=()

    if rpm -q "kernel-devel-${kver}" &>/dev/null; then
        return 0
    fi

    if ! declare -F fetch >/dev/null; then
        echo "ERROR: install_kernel_devel_from_koji requires lib/network.sh to be sourced." >&2
        return 1
    fi

    # Prefer the RPM header fields from the installed kernel-core when kver
    # matches it; otherwise parse VERSION-RELEASE.ARCH directly.
    while read -r cand_ver cand_rel cand_arch; do
        if [[ "${cand_ver}-${cand_rel}.${cand_arch}" == "${kver}" ]]; then
            ver="${cand_ver}"
            rel="${cand_rel}"
            arch="${cand_arch}"
            break
        fi
    done < <(rpm -q --qf '%{VERSION} %{RELEASE} %{ARCH}\n' kernel-core 2>/dev/null || true)

    if [[ -z "${ver}" ]]; then
        if [[ "${kver}" =~ ^([^-]+)-(.+)\.([^.]+)$ ]]; then
            ver="${BASH_REMATCH[1]}"
            rel="${BASH_REMATCH[2]}"
            arch="${BASH_REMATCH[3]}"
        else
            echo "ERROR: cannot parse kernel version '${kver}' for Kojipkgs URL." >&2
            return 1
        fi
    fi

    base_url="https://kojipkgs.fedoraproject.org/packages/kernel/${ver}/${rel}/data/signed"
    tmpdir="$(mktemp -d)"
    signed_index="${tmpdir}/signed.html"

    echo "Querying Fedora Kojipkgs for signed kernel-devel-${kver}..."
    if ! fetch "${base_url}/" "${signed_index}"; then
        rm -rf -- "${tmpdir}"
        echo "ERROR: failed to query signed Koji directory: ${base_url}/" >&2
        return 1
    fi

    mapfile -t key_ids < <(grep -oE 'href="[0-9a-fA-F]{8,}/"' "${signed_index}" | sed -E 's|^href="([0-9a-fA-F]+)/"$|\1|' | sort -u || true)
    if ((${#key_ids[@]} == 0)); then
        rm -rf -- "${tmpdir}"
        echo "ERROR: no signed RPM directory found at ${base_url}/" >&2
        return 1
    fi

    devel_rpm="${tmpdir}/kernel-devel-${kver}.rpm"
    matched_rpm="${tmpdir}/kernel-devel-matched-${kver}.rpm"
    for key_id in "${key_ids[@]}"; do
        if fetch "${base_url}/${key_id}/${arch}/kernel-devel-${kver}.rpm" "${devel_rpm}" --retry-all-errors; then
            selected_key="${key_id}"
            rpms+=("${devel_rpm}")
            # kernel-devel-matched is optional for standalone builds, but akmods
            # pulls it in when installing NVIDIA drivers.
            if fetch "${base_url}/${key_id}/${arch}/kernel-devel-matched-${kver}.rpm" "${matched_rpm}"; then
                rpms+=("${matched_rpm}")
            fi
            break
        fi
    done

    if [[ -z "${selected_key}" ]]; then
        rm -rf -- "${tmpdir}"
        echo "ERROR: kernel-devel-${kver}.rpm not found under ${base_url}/" >&2
        return 1
    fi

    echo "Installing signed kernel-devel RPM(s) from Kojipkgs (key ${selected_key})..."
    if ! dnf5 install -y --setopt=localpkg_gpgcheck=1 "${rpms[@]}"; then
        rm -rf -- "${tmpdir}"
        echo "ERROR: failed to install signed kernel-devel RPM(s) from Kojipkgs." >&2
        return 1
    fi

    rm -rf -- "${tmpdir}"
}
