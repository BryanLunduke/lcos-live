#!/bin/bash
# Build the LCOS 1.1.0 system overlay debs (unsigned). lcos-desktop-config 1.1.0-9 Depends mesa-utils so a 1.0.x → 1.1 upgrade pulls glxinfo/glxgears (#177); lcos-base 1.1.0-9 seeds grub-pc/install_devices in preinst so a Legacy BIOS 1.0.2 → 1.1 upgrade does not leave grub-pc half-configured; lcos-base 1.1.0-8 Depends lcos-bootmenu (>= 1.1.0-6) so a 1.0.x → 1.1 upgrade pulls the boot menu; lcos-bootmenu 1.1.0-6 is the one-time upgrade-install migration. lcos-base 1.1.0-7 is 1.1.0-6 plus the refind ESP preseed and the BIOS grub-pc/install_devices record (boot menu PR #25, 2026-12-03, merged with 1.1.0-6 on 2026-12-09); lcos-base 1.1.0-6 is identity LCOS 1.1 Beta 1 (VERSION no longer includes the base-distro codename, 2026-12-06); lcos-base 1.1.0-5 was identity LCOS 1.1 Beta 1 from packaging/lcos-release.conf (2026-12-02); lcos-archive-keyring 1.1.0-1 is the lcos-beta channel (list and n=lcos-beta 700 pin; lcos-beta suite only, never excalibur). lcos-base 1.1.0-4 (1.1.0-3 plus the SingleDriver snippet naming XLibre 25.1.11-1+lcos3; 1.1.0-3 added firmware-mediatek to the backports pin, 2026-11-27; 1.1.0-2 was the dirty writeback cap, LCOS #201, and the SingleDriver snippet plus Depends libegl1, #202). lcos-branding 1.1.0-1. lcos-desktop-config 1.1.0-6 (1.1.0-5 plus review fixes: nm-connection-editor --edit=<uuid> is passed as --connection=<uuid>; pavucontrol, blueman-manager and blueman-adapters are diverted; leftover <prog>.lcos without a diversion no longer aborts configure; Advanced Network / Print Settings menu entries are not shipped, so Other settings stays hidden on a stock install; editor 2026-12-06). lcos-desktop-config 1.1.0-5 was (no XFCE Settings menu: Command Center at the top of the Software menu, settings dialogs hidden, Command Center redirect diversions, volume plugin mixer opens Command Center Sound, blueman applet not autostarted; editor 2026-12-04). lcos-desktop 1.1.0-1 (drops pavucontrol; beta only). lcos-desktop-config 1.1.0-4 was (Lunduke Video replaces VLC as the video MIME default and is a Depends, 2026-11-28; 1.1.0-3 was NoDisplay for Print Settings, Advanced Network Configuration, Bluetooth Manager, Bluetooth Adapters, Panel, and Volume Control, 2026-11-27; 1.1.0-2 was Lunduke Terminal, Command Center, and the hot-plug display divert). lcos-zork 1.1.0-1 (launchers use lunduke-terminal). Other metapackages stay 0.9.4-1. lcos-bootmenu 1.1.0-3 (Pre-Depends lcos-base >= 1.1.0-7).
# (lcos-base Depends and pin as 1.0.1-5, incl. less, plus libegl1; lcos-desktop-config 1.1.0-4 is the Lunduke Video MIME default):
# lcos-base (identity 1.1.0; Depends eject, cifs-utils, keyutils,
# gvfs-backends, dialog as 0.9.2-5; ships the lcos-amd-backports.pref apt pin
# incl. i386 Mesa, #129), lcos-branding, lcos-desktop-config,
# lcos-appimage-thumbnailer, lcos-archive-keyring (key unchanged),
# lcos-desktop, lcos-theme-clearlooks, lcos-zork.
# Copied from build-101-system-debs.sh. Usage:
#   packaging/build-110-system-debs.sh [--seed] [--only pkg[,pkg...]]
# lcos-bootmenu 1.1.0-2 (amd64) is the UEFI rEFInd picker and the GRUB theme.
# 1.1.0-1 was the first build. It is not a version bump of any other package.
# --seed copies the debs into config/packages.chroot, moves older versions
# of the same packages there to packages.chroot/superseded/ (gitignored), and rewrites SHA256SUMS for every top-level deb.
# Builds straight from packaging/src/<pkg>. Editor signs later.
set -euo pipefail
ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/packaging/src"
DEBDIR="$ROOT/packaging/debs"
mkdir -p "$DEBDIR"

