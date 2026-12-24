#!/bin/sh
# Tests for lcos-base 1.1.0-9 (#212): preinst seeds
# grub-pc/install_devices on a real Legacy BIOS system before grub-pc
# configures in the same apt run. Does not touch the host debconf
# database, GRUB, or firmware.
set -eu

# shellcheck disable=SC1007
ROOT="$(CDPATH= cd -- "$(dirname "$0")/../../.." && pwd)"
PREINST="$ROOT/packaging/src/lcos-base/DEBIAN/preinst"
POSTINST="$ROOT/packaging/src/lcos-base/DEBIAN/postinst"
FAIL=0
PASS=0

pass() { echo "ok - $1"; PASS=$((PASS + 1)); }
fail() { echo "not ok - $1" >&2; FAIL=$((FAIL + 1)); }
t() {
	msg=$1
	shift
	if "$@"; then pass "$msg"; else fail "$msg"; fi
}

WORKDIR=$(mktemp -d /tmp/lcos-base-preinst.XXXXXX)
trap 'chmod -R u+w "$WORKDIR" 2>/dev/null || true; rm -rf "$WORKDIR"' EXIT

# Host tools, minus the commands we mock, so a missing mock cannot fall
# through to the real debconf database or grub-probe.
SAFEBIN="$WORKDIR/safebin"
mkdir -p "$SAFEBIN"
for dir in /usr/sbin /usr/bin /sbin /bin; do
	[ -d "$dir" ] || continue
	for src in "$dir"/*; do
		[ -e "$src" ] || continue
		name=${src##*/}
		case "$name" in
			ischroot|dpkg-query|grub-probe|debconf-communicate|debconf-set-selections)
				continue
				;;
		esac
		[ -e "$SAFEBIN/$name" ] || ln -sf "$src" "$SAFEBIN/$name"
	done
done

MOCKBIN="$WORKDIR/bin"
mkdir -p "$MOCKBIN"

write_mocks() {
	cat > "$MOCKBIN/ischroot" << 'EOF'
#!/bin/sh
exit 1
EOF
	cat > "$MOCKBIN/dpkg-query" << 'EOF'
#!/bin/sh
# Minimal dpkg-query -W for grub-pc presence checks.
pkg=
fmt=
while [ $# -gt 0 ]; do
	case "$1" in
		-W) ;;
		-f=*) fmt=${1#-f=} ;;
		-f) shift; fmt=$1 ;;
		*) pkg=$1 ;;
	esac
	shift
done
if [ "$pkg" != grub-pc ]; then
	exit 1
fi
if [ "${LCOS_TEST_GRUB_PC:-installed}" = missing ]; then
	exit 1
fi
case "$fmt" in
	*'${Status}'*)
		case "${LCOS_TEST_GRUB_PC:-installed}" in
			unpacked) echo "install ok unpacked" ;;
			half-configured) echo "install ok half-configured" ;;
			*) echo "install ok installed" ;;
		esac
		;;
	*)
		echo "grub-pc	2.12-9"
		;;
esac
exit 0
EOF
	cat > "$MOCKBIN/grub-probe" << 'EOF'
#!/bin/sh
echo "${LCOS_TEST_GRUB_DISK:-/dev/vda}"
exit 0
EOF
	cat > "$MOCKBIN/debconf-communicate" << 'EOF'
#!/bin/sh
# Read GET lines from stdin; answer with the mocked current value.
while IFS= read -r line; do
	case "$line" in
		GET\ grub-pc/install_devices)
			printf '0 %s\n' "${LCOS_TEST_INSTALL_DEVICES:-}"
			;;
		*)
			printf '0 \n'
			;;
	esac
done
exit 0
EOF
	cat > "$MOCKBIN/debconf-set-selections" << 'EOF'
#!/bin/sh
log=${LCOS_TEST_DEBCONF_LOG:-/dev/null}
cat >> "$log"
exit 0
EOF
	chmod 0755 "$MOCKBIN/ischroot" "$MOCKBIN/dpkg-query" "$MOCKBIN/grub-probe" \
		"$MOCKBIN/debconf-communicate" "$MOCKBIN/debconf-set-selections"
}

setup_case() {
	name=$1
	CASE="$WORKDIR/$name"
	rm -rf "$CASE"
	mkdir -p "$CASE/boot/grub/i386-pc" "$CASE/live-medium-missing" \
		"$CASE/live-mount-missing" "$CASE/efi-missing"
	: > "$CASE/boot/grub/i386-pc/core.img"
	: > "$CASE/debconf.log"
	export CASE
}

