#!/bin/sh
# LCOS 1.1 Settings-menu removal: lcos-desktop-config 1.1.0-6 maintainer
# script test. Runs AS ROOT INSIDE a throwaway copy of an installed LCOS 1.1
# beta tree (e.g. ISO 110-05's squashfs, which has lcos-desktop-config
# 1.1.0-4), never on a real system. run.sh does that with bwrap in a user
# namespace.
#
# Needs: /debs/lcos-desktop-config_1.1.0-6_all.deb
#        /debs/lcos-desktop-config_1.1.0-5_all.deb (upgrade-from-current)
#        /debs/lcos-desktop_1.1.0-1_all.deb
#        /fetched/system-config-printer_<ver>_all.deb (same version as installed)
#        /fetched/lcos-settings_*.deb, version >= 1.1.0-4.
# --force-depends is used only where the test removes something another
# package depends on (system-config-printer <- lcos-base,
# lcos-desktop-config <- lcos-desktop).
set -u
PKG=lcos-desktop-config
W=/usr/libexec/lcos-desktop-config/cc-redirect
# 1.1.0-5 list (no pavucontrol / blueman-*).
PROGS16="xfce4-settings-manager xfce4-appearance-settings xfce4-keyboard-settings xfce4-mouse-settings xfce4-accessibility-settings xfce4-mime-settings xfce4-session-settings xfwm4-settings xfwm4-tweaks-settings xfdesktop-settings xfce4-power-manager-settings xfce4-screensaver-preferences xfce4-notifyd-config thunar-volman-settings nm-connection-editor system-config-printer"
# 1.1.0-6 adds pavucontrol, blueman-manager, blueman-adapters.
PROGS="xfce4-settings-manager xfce4-appearance-settings xfce4-keyboard-settings xfce4-mouse-settings xfce4-accessibility-settings xfce4-mime-settings xfce4-session-settings xfwm4-settings xfwm4-tweaks-settings xfdesktop-settings xfce4-power-manager-settings xfce4-screensaver-preferences xfce4-notifyd-config thunar-volman-settings nm-connection-editor system-config-printer pavucontrol blueman-manager blueman-adapters"
fails=0
ok() { echo "ok   $*"; }
bad() { echo "FAIL $*"; fails=$((fails + 1)); }
t() { msg=$1; shift; if "$@"; then ok "$msg"; else bad "$msg"; fi; }

redirected() { # prog
	[ "$(dpkg-divert --listpackage "/usr/bin/$1")" = "$PKG" ] &&
	[ "$(dpkg-divert --truename "/usr/bin/$1")" = "/usr/bin/$1.lcos" ] &&
	[ -L "/usr/bin/$1" ] && [ "$(readlink "/usr/bin/$1")" = "$W" ] &&
	[ -f "/usr/bin/$1.lcos" ] && [ ! -L "/usr/bin/$1.lcos" ]
}
restored() { # prog
	[ -z "$(dpkg-divert --listpackage "/usr/bin/$1")" ] &&
	[ -f "/usr/bin/$1" ] && [ ! -L "/usr/bin/$1" ] && [ ! -e "/usr/bin/$1.lcos" ]
}
all_redirected() { list=${1:-$PROGS}; for p in $list; do redirected "$p" || { echo "  not redirected: $p"; return 1; }; done; }
all_restored() { list=${1:-$PROGS}; for p in $list; do restored "$p" || { echo "  not restored: $p"; return 1; }; done; }
display_ok() {
	[ "$(dpkg-divert --listpackage /usr/bin/xfce4-display-settings)" = "$PKG" ] &&
	[ "$(readlink /usr/bin/xfce4-display-settings)" = /usr/libexec/lcos-xfce4-display-settings ]
}

# Drop our diversion, leaving the real program at /usr/bin/<prog>.
undivert() { # prog
	if [ -L "/usr/bin/$1" ]; then
		rm -f "/usr/bin/$1"
	fi
	if [ -n "$(dpkg-divert --listpackage "/usr/bin/$1")" ]; then
		dpkg-divert --package lcos-desktop-config --rename \
			--divert "/usr/bin/$1.lcos" --remove "/usr/bin/$1" >/dev/null
	fi
}

