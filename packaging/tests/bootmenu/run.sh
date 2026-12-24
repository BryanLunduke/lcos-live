#!/bin/sh
# Self-contained tests for the 1.0.x → 1.1 lcos-bootmenu upgrade path.
# Uses temporary mock ESP / boot / efivars trees. Does not touch the
# host ESP, NVRAM, or GRUB install.
set -eu

# shellcheck disable=SC1007
ROOT="$(CDPATH= cd -- "$(dirname "$0")/../../.." && pwd)"
SCRIPT="$ROOT/packaging/src/lcos-bootmenu/usr/sbin/lcos-bootmenu"
POSTINST="$ROOT/packaging/src/lcos-bootmenu/DEBIAN/postinst"
SHARE="$ROOT/packaging/src/lcos-bootmenu/usr/share/lcos-bootmenu"
REFIND_EFI="$ROOT/packaging/src/lcos-bootmenu/usr/lib/lcos-bootmenu/refind_x64.efi"
FAIL=0
PASS=0

pass() { echo "ok - $1"; PASS=$((PASS + 1)); }
fail() { echo "not ok - $1" >&2; FAIL=$((FAIL + 1)); }
t() {
	msg=$1
	shift
	if "$@"; then pass "$msg"; else fail "$msg"; fi
}

WORKDIR=$(mktemp -d /tmp/lcos-bootmenu-upgrade.XXXXXX)
trap 'chmod -R u+w "$WORKDIR" 2>/dev/null || true; rm -rf "$WORKDIR"' EXIT

MOCKBIN="$WORKDIR/bin"
mkdir -p "$MOCKBIN"
cat > "$MOCKBIN/update-grub" << 'EOF'
#!/bin/sh
echo "update-grub $*" >> "${LCOS_TEST_MKCONFIG_LOG:-/dev/null}"
exit 0
EOF
cat > "$MOCKBIN/grub-mkconfig" << 'EOF'
#!/bin/sh
echo "grub-mkconfig $*" >> "${LCOS_TEST_MKCONFIG_LOG:-/dev/null}"
exit 0
EOF
cat > "$MOCKBIN/efibootmgr" << 'EOF'
#!/bin/sh
echo "efibootmgr $*" >> "${LCOS_TEST_EFIBOOTMGR_LOG:-/dev/null}"
if [ "${1:-}" = "-v" ] || [ "${1:-}" = "" ]; then
	echo "Boot0001* LCOS Boot Menu"
fi
exit 0
EOF
cat > "$MOCKBIN/debconf-set-selections" << 'EOF'
#!/bin/sh
cat >/dev/null
exit 0
EOF
chmod 0755 "$MOCKBIN/update-grub" "$MOCKBIN/grub-mkconfig" "$MOCKBIN/efibootmgr" \
	"$MOCKBIN/debconf-set-selections"

setup_case() {
	name=$1
	CASE="$WORKDIR/$name"
	rm -rf "$CASE"
	mkdir -p "$CASE/esp/EFI/debian" "$CASE/esp/EFI/BOOT" "$CASE/boot/grub" \
		"$CASE/grub.d" "$CASE/refind/icons" "$CASE/refind/drivers_x64" \
		"$CASE/efivars" "$CASE/state" "$CASE/etc-lcos" "$CASE/log"
	printf 'LCOS-GRUB-BINARY\n' > "$CASE/esp/EFI/debian/grubx64.efi"
	printf 'LCOS-GRUB-BINARY\n' > "$CASE/esp/EFI/BOOT/BOOTX64.EFI"
	printf 'dummy-refind\n' > "$CASE/refind/refind_x64.efi"
	: > "$CASE/mkconfig.log"
	: > "$CASE/efibootmgr.log"
	export CASE
}

