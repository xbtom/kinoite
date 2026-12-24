#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/../lib/network.sh"

echo "Installing TUXEDO Control Center..."
dnf5 install -y libayatana-appindicator-gtk3

FEDORA_VER="$(rpm -E %fedora)"
TUX_BASE_URL="https://rpm.tuxedocomputers.com/fedora/${FEDORA_VER}/x86_64/base"
TUX_KEY_URL="https://rpm.tuxedocomputers.com/fedora/${FEDORA_VER}/0x54840598.pub.asc"
# Short key ID of the TUXEDO signing key (the package is signed with
# 120ed28d54840598); used below to confirm the import actually landed.
TUX_KEY_ID="54840598"

# Pinned version; Renovate tracks upstream tags from tuxedocomputers/tuxedo-control-center.
TCC_VERSION="3.2.0"
TCC_RPM_NAME="tuxedo-control-center_${TCC_VERSION}.rpm"

RPM_FILE=/tmp/tuxedo-control-center.rpm
KEY_FILE=/tmp/tuxedo-signing-key.pub.asc
trap 'rm -f "${RPM_FILE}" "${KEY_FILE}"' EXIT

RPM_DOWNLOAD_URL="${TUX_BASE_URL}/${TCC_RPM_NAME}"

# Newer rpm refuses packages signed by a key that is not in the rpmdb
# ("does not verify ... NOKEY"), so import the TUXEDO signing key first
# instead of skipping signature checks.
echo "Importing TUXEDO signing key from ${TUX_KEY_URL}..."
fetch "${TUX_KEY_URL}" "${KEY_FILE}"
rpm --import "${KEY_FILE}"

# Confirm the expected key is now in the rpmdb. Match the key ID anywhere in
# the gpg-pubkey version string, since newer rpm may use the full fingerprint
# there instead of the 8-digit short ID. The listing is printed to make a
# mismatch easy to diagnose from the CI log.
IMPORTED_KEYS="$(rpm -qa 'gpg-pubkey*' --qf '%{NAME}-%{VERSION}-%{RELEASE}\t%{SUMMARY}\n')"
echo "${IMPORTED_KEYS}"
if ! grep -qi "${TUX_KEY_ID}" <<<"${IMPORTED_KEYS}"; then
    echo "ERROR: imported key does not match expected TUXEDO key ID ${TUX_KEY_ID}" >&2
    exit 1
fi

echo "Downloading TCC from ${RPM_DOWNLOAD_URL}..."
fetch "${RPM_DOWNLOAD_URL}" "${RPM_FILE}" --retry-all-errors

# Verify the signature explicitly so a bad package fails the build here.
rpm -K "${RPM_FILE}"
# --nodeps bypasses Requires on tuxedo-drivers >= 4.0.0 or tuxedo-keyboard >= 3.1.2 and libayatana-appindicator3-1/libappindicator/libappindicator3-1.
rpm -ivh --nodeps "${RPM_FILE}"

echo "TUXEDO Control Center installed successfully."
