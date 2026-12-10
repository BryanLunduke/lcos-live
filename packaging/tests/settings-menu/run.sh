#!/bin/sh
# Run the Settings-menu tests.
#   run.sh ISO_TREE SCRATCH_DIR SCP_DEB LCOS_SETTINGS_DEB
# ISO_TREE  unsquashed LCOS 1.1 live filesystem (e.g. ISO 110-05)
# SCP_DEB   system-config-printer deb of the installed version (trigger test)
# LCOS_SETTINGS_DEB  lcos-settings >= 1.1.0-4 (packages.chroot has 1.1.0-5)
# Copies lcos-desktop-config 1.1.0-5 (packages.chroot) and 1.1.0-6
# (packaging/debs) plus lcos-desktop 1.1.0-1 into the scratch root.
# Build 1.1.0-6 first: packaging/build-110-system-debs.sh --only lcos-desktop-config
set -eu
HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
REPO=$(CDPATH= cd -- "$HERE/../../.." && pwd)
ISO=$(realpath "$1"); S=$(realpath -m "$2"); SCP=$(realpath "$3"); CC=$(realpath "$4")
DC6=$REPO/packaging/debs/lcos-desktop-config_1.1.0-6_all.deb
DC5=$REPO/config/packages.chroot/lcos-desktop-config_1.1.0-5_all.deb
DESK=$REPO/config/packages.chroot/lcos-desktop_1.1.0-1_all.deb
[ -f "$DC6" ] || { echo "missing $DC6 (build it first)" >&2; exit 2; }
[ -f "$DC5" ] || { echo "missing $DC5" >&2; exit 2; }
[ -f "$DESK" ] || { echo "missing $DESK" >&2; exit 2; }
mkdir -p "$S"
rc=0

echo "### 1. menu (libgarcon) on ISO tree + lcos-desktop-config overlay"
rm -rf "$S/merged" "$S/stubs"
mkdir -p "$S/merged" "$S/stubs"
for d in etc/xdg usr/share/applications usr/local/share/applications usr/share/desktop-directories; do
	mkdir -p "$S/merged/$d"; cp -a "$ISO/$d/." "$S/merged/$d/"
done
SRC=$REPO/packaging/src/lcos-desktop-config
(cd "$SRC" && find etc usr -type f) | while read -r f; do
	mkdir -p "$S/merged/$(dirname "$f")"; cp -f "$SRC/$f" "$S/merged/$f"
done
cp -f "$REPO/config/includes.chroot/usr/share/applications/lcos-installer.desktop" "$S/merged/usr/share/applications/"
# TryExec stubs: every program the ISO's packages put in a bin directory.
cat "$ISO"/var/lib/dpkg/info/*.list | grep -E '^(/usr)?/s?bin/[^/]+$' | sed 's|.*/||' | sort -u |
	while read -r b; do ln -sf /bin/true "$S/stubs/$b"; done
PATH="$S/stubs" /usr/bin/python3 "$HERE/test_menu.py" "$S/merged" || rc=1

echo "### 2. maintainer scripts in a scratch root (bwrap fake root)"
rm -rf "$S/root"; cp -a "$ISO" "$S/root"
mkdir -p "$S/root/debs" "$S/root/fetched"
cp "$DC6" "$DC5" "$DESK" "$S/root/debs/"
cp "$SCP" "$CC" "$S/root/fetched/"
cp "$HERE/test_maintscripts.sh" "$S/root/tmp-test.sh"
bwrap --bind "$S/root" / --dev /dev --proc /proc --tmpfs /tmp \
	--unshare-user --uid 0 --gid 0 --unshare-pid --unshare-net --die-with-parent \
	--setenv PATH /usr/sbin:/usr/bin:/sbin:/bin --setenv LC_ALL C --setenv HOME /root \
	/bin/sh /tmp-test.sh || rc=1
exit $rc