run_bootmenu() {
	PATH="$MOCKBIN:$PATH" \
	LCOS_BOOTMENU_SHARE="$SHARE" \
	LCOS_BOOTMENU_REFIND_EFI="$REFIND_EFI" \
	LCOS_BOOTMENU_REFIND_DIR="$CASE/refind" \
	LCOS_BOOTMENU_ESP="$CASE/esp" \
	LCOS_BOOTMENU_BOOT="$CASE/boot" \
	LCOS_BOOTMENU_GRUB_D="$CASE/grub.d" \
	LCOS_BOOTMENU_STAMP="$CASE/state/bootmenu-migrated" \
	LCOS_BOOTMENU_DISABLED="$CASE/etc-lcos/bootmenu-disabled" \
	LCOS_BOOTMENU_UPGRADE_LOG="$CASE/log/lcos-bootmenu-upgrade.log" \
	LCOS_BOOTMENU_EFIVARS="$CASE/efivars" \
	LCOS_BOOTMENU_LOCKDOWN="$CASE/lockdown" \
	LCOS_BOOTMENU_LIVE_MEDIUM="$CASE/live-medium" \
	LCOS_BOOTMENU_LIVE_MOUNT="$CASE/live-mount" \
	LCOS_BOOTMENU_SKIP_EFIVARS=1 \
	LCOS_BOOTMENU_SKIP_KEYMAP=1 \
	LCOS_BOOTMENU_FORCE_MKCONFIG=1 \
	LCOS_TEST_MKCONFIG_LOG="$CASE/mkconfig.log" \
	LCOS_TEST_EFIBOOTMGR_LOG="$CASE/efibootmgr.log" \
	"$SCRIPT" "$@"
}

run_postinst() {
	PATH="$MOCKBIN:$CASE/postbin:$PATH" \
	LCOS_BOOTMENU_SHARE="$SHARE" \
	LCOS_BOOTMENU_REFIND_EFI="$REFIND_EFI" \
	LCOS_BOOTMENU_REFIND_DIR="$CASE/refind" \
	LCOS_BOOTMENU_ESP="$CASE/esp" \
	LCOS_BOOTMENU_BOOT="$CASE/boot" \
	LCOS_BOOTMENU_GRUB_D="$CASE/grub.d" \
	LCOS_BOOTMENU_STAMP="$CASE/state/bootmenu-migrated" \
	LCOS_BOOTMENU_DISABLED="$CASE/etc-lcos/bootmenu-disabled" \
	LCOS_BOOTMENU_UPGRADE_LOG="$CASE/log/lcos-bootmenu-upgrade.log" \
	LCOS_BOOTMENU_EFIVARS="$CASE/efivars" \
	LCOS_BOOTMENU_LOCKDOWN="$CASE/lockdown" \
	LCOS_BOOTMENU_LIVE_MEDIUM="$CASE/live-medium" \
	LCOS_BOOTMENU_LIVE_MOUNT="$CASE/live-mount" \
	LCOS_BOOTMENU_SKIP_EFIVARS=1 \
	LCOS_BOOTMENU_SKIP_KEYMAP=1 \
	LCOS_BOOTMENU_FORCE_MKCONFIG=1 \
	LCOS_BOOTMENU_PLATFORM="${LCOS_BOOTMENU_PLATFORM:-uefi}" \
	LCOS_TEST_MKCONFIG_LOG="$CASE/mkconfig.log" \
	LCOS_TEST_EFIBOOTMGR_LOG="$CASE/efibootmgr.log" \
	sh "$POSTINST" configure
}

install_postinst_wrapper() {
	mkdir -p "$CASE/postbin"
	cat > "$CASE/postbin/lcos-bootmenu" << EOF
#!/bin/sh
exec "$SCRIPT" "\$@"
EOF
	chmod 0755 "$CASE/postbin/lcos-bootmenu"
}

grub_sum() { md5sum "$CASE/esp/EFI/debian/grubx64.efi" | awk '{print $1}'; }
fallback_sum() { md5sum "$CASE/esp/EFI/BOOT/BOOTX64.EFI" | awk '{print $1}'; }

echo "== syntax =="
t "lcos-bootmenu bash -n" bash -n "$SCRIPT"
t "postinst sh -n" sh -n "$POSTINST"
t "this test script sh -n" sh -n "$0"