echo "== start: $(dpkg-query -W -f='${Package} ${Version}' $PKG)"
t "start state: 1.1.0-4 installed" [ "$(dpkg-query -W -f='${Version}' $PKG)" = 1.1.0-4 ]
for p in $PROGS; do restored "$p" || bad "start: $p already diverted"; done

echo "== Command Center >= 1.1.0-4 (dependency)"
t "dpkg -i lcos-settings $(ls /fetched/lcos-settings_*.deb | sed 's|.*/||')" dpkg -i /fetched/lcos-settings_*.deb

echo "== upgrade 1.1.0-4 -> 1.1.0-5 (current seed)"
t "dpkg -i 1.1.0-5 succeeds" dpkg -i /debs/${PKG}_1.1.0-5_all.deb
t "status ii 1.1.0-5" [ "$(dpkg-query -W -f='${db:Status-Abbrev}${Version}' $PKG)" = "ii 1.1.0-5" ]
t "1.1.0-5: 16 programs redirected" all_redirected "$PROGS16"
t "1.1.0-5: pavucontrol not yet diverted" restored pavucontrol
t "1.1.0-5 still ships the hidden blueman autostart" grep -qx 'Hidden=true' /etc/xdg/lcos/autostart/blueman.desktop

echo "== apt-get -s upgrade 1.1.0-5 -> 1.1.0-6"
mkdir -p /tmp/aptrepo /tmp/aptstate/lists/partial /tmp/aptcache/archives/partial /tmp/aptsourceparts
cp /debs/${PKG}_1.1.0-6_all.deb /tmp/aptrepo/
{
	dpkg-deb -f /tmp/aptrepo/${PKG}_1.1.0-6_all.deb
	echo "Filename: ./${PKG}_1.1.0-6_all.deb"
	echo "Size: $(stat -c%s /tmp/aptrepo/${PKG}_1.1.0-6_all.deb)"
	echo "SHA256: $(sha256sum /tmp/aptrepo/${PKG}_1.1.0-6_all.deb | awk '{print $1}')"
	echo "MD5sum: $(md5sum /tmp/aptrepo/${PKG}_1.1.0-6_all.deb | awk '{print $1}')"
	echo
} > /tmp/aptrepo/Packages
echo 'deb [trusted=yes] file:/tmp/aptrepo ./' > /tmp/aptsources.list
APT_OPTS="-o Debug::NoLocking=1
	-o Dir::Etc::sourcelist=/tmp/aptsources.list
	-o Dir::Etc::sourceparts=/tmp/aptsourceparts
	-o Dir::Etc::preferences=/dev/null
	-o Dir::Etc::preferencesparts=/nonexistent
	-o Dir::State=/tmp/aptstate
	-o Dir::State::status=/var/lib/dpkg/status
	-o Dir::Cache=/tmp/aptcache
	-o APT::Get::AutomaticRemove=0
	-o APT::Architecture=amd64
	-o APT::Sandbox::User=root"
t "apt-get update (file repo with 1.1.0-6)" apt-get $APT_OPTS update
apt-get $APT_OPTS -s upgrade > /tmp/apt-upgrade-s.txt 2>&1 || true
cat /tmp/apt-upgrade-s.txt
t "apt -s upgrade installs lcos-desktop-config 1.1.0-6" grep -qE 'Inst lcos-desktop-config \[1\.1\.0-5\] \(1\.1\.0-6' /tmp/apt-upgrade-s.txt
t "apt -s upgrade removes nothing" sh -c '! grep -qE "^Remv " /tmp/apt-upgrade-s.txt'

echo "== #28: leftover .lcos with no diversion, 1.1.0-5 postinst fails"
# Identical leftover of thunar-volman-settings.
undivert thunar-volman-settings
cp -a /usr/bin/thunar-volman-settings /usr/bin/thunar-volman-settings.lcos
t "leftover identical .lcos present, no diversion" sh -c '[ -f /usr/bin/thunar-volman-settings ] && [ -f /usr/bin/thunar-volman-settings.lcos ] && cmp -s /usr/bin/thunar-volman-settings /usr/bin/thunar-volman-settings.lcos && [ -z "$(dpkg-divert --listpackage /usr/bin/thunar-volman-settings)" ]'
if env DPKG_MAINTSCRIPT_NAME=postinst DPKG_MAINTSCRIPT_PACKAGE=$PKG \
	/var/lib/dpkg/info/$PKG.postinst configure 1.1.0-4 >/tmp/postinst-115.err 2>&1; then
	bad "1.1.0-5 postinst should fail on leftover .lcos"
	echo "  unexpected success; output:" >&2
	cat /tmp/postinst-115.err >&2
