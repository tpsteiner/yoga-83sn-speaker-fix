#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Remove the 83SN speaker fix (DKMS module + UCM drop-in). Run as root.
# Reboot after it finishes to return to the stock module.
set -euo pipefail

here="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
pkg="$(awk -F'"' '/^PACKAGE_NAME=/{print $2; exit}' "$here/dkms/dkms.conf")"
ucm_dir="/usr/share/alsa/ucm2/codecs/rt721+rt1320"

die() { echo "error: $*" >&2; exit 1; }
[ "$(id -u)" -eq 0 ] || die "run as root (sudo $0)"
[ -n "$pkg" ] || die "could not parse package name from dkms.conf"

echo "==> removing DKMS module $pkg (all versions)"
for v in $(dkms status "$pkg" 2>/dev/null | awk -F'[/,]' '{print $2}' | tr -d ' ' | sort -u); do
	[ -n "$v" ] && dkms remove "$pkg/$v" --all 2>/dev/null || true
done
rm -rf "/usr/src/$pkg-"*

# Remove only the file we installed; leave the dir if a package later owns it.
echo "==> removing UCM drop-in"
rm -f "$ucm_dir/init.conf"
rmdir "$ucm_dir" 2>/dev/null || true

depmod -a
echo "==> done. reboot to return to the stock module."