echo "== chroot / live skip (no stamp) =="
setup_case chroot
before=$(grub_sum)
LCOS_BOOTMENU_PLATFORM=uefi LCOS_BOOTMENU_TEST_CHROOT=1 run_bootmenu upgrade-install >/dev/null
t "chroot: stamp not written" test ! -f "$CASE/state/bootmenu-migrated"
t "chroot: ESP has no rEFInd" test ! -d "$CASE/esp/EFI/refind"
t "chroot: GRUB unchanged" test "$(grub_sum)" = "$before"

setup_case dpkgroot
DPKG_ROOT=/tmp/fake-root LCOS_BOOTMENU_PLATFORM=uefi run_bootmenu upgrade-install >/dev/null
t "DPKG_ROOT: stamp not written" test ! -f "$CASE/state/bootmenu-migrated"
t "DPKG_ROOT: ESP has no rEFInd" test ! -d "$CASE/esp/EFI/refind"

setup_case live
mkdir -p "$CASE/live-medium"
LCOS_BOOTMENU_PLATFORM=uefi run_bootmenu upgrade-install >/dev/null
t "live medium: stamp not written" test ! -f "$CASE/state/bootmenu-migrated"
t "live medium: ESP has no rEFInd" test ! -d "$CASE/esp/EFI/refind"

setup_case live-postinst
install_postinst_wrapper
mkdir -p "$CASE/live-mount"
LCOS_BOOTMENU_PLATFORM=uefi run_postinst >/dev/null
t "postinst live: stamp not written" test ! -f "$CASE/state/bootmenu-migrated"

setup_case chroot-postinst
install_postinst_wrapper
cat > "$CASE/postbin/ischroot" << 'EOF'
#!/bin/sh
exit 0
EOF
chmod 0755 "$CASE/postbin/ischroot"
LCOS_BOOTMENU_PLATFORM=uefi run_postinst >/dev/null
t "postinst chroot: stamp not written" test ! -f "$CASE/state/bootmenu-migrated"
t "postinst chroot: ESP has no rEFInd" test ! -d "$CASE/esp/EFI/refind"

echo "== BIOS upgrade =="
setup_case bios
before=$(grub_sum)
fb=$(fallback_sum)
LCOS_BOOTMENU_PLATFORM=bios run_bootmenu upgrade-install >/dev/null
t "BIOS: stamp written" test -f "$CASE/state/bootmenu-migrated"
t "BIOS: ESP has no rEFInd" test ! -d "$CASE/esp/EFI/refind"
t "BIOS: GRUB unchanged" test "$(grub_sum)" = "$before"
t "BIOS: fallback unchanged" test "$(fallback_sum)" = "$fb"
t "BIOS: update-grub ran" grep -q . "$CASE/mkconfig.log"
t "BIOS: log mentions BIOS" grep -q 'BIOS:' "$CASE/log/lcos-bootmenu-upgrade.log"

echo "== UEFI Secure Boot =="
setup_case secureboot
# efivarfs payload: 4 attribute bytes then value 0x01. Octal keeps this
# portable under dash, which does not honour \xHH in printf.
printf '\007\000\000\000\001' > "$CASE/efivars/SecureBoot-8be4df61-93ca-11d2-aa0d-00e098032b8c"
before=$(grub_sum)
LCOS_BOOTMENU_PLATFORM=uefi run_bootmenu upgrade-install >/dev/null
t "Secure Boot: stamp written" test -f "$CASE/state/bootmenu-migrated"
t "Secure Boot: ESP has no rEFInd" test ! -d "$CASE/esp/EFI/refind"
t "Secure Boot: GRUB unchanged" test "$(grub_sum)" = "$before"
t "Secure Boot: update-grub ran" grep -q . "$CASE/mkconfig.log"
t "Secure Boot: log mentions Secure Boot" grep -qi 'Secure Boot' "$CASE/log/lcos-bootmenu-upgrade.log"

