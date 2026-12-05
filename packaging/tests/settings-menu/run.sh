#!/bin/sh
# LCOS 1.1 Settings-menu removal tests. Nothing here touches the host
# system: the maintainer-script test runs as fake root (bwrap, user
# namespace) inside a scratch copy of the ISO tree.
#
#   run.sh ISO_TREE SCRATCH_DIR SCP_DEB LCOS_SETTINGS_DEB
#
# ISO_TREE  unpacked squashfs of an LCOS 1.1 beta ISO (110-05 used), read only
# SCRATCH   work dir (gets merged/, stubs/, root/; delete it afterwards)
# SCP_DEB   system-config-printer deb of the installed version (trigger test)
# LCOS_SETTINGS_DEB  lcos-settings >= 1.1.0-4 (see test_maintscripts.sh)
# Debs are taken from packaging/debs (build-110-system-debs.sh --only
# lcos-desktop-config,lcos-desktop first).
set -eu
HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
REPO=$(CDPATH= cd -- "$HERE/../../.." && pwd)
ISO=$(realpath "$1"); S=$(realpath -m "$2"); SCP=$(realpath "$3"); CC=$(realpath "$4")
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
cp "$REPO/packaging/debs/lcos-desktop-config_1.1.0-5_all.deb" "$REPO/packaging/debs/lcos-desktop_1.1.0-1_all.deb" "$S/root/debs/"
cp "$SCP" "$CC" "$S/root/fetched/"
cp "$HERE/test_maintscripts.sh" "$S/root/tmp-test.sh"
bwrap --bind "$S/root" / --dev /dev --proc /proc --tmpfs /tmp \
	--unshare-user --uid 0 --gid 0 --unshare-pid --unshare-net --die-with-parent \
	--setenv PATH /usr/sbin:/usr/bin:/sbin:/bin --setenv LC_ALL C --setenv HOME /root \
	/bin/sh /tmp-test.sh || rc=1
exit $rc