else
	ok "1.1.0-5 postinst fails on leftover .lcos (the #28 bug)"
fi

echo "== upgrade 1.1.0-5 -> 1.1.0-6 with leftover still in place"
t "dpkg -i 1.1.0-6 succeeds with leftover .lcos" dpkg -i /debs/${PKG}_1.1.0-6_all.deb
t "status ii 1.1.0-6" [ "$(dpkg-query -W -f='${db:Status-Abbrev}${Version}' $PKG)" = "ii 1.1.0-6" ]
t "all 19 programs redirected (incl. leftover and pavucontrol/blueman)" all_redirected
t "display divert unchanged" display_ok
t "menu file is the new one (no Settings submenu include)" sh -c '! grep -q "<Menuname>Settings</Menuname>" /etc/xdg/menus/xfce-applications.menu'
t "1.1.0-6 removes the hidden blueman autostart (rm_conffile)" sh -c '[ ! -e /etc/xdg/lcos/autostart/blueman.desktop ]'
t "mixer-command in /etc/xdg panel xfconf" grep -q 'mixer-command" type="string" value="lcos-settings --page=sound"' /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml

echo "== wrapper pages"
cat > /tmp/fake-cc <<'F'
#!/bin/sh
echo "$*"
F
chmod 755 /tmp/fake-cc
page() { LCOS_SETTINGS=/tmp/fake-cc "$@" 2>&1; }
check_page() { want=$1; shift; got=$(page "$@"); [ "$got" = "--page=$want" ] && ok "$* -> $want" || bad "$* -> got '$got', want --page=$want"; }
check_args() { want=$1; shift; got=$(page "$@"); [ "$got" = "$want" ] && ok "$* -> $want" || bad "$* -> got '$got', want $want"; }
check_page overview xfce4-settings-manager
check_page overview xfce4-settings-manager --socket-id=1234
check_page display xfce4-settings-manager -d xfce-display-settings
check_page power xfce4-settings-manager --dialog=xfce4-power-manager-settings
check_page appearance xfce4-appearance-settings --socket-id 42
check_page keyboard xfce4-keyboard-settings
check_page mouse xfce4-mouse-settings
check_page accessibility xfce4-accessibility-settings
check_page default-software xfce4-mime-settings
check_page startup xfce4-session-settings
check_page window-manager xfwm4-settings
check_page window-tweaks xfwm4-tweaks-settings
check_page desktop xfdesktop-settings
check_page power xfce4-power-manager-settings
check_page power/system xfce4-screensaver-preferences
check_page notifications xfce4-notifyd-config
check_page removable-media thunar-volman-settings
check_args "--page=network --connection=1234-uuid" nm-connection-editor --edit=1234-uuid
check_args "--page=network --connection=1234-uuid" nm-connection-editor --edit 1234-uuid
check_args "--page=network --connection=1234-uuid" nm-connection-editor -e 1234-uuid
check_page network nm-connection-editor --show
check_page network nm-connection-editor --create --type=wifi
check_page printers system-config-printer
check_page sound pavucontrol
check_page bluetooth blueman-manager
check_page bluetooth blueman-adapters
t "real program still runs from .lcos (system-config-printer.lcos is the python launcher)" head -c 2 /usr/bin/system-config-printer.lcos

echo "== #14: cc-redirect --real runs the diverted program"
save=$(mktemp)
cp -a /usr/bin/nm-connection-editor.lcos "$save"
printf '#!/bin/sh\necho "real $*"\n' > /usr/bin/nm-connection-editor.lcos
chmod 755 /usr/bin/nm-connection-editor.lcos
got=$(/usr/libexec/lcos-desktop-config/cc-redirect --real nm-connection-editor --edit=abc-uuid 2>&1)
if [ "$got" = "real --edit=abc-uuid" ]; then
	ok "cc-redirect --real nm-connection-editor --edit=abc-uuid -> real program"
