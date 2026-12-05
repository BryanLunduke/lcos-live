#!/bin/sh
# LCOS 1.1 Settings-menu removal: lcos-desktop-config 1.1.0-5 maintainer
# script test. Runs AS ROOT INSIDE a throwaway copy of an installed LCOS 1.1
# beta tree (e.g. ISO 110-05's squashfs, which has lcos-desktop-config
# 1.1.0-4), never on a real system. run.sh does that with bwrap in a user
# namespace.
#
# Needs: /debs/lcos-desktop-config_1.1.0-5_all.deb, /debs/lcos-desktop_1.1.0-1_all.deb
#        /fetched/system-config-printer_<ver>_all.deb (same version as installed)
#        /fetched/lcos-settings_*.deb, version >= 1.1.0-4. Until the Command
#        Center 1.1.0-4 deb exists, run.sh's caller passes the published
#        1.1.0-3 deb relabelled 1.1.0-4+test1 (same files) so the
#        dependency is met for real; dpkg defers file triggers of a package
#        whose dependencies are not met.
# --force-depends is used only where the test removes something another
# package depends on (system-config-printer <- lcos-base,
# lcos-desktop-config <- lcos-desktop).
set -u
PKG=lcos-desktop-config
W=/usr/libexec/lcos-desktop-config/cc-redirect
PROGS="xfce4-settings-manager xfce4-appearance-settings xfce4-keyboard-settings xfce4-mouse-settings xfce4-accessibility-settings xfce4-mime-settings xfce4-session-settings xfwm4-settings xfwm4-tweaks-settings xfdesktop-settings xfce4-power-manager-settings xfce4-screensaver-preferences xfce4-notifyd-config thunar-volman-settings nm-connection-editor system-config-printer"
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
all_redirected() { for p in $PROGS; do redirected "$p" || { echo "  not redirected: $p"; return 1; }; done; }
all_restored() { for p in $PROGS; do restored "$p" || { echo "  not restored: $p"; return 1; }; done; }
display_ok() {
	[ "$(dpkg-divert --listpackage /usr/bin/xfce4-display-settings)" = "$PKG" ] &&
	[ "$(readlink /usr/bin/xfce4-display-settings)" = /usr/libexec/lcos-xfce4-display-settings ]
}

echo "== start: $(dpkg-query -W -f='${Package} ${Version}' $PKG)"
t "start state: 1.1.0-4 installed" [ "$(dpkg-query -W -f='${Version}' $PKG)" = 1.1.0-4 ]
for p in $PROGS; do restored "$p" || bad "start: $p already diverted"; done

echo "== Command Center >= 1.1.0-4 (dependency)"
t "dpkg -i lcos-settings $(ls /fetched/lcos-settings_*.deb | sed 's|.*/||')" dpkg -i /fetched/lcos-settings_*.deb
echo "== upgrade 1.1.0-4 -> 1.1.0-5"
t "dpkg -i 1.1.0-5 succeeds" dpkg -i /debs/${PKG}_1.1.0-5_all.deb
t "status ii 1.1.0-5" [ "$(dpkg-query -W -f='${db:Status-Abbrev}${Version}' $PKG)" = "ii 1.1.0-5" ]
t "all 16 programs redirected" all_redirected
t "display divert unchanged" display_ok
t "menu file is the new one (no Settings submenu include)" sh -c '! grep -q "<Menuname>Settings</Menuname>" /etc/xdg/menus/xfce-applications.menu'
t "blueman autostart hidden copy installed" grep -qx 'Hidden=true' /etc/xdg/lcos/autostart/blueman.desktop
t "mixer-command in /etc/xdg panel xfconf" grep -q 'mixer-command" type="string" value="lcos-settings --page=sound"' /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml

echo "== wrapper pages"
cat > /tmp/fake-cc <<'F'
#!/bin/sh
echo "$*"
F
chmod 755 /tmp/fake-cc
page() { LCOS_SETTINGS=/tmp/fake-cc "$@" 2>&1; }
check_page() { want=$1; shift; got=$(page "$@"); [ "$got" = "--page=$want" ] && ok "$* -> $want" || bad "$* -> got '$got', want --page=$want"; }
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
check_page network nm-connection-editor --edit=1234-uuid
check_page network nm-connection-editor --create --type=wifi
check_page printers system-config-printer
t "real program still runs from .lcos (system-config-printer.lcos is the python launcher)" head -c 2 /usr/bin/system-config-printer.lcos

echo "== configure again is idempotent"
before=$(dpkg-divert --list | sort | md5sum)
t "postinst configure re-run" env DPKG_MAINTSCRIPT_NAME=postinst DPKG_MAINTSCRIPT_PACKAGE=$PKG /var/lib/dpkg/info/$PKG.postinst configure 1.1.0-5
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
t "all 16 programs restored" all_restored
t "display divert removed (1.1.0-2 behaviour)" sh -c '[ -z "$(dpkg-divert --listpackage /usr/bin/xfce4-display-settings)" ]'
t "dpkg -P $PKG" dpkg -P --force-depends $PKG
t "no $PKG diversions left" sh -c '! dpkg-divert --list | grep -q "by lcos-desktop-config"'

echo "== fresh install 1.1.0-5"
t "dpkg -i 1.1.0-5 (fresh)" dpkg -i /debs/${PKG}_1.1.0-5_all.deb
t "all 16 programs redirected (fresh)" all_redirected
t "display divert back (fresh)" display_ok

echo "== lcos-desktop 0.9.4-1 -> 1.1.0-1"
t "dpkg -i lcos-desktop 1.1.0-1" dpkg -i /debs/lcos-desktop_1.1.0-1_all.deb
t "lcos-desktop ii 1.1.0-1" [ "$(dpkg-query -W -f='${db:Status-Abbrev}${Version}' lcos-desktop)" = "ii 1.1.0-1" ]
t "pavucontrol is still installed after the upgrade" [ "$(dpkg-query -W -f='${db:Status-Abbrev}' pavucontrol)" = "ii " ]

echo
echo "$fails failure(s)"
[ "$fails" = 0 ]