setup_case lockdown
printf 'none [integrity] confidentiality\n' > "$CASE/lockdown"
LCOS_BOOTMENU_PLATFORM=uefi run_bootmenu upgrade-install >/dev/null
t "lockdown: stamp written" test -f "$CASE/state/bootmenu-migrated"
t "lockdown: ESP has no rEFInd" test ! -d "$CASE/esp/EFI/refind"
t "lockdown: log mentions Secure Boot" grep -qi 'Secure Boot' "$CASE/log/lcos-bootmenu-upgrade.log"

echo "== foreign rEFInd =="
setup_case foreign
mkdir -p "$CASE/esp/EFI/refind"
printf 'foreign-refind\n' > "$CASE/esp/EFI/refind/refind_x64.efi"
printf 'foreign-conf\n' > "$CASE/esp/EFI/refind/refind.conf"
before=$(grub_sum)
LCOS_BOOTMENU_PLATFORM=uefi run_bootmenu upgrade-install >/dev/null
t "foreign: stamp written" test -f "$CASE/state/bootmenu-migrated"
t "foreign: no LCOS marker" test ! -f "$CASE/esp/EFI/refind/.lcos-bootmenu"
t "foreign: binary untouched" grep -qx 'foreign-refind' "$CASE/esp/EFI/refind/refind_x64.efi"
t "foreign: conf untouched" grep -qx 'foreign-conf' "$CASE/esp/EFI/refind/refind.conf"
t "foreign: GRUB unchanged" test "$(grub_sum)" = "$before"
t "foreign: log mentions foreign" grep -qi 'foreign' "$CASE/log/lcos-bootmenu-upgrade.log"

echo "== low ESP free space =="
setup_case lowspace
cat > "$MOCKBIN/df" << 'EOF'
#!/bin/sh
# Pretend the ESP has 10 MiB free.
if [ "${1:-}" = "-Pk" ]; then
	echo "Filesystem 1024-blocks Used Available Capacity Mounted on"
	echo "/dev/mock-esp 20480 10240 10240 50% /boot/efi"
	exit 0
fi
exec /bin/df "$@"
EOF
chmod 0755 "$MOCKBIN/df"
before=$(grub_sum)
LCOS_BOOTMENU_PLATFORM=uefi run_bootmenu upgrade-install >/dev/null
t "low space: stamp written" test -f "$CASE/state/bootmenu-migrated"
t "low space: ESP has no rEFInd" test ! -d "$CASE/esp/EFI/refind"
t "low space: GRUB unchanged" test "$(grub_sum)" = "$before"
t "low space: log mentions free" grep -qi 'free' "$CASE/log/lcos-bootmenu-upgrade.log"
rm -f "$MOCKBIN/df"

echo "== read-only ESP =="
setup_case roesp
before=$(grub_sum)
chmod a-w "$CASE/esp"
LCOS_BOOTMENU_PLATFORM=uefi run_bootmenu upgrade-install >/dev/null || true
chmod u+w "$CASE/esp"
t "read-only ESP: stamp written" test -f "$CASE/state/bootmenu-migrated"
t "read-only ESP: no rEFInd" test ! -d "$CASE/esp/EFI/refind"
t "read-only ESP: GRUB unchanged" test "$(grub_sum)" = "$before"
t "read-only ESP: log mentions read-write" grep -qi 'read-write' "$CASE/log/lcos-bootmenu-upgrade.log"

echo "== happy-path UEFI 1.0.x → 1.1 upgrade =="
setup_case happy
before=$(grub_sum)
fb=$(fallback_sum)
LCOS_BOOTMENU_PLATFORM=uefi run_bootmenu upgrade-install >/dev/null
t "happy: stamp written" test -f "$CASE/state/bootmenu-migrated"
t "happy: LCOS marker written" test -f "$CASE/esp/EFI/refind/.lcos-bootmenu"
t "happy: rEFInd binary copied" test -f "$CASE/esp/EFI/refind/refind_x64.efi"
t "happy: system GRUB untouched" test "$(grub_sum)" = "$before"
t "happy: log mentions installed LCOS rEFInd" grep -q 'installed LCOS rEFInd' "$CASE/log/lcos-bootmenu-upgrade.log"
# Fallback is replaced only when it is a copy of our GRUB; the saved
# original must exist and the system GRUB binary stays the same bytes.
t "happy: saved fallback exists" test -f "$CASE/esp/EFI/BOOT/BOOTX64.EFI.lcos-saved"
t "happy: saved fallback matches original GRUB" test "$(md5sum "$CASE/esp/EFI/BOOT/BOOTX64.EFI.lcos-saved" | awk '{print $1}')" = "$fb"

