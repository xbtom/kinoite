#!/bin/bash

# Shared helpers for resolving the target kernel version installed in the image
# or build stage.
#
# This file is meant to be sourced by the step scripts, not executed. It only
# defines functions and has no side effects.
#
# Responsibility: resolve the target kernel version only.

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
