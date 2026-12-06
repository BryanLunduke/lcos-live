#!/bin/sh
# Identity and ISO .disk/info tests for the 1.1 "no user-facing Excalibur" rule.
set -eu
ROOT="$(CDPATH= cd -- "$(dirname "$0")/../../.." && pwd)"
FAIL=0
pass() { echo "ok - $1"; }
fail() { echo "not ok - $1" >&2; FAIL=1; }

# 1) Generated files match the conf, and VERSION has no suite name.
if "$ROOT/packaging/lcos-identity.sh" check >/tmp/lcos-identity-check.out 2>&1; then
	pass "lcos-identity.sh check"
else
	fail "lcos-identity.sh check"
	cat /tmp/lcos-identity-check.out >&2
fi

. "$ROOT/packaging/lcos-release.conf"
for f in \
	"$ROOT/packaging/src/lcos-base/etc/os-release" \
	"$ROOT/packaging/src/lcos-base/usr/lib/os-release" \
	"$ROOT/config/includes.chroot/etc/os-release" \
	"$ROOT/config/includes.chroot/usr/lib/os-release"
do
	ver=$(sed -n 's/^VERSION=//p' "$f" | tr -d '"')
	cn=$(sed -n 's/^VERSION_CODENAME=//p' "$f")
	pretty=$(sed -n 's/^PRETTY_NAME=//p' "$f" | tr -d '"')
	if [ "$ver" = "$LCOS_LABEL" ]; then
		pass "${f#$ROOT/}: VERSION=$ver"
	else
		fail "${f#$ROOT/}: VERSION='$ver' (want '$LCOS_LABEL')"
	fi
	if [ "$cn" = "$LCOS_CODENAME" ]; then
		pass "${f#$ROOT/}: VERSION_CODENAME left as internal identifier"
	else
		fail "${f#$ROOT/}: VERSION_CODENAME='$cn' (want '$LCOS_CODENAME')"
	fi
	if [ "$pretty" = "LCOS $LCOS_LABEL" ]; then
		pass "${f#$ROOT/}: PRETTY_NAME=$pretty"
	else
		fail "${f#$ROOT/}: PRETTY_NAME='$pretty'"
	fi
	if grep -E '^VERSION=' "$f" | grep -qi excalibur; then
		fail "${f#$ROOT/}: VERSION contains the base-distro codename"
	else
		pass "${f#$ROOT/}: VERSION has no base-distro codename"
	fi
done

# 2) lcos-write-os-release and the late chroot hook write the same VERSION.
for f in \
	"$ROOT/packaging/src/lcos-base/usr/local/sbin/lcos-write-os-release" \
	"$ROOT/config/includes.chroot/usr/local/sbin/lcos-write-os-release" \
	"$ROOT/config/hooks/normal/8900-lcos-identity.hook.chroot"
do
	if grep -E '^VERSION=' "$f" | grep -qi excalibur; then
		fail "${f#$ROOT/}: VERSION assignment contains the base-distro codename"
	else
		pass "${f#$ROOT/}: VERSION assignment has no base-distro codename"
	fi
	if grep -q "^VERSION_CODENAME=${LCOS_CODENAME}$" "$f"; then
		pass "${f#$ROOT/}: VERSION_CODENAME left as internal identifier"
	else
		fail "${f#$ROOT/}: missing VERSION_CODENAME=${LCOS_CODENAME}"
	fi
done

# 3) .disk/info hook: rewrite live-build's Debian/"Excalibur" line.
HOOK="$ROOT/config/hooks/normal/0110-lcos-disk-info.hook.binary"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/binary/.disk" "$WORK/chroot/etc"
printf '%s\n' 'Debian GNU/Linux 1.1.0-beta1 "Excalibur" - Snapshot amd64 LIVE Binary 20261204-08:25' \
	> "$WORK/binary/.disk/info"
cat > "$WORK/chroot/etc/os-release" <<OS
PRETTY_NAME="LCOS 1.1 Beta 1"
NAME="LCOS"
VERSION_ID="1.1.0-beta1"
VERSION="1.1 Beta 1"
VERSION_CODENAME=excalibur
ID=lcos
OS
( cd "$WORK/binary" && "$HOOK" )
got=$(cat "$WORK/binary/.disk/info")
want='LCOS 1.1 Beta 1 - Snapshot amd64 LIVE Binary 20261204-08:25'
if [ "$got" = "$want" ]; then
	pass "0110 hook rewrites .disk/info (got: $got)"
else
	fail "0110 hook: got '$got' want '$want'"
fi
if grep -qiE 'excalibur|debian|devuan' "$WORK/binary/.disk/info"; then
	fail "0110 hook left a banned name in .disk/info"
else
	pass "0110 hook .disk/info has no Debian/Devuan/Excalibur"
fi

# 4) Hook refuses a pretty name that still contains the suite.
printf '%s\n' 'Debian GNU/Linux 1.1.0-beta1 "Excalibur" - Snapshot amd64 LIVE Binary 20261204-08:25' \
	> "$WORK/binary/.disk/info"
cat > "$WORK/chroot/etc/os-release" <<OS
PRETTY_NAME="LCOS 1.1 Beta 1 (excalibur)"
OS
if ( cd "$WORK/binary" && "$HOOK" ) >/tmp/lcos-disk-info-refuse.out 2>&1; then
	fail "0110 hook should refuse a PRETTY_NAME that contains excalibur"
else
	pass "0110 hook refuses a PRETTY_NAME that contains excalibur"
fi

if [ "$FAIL" -ne 0 ]; then
	echo "FAILED" >&2
	exit 1
fi
echo "ALL OK"
