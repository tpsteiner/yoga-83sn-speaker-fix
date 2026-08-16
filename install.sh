#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Install the 83SN speaker fix: DKMS kernel module + UCM speaker drop-in.
# Run as root. Reboot after it finishes.
set -euo pipefail

here="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
pkg="$(awk -F'"' '/^PACKAGE_NAME=/{print $2; exit}' "$here/dkms/dkms.conf")"
ver="$(awk -F'"' '/^PACKAGE_VERSION=/{print $2; exit}' "$here/dkms/dkms.conf")"
kver="$(uname -r)"
ucm_dir="/usr/share/alsa/ucm2/codecs/rt721+rt1320"

die() { echo "error: $*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "run as root (sudo $0)"
[ -n "$pkg" ] && [ -n "$ver" ] || die "could not parse package name/version from dkms.conf"
command -v dkms >/dev/null || die "dkms not installed"
[ -d "/lib/modules/$kver/build" ] || die "kernel headers for $kver not installed"

# 1. DKMS module (rebuilds the whole soundwire-intel with the 83SN quirk applied).
# Remove every previously-registered version first (a re-vendor may have bumped
# PACKAGE_VERSION), so no stale version is left shadowing the module.
echo "==> installing DKMS module $pkg/$ver"
for v in $(dkms status "$pkg" 2>/dev/null | awk -F'[/,]' '{print $2}' | tr -d ' ' | sort -u); do
	[ -n "$v" ] && dkms remove "$pkg/$v" --all 2>/dev/null || true
done
rm -rf "/usr/src/$pkg-"*
cp -a "$here/dkms" "/usr/src/$pkg-$ver"
dkms add "$pkg/$ver"
dkms build "$pkg/$ver"
dkms install "$pkg/$ver"

# 2. verify the DKMS module wins over the in-tree one
got="$(modinfo -n soundwire-intel 2>/dev/null || true)"
case "$got" in
	*/updates/dkms/*) echo "==> active module: $got" ;;
	*) die "DKMS module not preferred (modinfo -> ${got:-none}); check depmod search order" ;;
esac

# 3. UCM speaker drop-in (routes audio to the RT1320 speaker amp)
echo "==> installing UCM drop-in $ucm_dir/init.conf"
install -d "$ucm_dir"
install -m 0644 "$here/ucm/codecs/rt721+rt1320/init.conf" "$ucm_dir/init.conf"

echo "==> done. reboot to load the fix, then verify:"
echo "    cat /proc/asound/cards        # a sof-soundwire card appears"
echo "    speaker-test -Dpulse -c2 -l1  # sound from the speakers"