else
	bad "cc-redirect --real -> got '$got', want 'real --edit=abc-uuid'"
fi
# Must not go through LCOS_SETTINGS (would loop into Command Center).
got2=$(LCOS_SETTINGS=/tmp/fake-cc /usr/libexec/lcos-desktop-config/cc-redirect --real nm-connection-editor --create 2>&1)
if [ "$got2" = "real --create" ]; then
	ok "cc-redirect --real ignores LCOS_SETTINGS (no loop)"
else
	bad "cc-redirect --real with LCOS_SETTINGS -> got '$got2'"
fi
cp -a "$save" /usr/bin/nm-connection-editor.lcos
rm -f "$save"
if /usr/libexec/lcos-desktop-config/cc-redirect --real 2>/tmp/cc-real-err; then
	bad "cc-redirect --real without a program should fail"
else
	ok "cc-redirect --real without a program fails"
fi

echo "== #28 further leftover cases on 1.1.0-6 postinst"
# Different content, not owned by a package.
undivert xfce4-notifyd-config
printf 'leftover-junk\n' > /usr/bin/xfce4-notifyd-config.lcos
t "unowned different leftover present" sh -c '[ -f /usr/bin/xfce4-notifyd-config ] && [ -f /usr/bin/xfce4-notifyd-config.lcos ] && ! cmp -s /usr/bin/xfce4-notifyd-config /usr/bin/xfce4-notifyd-config.lcos && ! dpkg-query -S /usr/bin/xfce4-notifyd-config.lcos >/dev/null 2>&1'
t "postinst configure with unowned different leftover" env DPKG_MAINTSCRIPT_NAME=postinst DPKG_MAINTSCRIPT_PACKAGE=$PKG /var/lib/dpkg/info/$PKG.postinst configure 1.1.0-5
t "unowned leftover was replaced; program redirected" redirected xfce4-notifyd-config
t "package still ii after unowned leftover" [ "$(dpkg-query -W -f='${db:Status-Abbrev}${Version}' $PKG)" = "ii 1.1.0-6" ]

# Different content, owned by another package: warn and skip, do not abort.
undivert xfce4-mime-settings
mkdir -p /tmp/leftover-owner/DEBIAN /tmp/leftover-owner/usr/bin
printf 'Package: leftover-owner\nVersion: 1\nArchitecture: all\nMaintainer: Test <test@test>\nDescription: owns a leftover .lcos for the #28 test\n' > /tmp/leftover-owner/DEBIAN/control
printf 'owned-by-other-package\n' > /tmp/leftover-owner/usr/bin/xfce4-mime-settings.lcos
(cd /tmp && dpkg-deb -b leftover-owner /tmp/leftover-owner.deb >/dev/null)
t "dpkg -i leftover-owner (owns .lcos)" dpkg -i /tmp/leftover-owner.deb
t "owned different leftover present" sh -c '[ -f /usr/bin/xfce4-mime-settings ] && [ -f /usr/bin/xfce4-mime-settings.lcos ] && dpkg-query -S /usr/bin/xfce4-mime-settings.lcos >/dev/null'
if env DPKG_MAINTSCRIPT_NAME=postinst DPKG_MAINTSCRIPT_PACKAGE=$PKG \
	/var/lib/dpkg/info/$PKG.postinst configure 1.1.0-5 >/tmp/postinst-owned.err 2>&1; then
	ok "postinst configure with owned leftover does not abort"
else
	bad "postinst configure with owned leftover aborted"
	cat /tmp/postinst-owned.err >&2