echo "== existing marker refreshes and stamps =="
setup_case marker
mkdir -p "$CASE/esp/EFI/refind"
printf 'lcos-bootmenu-manifest 1\n' > "$CASE/esp/EFI/refind/.lcos-bootmenu"
printf 'old\n' > "$CASE/esp/EFI/refind/refind_x64.efi"
LCOS_BOOTMENU_PLATFORM=uefi run_bootmenu upgrade-install >/dev/null
t "marker: stamp written" test -f "$CASE/state/bootmenu-migrated"
t "marker: still our marker" test -f "$CASE/esp/EFI/refind/.lcos-bootmenu"
t "marker: log mentions refreshed" grep -qi 'refresh' "$CASE/log/lcos-bootmenu-upgrade.log"

echo "== remove opt-out, second postinst does not reinstall =="
setup_case optout
LCOS_BOOTMENU_PLATFORM=uefi run_bootmenu upgrade-install >/dev/null
t "optout setup: marker present" test -f "$CASE/esp/EFI/refind/.lcos-bootmenu"
LCOS_BOOTMENU_PLATFORM=uefi run_bootmenu remove >/dev/null
t "remove: opt-out file written" test -f "$CASE/etc-lcos/bootmenu-disabled"
t "remove: marker gone" test ! -f "$CASE/esp/EFI/refind/.lcos-bootmenu"
install_postinst_wrapper
LCOS_BOOTMENU_PLATFORM=uefi run_postinst >/dev/null
t "second postinst: rEFInd not reinstalled" test ! -f "$CASE/esp/EFI/refind/.lcos-bootmenu"
t "second postinst: opt-out still present" test -f "$CASE/etc-lcos/bootmenu-disabled"
t "second postinst: log mentions opt-out" grep -qi 'opt-out' "$CASE/log/lcos-bootmenu-upgrade.log"

echo "== explicit install clears opt-out =="
LCOS_BOOTMENU_PLATFORM=uefi run_bootmenu install >/dev/null
t "install: opt-out cleared" test ! -f "$CASE/etc-lcos/bootmenu-disabled"
t "install: marker restored" test -f "$CASE/esp/EFI/refind/.lcos-bootmenu"

echo "== status output =="
setup_case status
LCOS_BOOTMENU_PLATFORM=uefi run_bootmenu upgrade-install >/dev/null
status_out=$(LCOS_BOOTMENU_PLATFORM=uefi run_bootmenu status)
echo "$status_out"
t "status: firmware uefi" echo "$status_out" | grep -qx 'firmware: uefi'
t "status: marker yes" echo "$status_out" | grep -qx 'marker: yes'
t "status: migrated yes" echo "$status_out" | grep -qx 'migrated: yes'
t "status: disabled no" echo "$status_out" | grep -qx 'disabled: no'
t "status: refind installed" echo "$status_out" | grep -qx 'refind: installed'
t "status: grub-directory debian" echo "$status_out" | grep -qx 'grub-directory: debian'

echo "== already migrated is a no-op without marker =="
setup_case stamped
printf 'done\n' > "$CASE/state/bootmenu-migrated"
before=$(grub_sum)
LCOS_BOOTMENU_PLATFORM=uefi run_bootmenu upgrade-install >/dev/null
t "stamped: ESP still empty of rEFInd" test ! -d "$CASE/esp/EFI/refind"
t "stamped: GRUB unchanged" test "$(grub_sum)" = "$before"

echo
echo "$PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
