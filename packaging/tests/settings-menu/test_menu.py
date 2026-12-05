#!/usr/bin/env python3
"""LCOS 1.1 Settings-menu removal: menu checks on a merged file tree.

Usage: test_menu.py ROOT
ROOT looks like / (ISO squashfs with the lcos-desktop-config overlay on
top). PATH should hold stubs for ROOT's programs so TryExec resolves as on
the ISO (run.sh makes them). Exit 0 when every check passes.

Checks (libgarcon, the panel's own menu library, via garcon_menu.py):
  1. no Settings, Screensavers or Other menu is shown anywhere
  2. LCOS Command Center is at the top level, right after Run Program and
     a separator, and appears exactly once in the whole menu
  3. Check for updates, Synaptic and Install LCOS are in System only
  4. the hidden settings programs are not shown anywhere
  5. no shown entry except Command Center carries a settings category
Static check (no libgarcon, independent of TryExec on this host):
  6. every displayable desktop entry is claimed by a shown category menu
     or kept out of Other by its settings categories, so Other stays empty
"""
import configparser
import os
import sys
import xml.etree.ElementTree as ET

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import garcon_menu  # noqa: E402

CC = "org.lunduke.LcosSettings.desktop"
SYSTEM_ONLY = ["org.lunduke.LcosUpdates.desktop", "synaptic.desktop", "lcos-installer.desktop"]
HIDDEN = [
    "thunar-settings.desktop", "xfce4-clipman-settings.desktop",
    "xfce4-screensaver-preferences.desktop", "xfce4-settings-editor.desktop",
    "xfce4-terminal-settings.desktop", "xfce4-terminal.desktop",
    "xfce4-clipman.desktop", "xfce4-sensors.desktop",
    "panel-preferences.desktop", "nm-connection-editor.desktop",
    "system-config-printer.desktop", "blueman-manager.desktop",
    "blueman-adapters.desktop", "org.pulseaudio.pavucontrol.desktop",
    "xfce-settings-manager.desktop", "xfce4-notifyd-config.desktop",
    "xfce4-power-manager-settings.desktop",
]
SETTINGS_CATS = {"Settings", "X-XFCE-SettingsDialog"}

failures = []


def check(cond, msg):
    print(("ok   " if cond else "FAIL ") + msg)
    if not cond:
        failures.append(msg)


def items(tree, path=()):
    for el in tree:
        if el["type"] == "item":
            yield path, el
        elif el["type"] == "menu":
            yield from items(el["children"], path + (el["name"],))


def menus(tree, path=()):
    for el in tree:
        if el["type"] == "menu":
            yield path + (el["name"],)
            yield from menus(el["children"], path + (el["name"],))


def static_unallocated(root):
    """Entries that would fall into Other: displayable, no category any
    shown menu includes, and not excluded from Other."""
    menu = ET.parse(f"{root}/etc/xdg/menus/xfce-applications.menu").getroot()
    claimed, other_excl, top_files = set(), set(), set()
    for inc in menu.findall("Include"):
        claimed.update(c.text for c in inc.iter("Category"))
        top_files.update(f.text for f in inc.iter("Filename"))
    for sub in menu.findall("Menu"):
        name = sub.findtext("Name")
        if sub.find("Deleted") is not None:
            continue
        if name == "Other":
            for ex in sub.findall("Exclude"):
                other_excl.update(c.text for c in ex.iter("Category"))
            continue
        for inc in sub.findall("Include"):
            claimed.update(c.text for c in inc.iter("Category"))
    seen, lost = set(), []
    for d in (f"{root}/usr/local/share/applications", f"{root}/usr/share/applications"):
        if not os.path.isdir(d):
            continue
        for f in sorted(os.listdir(d)):
            if not f.endswith(".desktop") or f in seen:
                continue
            seen.add(f)
            cp = configparser.RawConfigParser(strict=False, interpolation=None)
            cp.optionxform = str
            try:
                cp.read(os.path.join(d, f), encoding="utf-8")
                e = cp["Desktop Entry"]
            except Exception:
                continue
            if e.get("Type", "Application") != "Application":
                continue
            if e.get("NoDisplay", "false").lower() == "true" or e.get("Hidden", "false").lower() == "true":
                continue
            osi = [x for x in e.get("OnlyShowIn", "").split(";") if x]
            nsi = [x for x in e.get("NotShowIn", "").split(";") if x]
            if (osi and "XFCE" not in osi) or "XFCE" in nsi:
                continue
            cats = {x for x in e.get("Categories", "").split(";") if x}
            if f in top_files or cats & claimed or cats & other_excl:
                continue
            lost.append(f"{f} ({';'.join(sorted(cats)) or 'no categories'})")
    return lost


def main(root):
    tree = garcon_menu.shown(garcon_menu.load(root))
    all_menus = list(menus(tree))
    names = {m[-1] for m in all_menus}
    check("Settings" not in names, "no Settings submenu")
    check("Screensavers" not in names, "no Screensavers submenu")
    check("Other" not in names, "no Other menu (nothing unallocated)")

    top = [el for el in tree]
    first = [el.get("id") or el["type"] for el in top[:3]]
    check(first == ["xfce4-run.desktop", "separator", CC],
          f"top level starts Run Program, separator, Command Center (got {first})")
    cc_hits = [p for p, it in items(tree) if it["id"] == CC]
    check(cc_hits == [()], f"Command Center appears once, at the top level (found in {cc_hits})")

    for did in SYSTEM_ONLY:
        where = [p for p, it in items(tree) if it["id"] == did]
        if os.path.exists(f"{root}/usr/share/applications/{did}") or \
           os.path.exists(f"{root}/usr/local/share/applications/{did}"):
            check(where == [("System",)], f"{did} only in System (found in {where})")

    for did in HIDDEN:
        where = [p for p, it in items(tree) if it["id"] == did]
        check(not where, f"{did} not shown (found in {where})")

    leak = [(p, it["id"]) for p, it in items(tree)
            if it["id"] != CC and set(it["categories"]) & SETTINGS_CATS]
    check(not leak, f"no other shown entry has a Settings category (found {leak})")

    lost = static_unallocated(root)
    check(not lost, f"static: no displayable entry would fall into Other (found {lost})")

    print(f"\n{len(failures)} failure(s)")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main(os.path.abspath(sys.argv[1])))