fi
t "owned leftover left in place; program not diverted" sh -c '[ -z "$(dpkg-divert --listpackage /usr/bin/xfce4-mime-settings)" ] && [ -f /usr/bin/xfce4-mime-settings ] && [ ! -L /usr/bin/xfce4-mime-settings ] && grep -qx owned-by-other-package /usr/bin/xfce4-mime-settings.lcos'
t "package still ii after owned leftover" [ "$(dpkg-query -W -f='${db:Status-Abbrev}${Version}' $PKG)" = "ii 1.1.0-6" ]
t "warning mentions the owned leftover" grep -q 'xfce4-mime-settings.lcos already exists and is owned by another package' /tmp/postinst-owned.err
t "dpkg -r leftover-owner" dpkg -r leftover-owner
t "postinst configure after owner removed" env DPKG_MAINTSCRIPT_NAME=postinst DPKG_MAINTSCRIPT_PACKAGE=$PKG /var/lib/dpkg/info/$PKG.postinst configure 1.1.0-5
t "xfce4-mime-settings redirected after owner removed" redirected xfce4-mime-settings

echo "== configure again is idempotent"
before=$(dpkg-divert --list | sort | md5sum)
t "postinst configure re-run" env DPKG_MAINTSCRIPT_NAME=postinst DPKG_MAINTSCRIPT_PACKAGE=$PKG /var/lib/dpkg/info/$PKG.postinst configure 1.1.0-6
t "same diversions after re-run" [ "$(dpkg-divert --list | sort | md5sum)" = "$before" ]
t "still redirected" all_redirected

echo "== triggers: owning package removed, reinstalled, upgraded"
SCP=$(ls /fetched/system-config-printer_*_all.deb | head -1)
t "dpkg -r system-config-printer" dpkg -r --force-depends system-config-printer
t "after removal: no diversion, no link" sh -c '[ -z "$(dpkg-divert --listpackage /usr/bin/system-config-printer)" ] && [ ! -e /usr/bin/system-config-printer ] && [ ! -L /usr/bin/system-config-printer ]'
t "dpkg -i system-config-printer again" dpkg -i --force-depends "$SCP"
t "after reinstall: redirected again (trigger)" redirected system-config-printer
t "dpkg -i system-config-printer over itself (upgrade path)" dpkg -i --force-depends "$SCP"
t "after reinstall over itself: still redirected" redirected system-config-printer
echo "== triggers: a program that is not diverted yet gets diverted when its package is installed"
rm -f /usr/bin/system-config-printer
dpkg-divert --package lcos-desktop-config --rename --divert /usr/bin/system-config-printer.lcos --remove /usr/bin/system-config-printer >/dev/null
t "s-c-p redirect dropped by hand (simulates a package that is not diverted yet)" restored system-config-printer
t "dpkg -i system-config-printer (fires the trigger)" dpkg -i --force-depends "$SCP"
t "after install: redirected by the trigger" redirected system-config-printer
t "lcos-desktop-config not left triggers-pending" [ "$(dpkg-query -W -f='${db:Status-Abbrev}' $PKG)" = "ii " ]

echo "== remove and purge"
t "dpkg -r $PKG" dpkg -r --force-depends $PKG
t "all 19 programs restored" all_restored
t "display divert removed (1.1.0-2 behaviour)" sh -c '[ -z "$(dpkg-divert --listpackage /usr/bin/xfce4-display-settings)" ]'
t "dpkg -P $PKG" dpkg -P --force-depends $PKG
t "no $PKG diversions left" sh -c '! dpkg-divert --list | grep -q "by lcos-desktop-config"'

echo "== fresh install 1.1.0-6"
t "dpkg -i 1.1.0-6 (fresh)" dpkg -i /debs/${PKG}_1.1.0-6_all.deb
t "all 19 programs redirected (fresh)" all_redirected
t "display divert back (fresh)" display_ok

echo "== lcos-desktop 0.9.4-1 -> 1.1.0-1"
t "dpkg -i lcos-desktop 1.1.0-1" dpkg -i /debs/lcos-desktop_1.1.0-1_all.deb
t "lcos-desktop ii 1.1.0-1" [ "$(dpkg-query -W -f='${db:Status-Abbrev}${Version}' lcos-desktop)" = "ii 1.1.0-1" ]
t "pavucontrol is still installed after the upgrade" [ "$(dpkg-query -W -f='${db:Status-Abbrev}' pavucontrol)" = "ii " ]
t "pavucontrol is still diverted after the lcos-desktop upgrade" redirected pavucontrol

echo
echo "$fails failure(s)"
[ "$fails" = 0 ]