build() {
	local name="$1" ver="$2" root="$SRC/$1"
	grep -q "^Version: ${ver}\$" "$root/DEBIAN/control" || { echo "version mismatch $name" >&2; exit 2; }
	local isize
	isize=$(du -sk --exclude=DEBIAN "$root" | awk '{print $1}')
	sed -i "s/^Installed-Size:.*/Installed-Size: ${isize}/" "$root/DEBIAN/control"
	( cd "$root" && find . -type f ! -path './DEBIAN/*' -print0 | sort -z \
		| xargs -0 md5sum | sed 's|  \./|  |' ) > "$root/DEBIAN/md5sums"
	chmod 0755 "$root/DEBIAN"
	chmod 0644 "$root/DEBIAN/control" "$root/DEBIAN/md5sums"
	for c in conffiles triggers; do [ -f "$root/DEBIAN/$c" ] && chmod 0644 "$root/DEBIAN/$c"; done
	for s in postinst postrm preinst prerm; do
		[ -f "$root/DEBIAN/$s" ] && chmod 0755 "$root/DEBIAN/$s"
	done
	find "$root" -path "$root/DEBIAN" -prune -o -type d -exec chmod 0755 {} +
	# executables we ship
	for x in usr/libexec/lcos-desktop-config/cc-redirect usr/local/sbin/lcos-write-os-release usr/lib/lcos/lcos-display-fix usr/lib/lcos/plymouth-quit-greeter usr/bin/lcos-appimage-thumbnailer usr/lib/lcos/lcos-reboot-required etc/grub.d/05_lcos_quirks etc/grub.d/00_00_lcos_keymap etc/grub.d/06_lcos_bootmenu etc/grub.d/15_lcos_safe_graphics usr/sbin/lcos-bootmenu usr/libexec/system-sleep/lcos-sleep; do
		[ -f "$root/$x" ] && chmod 0755 "$root/$x"
	done
	local arch
	arch=$(awk '/^Architecture:/{print $2; exit}' "$root/DEBIAN/control")
	[ -n "$arch" ] || arch=all
	local out="$DEBDIR/${name}_${ver}_${arch}.deb"
	rm -f "$out"
	fakeroot dpkg-deb --root-owner-group -Zxz --build "$root" "$out" >/dev/null
	echo "BUILT $out $(sha256sum "$out" | cut -d' ' -f1)"
}

VER=0.9.4-1
CLVER=0.9.4-2
BASEVER=1.1.0-10
KEYVER=1.1.0-1
DCVER=1.1.0-9
DESKVER=1.1.0-1
BRVER=1.1.0-2
ZORKVER=1.1.0-1
BOOTVER=1.1.0-7
ver_of() { case "$1" in lcos-theme-clearlooks) echo "$CLVER";; lcos-base) echo "$BASEVER";; lcos-archive-keyring) echo "$KEYVER";; lcos-branding) echo "$BRVER";; lcos-desktop-config) echo "$DCVER";; lcos-desktop) echo "$DESKVER";; lcos-zork) echo "$ZORKVER";; lcos-bootmenu) echo "$BOOTVER";; *) echo "$VER";; esac; }
PKGS="lcos-branding lcos-base lcos-desktop-config lcos-appimage-thumbnailer lcos-archive-keyring lcos-desktop lcos-theme-clearlooks lcos-zork lcos-bootmenu"
SEED=
while [ $# -gt 0 ]; do
	case "$1" in
	--seed) SEED=1 ;;
	--only) shift; PKGS=$(echo "$1" | tr , ' ') ;;
	*) echo "unknown arg $1" >&2; exit 2 ;;
	esac
	shift
done
# LCOS 1.1 Beta (2026-12-02): identity files come from packaging/lcos-release.conf.
case " $PKGS " in *" lcos-base "*) "$ROOT/packaging/lcos-identity.sh" check ;; esac
for p in $PKGS; do build "$p" "$(ver_of "$p")"; done

if [ -n "$SEED" ]; then
	PC="$ROOT/config/packages.chroot"
	for p in $PKGS; do
		PV=$(ver_of "$p")
		arch=$(awk '/^Architecture:/{print $2; exit}' "$SRC/$p/DEBIAN/control")
		[ -n "$arch" ] || arch=all
		dest="${p}_${PV}_${arch}.deb"
		for old in "$PC/${p}"_*.deb; do
			[ -e "$old" ] && [ "$(basename "$old")" != "$dest" ] && { echo "SUPERSEDED $(basename "$old")"; mkdir -p "$PC/superseded"; mv -n "$old" "$PC/superseded/"; }
		done
		cp -f "$DEBDIR/$dest" "$PC/"
		echo "SEEDED $dest"
		# Fail if lcos-beta already published this version with different bytes.
		# A missing index is a warning (offline bake). tools/stage-lcos-beta.sh
		# lives in lcosrepo1 and should call the same helper before restaging.
		"$ROOT/packaging/check-beta-deb-reuse.sh" "$PC/$dest"
	done
	( cd "$PC" && sha256sum -- *.deb > SHA256SUMS && sha256sum -c --quiet SHA256SUMS && echo "SHA256SUMS: $(wc -l < SHA256SUMS) debs OK" )
fi