run_preinst() {
	PATH="$MOCKBIN:$SAFEBIN" \
	LCOS_BASE_BOOT="$CASE/boot" \
	LCOS_BASE_EFI="$CASE/efi" \
	LCOS_BASE_LIVE_MEDIUM="$CASE/live-medium" \
	LCOS_BASE_LIVE_MOUNT="$CASE/live-mount" \
	LCOS_TEST_DEBCONF_LOG="$CASE/debconf.log" \
	LCOS_TEST_INSTALL_DEVICES="${LCOS_TEST_INSTALL_DEVICES:-}" \
	DPKG_MAINTSCRIPT_NAME=preinst \
	DPKG_MAINTSCRIPT_PACKAGE=lcos-base \
	DPKG_MAINTSCRIPT_ARCH=all \
	LCOS_TEST_GRUB_PC="${LCOS_TEST_GRUB_PC:-installed}" \
	LCOS_TEST_GRUB_DISK="${LCOS_TEST_GRUB_DISK:-/dev/vda}" \
	"$PREINST" "$@"
}

seeded_disk() {
	grep -q 'grub-pc grub-pc/install_devices multiselect /dev/vda' "$CASE/debconf.log"
}

cleared_flags() {
	grep -q 'grub-pc grub-pc/install_devices_empty boolean false' "$CASE/debconf.log" &&
		grep -q 'grub-pc grub-pc/install_devices_failed_upgrade boolean false' "$CASE/debconf.log"
}

refind_seeded() {
	grep -q 'refind refind/install_to_esp boolean false' "$CASE/debconf.log"
}

no_grub_pc_seed() {
	! grep -q 'grub-pc' "$CASE/debconf.log"
}

no_install_devices_rewrite() {
	! grep -q 'grub-pc grub-pc/install_devices multiselect' "$CASE/debconf.log"
}

no_flag_clear() {
	! grep -q 'install_devices_failed_upgrade' "$CASE/debconf.log"
}

no_refind_seed() {
	! grep -q 'refind' "$CASE/debconf.log"
}

echo "== syntax =="
t "preinst sh -n" sh -n "$PREINST"
t "postinst sh -n" sh -n "$POSTINST"
t "this test script sh -n" sh -n "$0"
t "preinst is executable" test -x "$PREINST"

write_mocks

echo "== BIOS empty install_devices: seed =="
setup_case bios-empty
LCOS_TEST_INSTALL_DEVICES='' run_preinst upgrade 1.0.2-1 >/dev/null
t "BIOS empty: seeds /dev/vda" seeded_disk
t "BIOS empty: clears empty and failed_upgrade flags" cleared_flags
t "BIOS empty: still preseeds refind/install_to_esp=false" refind_seeded

setup_case bios-install
LCOS_TEST_INSTALL_DEVICES='' run_preinst install >/dev/null
t "BIOS install action: seeds /dev/vda" seeded_disk
t "BIOS install action: refind preseed kept" refind_seeded

setup_case bios-unpacked
LCOS_TEST_GRUB_PC=unpacked LCOS_TEST_INSTALL_DEVICES='' run_preinst upgrade 1.1.0-8 >/dev/null
t "BIOS grub-pc unpacked: seeds /dev/vda" seeded_disk

echo "== already configured: no-op =="
setup_case bios-configured
LCOS_TEST_INSTALL_DEVICES=/dev/vda run_preinst upgrade 1.0.2-1 >/dev/null
t "already configured: does not rewrite install_devices" no_install_devices_rewrite
t "already configured: does not clear flags" no_flag_clear
t "already configured: refind preseed kept" refind_seeded

echo "== skip UEFI / chroot / DPKG_ROOT / live =="
setup_case uefi
mkdir -p "$CASE/efi"
LCOS_TEST_INSTALL_DEVICES='' run_preinst upgrade 1.0.2-1 >/dev/null
t "UEFI: does not seed grub-pc" no_grub_pc_seed
t "UEFI: still preseeds refind/install_to_esp=false" refind_seeded

setup_case chroot
LCOS_BASE_TEST_CHROOT=1 LCOS_TEST_INSTALL_DEVICES='' run_preinst upgrade 1.0.2-1 >/dev/null
t "chroot env: does not seed grub-pc" no_grub_pc_seed
t "chroot env: still preseeds refind" refind_seeded

setup_case ischroot
cat > "$MOCKBIN/ischroot" << 'EOF'
#!/bin/sh
exit 0
EOF
chmod 0755 "$MOCKBIN/ischroot"
LCOS_TEST_INSTALL_DEVICES='' run_preinst upgrade 1.0.2-1 >/dev/null
t "ischroot: does not seed grub-pc" no_grub_pc_seed
# restore not-chroot mock
cat > "$MOCKBIN/ischroot" << 'EOF'
#!/bin/sh
exit 1
EOF
chmod 0755 "$MOCKBIN/ischroot"

setup_case dpkgroot
DPKG_ROOT=/tmp/fake-root LCOS_TEST_INSTALL_DEVICES='' run_preinst upgrade 1.0.2-1 >/dev/null
t "DPKG_ROOT: does not seed grub-pc" no_grub_pc_seed
t "DPKG_ROOT: still preseeds refind" refind_seeded

setup_case live-medium
mkdir -p "$CASE/live-medium"
LCOS_TEST_INSTALL_DEVICES='' run_preinst upgrade 1.0.2-1 >/dev/null
t "live medium: does not seed grub-pc" no_grub_pc_seed

setup_case live-mount
mkdir -p "$CASE/live-mount"
LCOS_TEST_INSTALL_DEVICES='' run_preinst upgrade 1.0.2-1 >/dev/null
t "live mount: does not seed grub-pc" no_grub_pc_seed

echo "== skip when grub-pc or BIOS files are missing =="
setup_case no-core
rm -f "$CASE/boot/grub/i386-pc/core.img"
LCOS_TEST_INSTALL_DEVICES='' run_preinst upgrade 1.0.2-1 >/dev/null
t "no core.img: does not seed grub-pc" no_grub_pc_seed

setup_case no-grub-pc
LCOS_TEST_GRUB_PC=missing LCOS_TEST_INSTALL_DEVICES='' run_preinst upgrade 1.0.2-1 >/dev/null
t "grub-pc missing: does not seed" no_grub_pc_seed

setup_case abort-upgrade
LCOS_TEST_INSTALL_DEVICES='' run_preinst abort-upgrade 1.1.0-9 >/dev/null
t "abort-upgrade: does not seed grub-pc" no_grub_pc_seed
t "abort-upgrade: does not preseed refind" no_refind_seed

echo "== fail-open when tools are missing =="
setup_case missing-debconf
rm -f "$MOCKBIN/debconf-set-selections"
if LCOS_TEST_INSTALL_DEVICES='' run_preinst upgrade 1.0.2-1 >/dev/null; then
	pass "missing debconf-set-selections: preinst exits 0"
else
	fail "missing debconf-set-selections: preinst exits 0"
fi
write_mocks

setup_case missing-probe
rm -f "$MOCKBIN/grub-probe"
if LCOS_TEST_INSTALL_DEVICES='' run_preinst upgrade 1.0.2-1 >/dev/null; then
	pass "missing grub-probe: preinst exits 0"
else
	fail "missing grub-probe: preinst exits 0"
fi
t "missing grub-probe: does not seed grub-pc" no_grub_pc_seed
write_mocks

setup_case missing-communicate
rm -f "$MOCKBIN/debconf-communicate"
# Without a reader, current is treated as empty and the disk is recorded.
LCOS_TEST_INSTALL_DEVICES='' run_preinst upgrade 1.0.2-1 >/dev/null
t "missing debconf-communicate: still seeds when empty" seeded_disk
write_mocks

setup_case probe-fails
cat > "$MOCKBIN/grub-probe" << 'EOF'
#!/bin/sh
exit 1
EOF
chmod 0755 "$MOCKBIN/grub-probe"
if LCOS_TEST_INSTALL_DEVICES='' run_preinst upgrade 1.0.2-1 >/dev/null; then
	pass "grub-probe failure: preinst exits 0"
else
	fail "grub-probe failure: preinst exits 0"
fi
t "grub-probe failure: does not seed grub-pc" no_grub_pc_seed
write_mocks

setup_case setsel-fails
cat > "$MOCKBIN/debconf-set-selections" << 'EOF'
#!/bin/sh
cat >/dev/null
exit 1
EOF
chmod 0755 "$MOCKBIN/debconf-set-selections"
if LCOS_TEST_INSTALL_DEVICES='' run_preinst upgrade 1.0.2-1 >/dev/null 2>&1; then
	pass "debconf-set-selections failure: preinst exits 0"
else
	fail "debconf-set-selections failure: preinst exits 0"
fi
write_mocks

echo "== postinst stays idempotent in source =="
t "postinst still seeds only when empty" grep -q 'if \[ -z "\$current" \]' "$POSTINST"
t "postinst still skips chroot" grep -q 'in_chroot' "$POSTINST"
t "postinst still skips UEFI" grep -q '/sys/firmware/efi' "$POSTINST"
t "preinst keeps refind preseed" grep -q 'refind/install_to_esp boolean false' "$PREINST"

echo
echo "$PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
