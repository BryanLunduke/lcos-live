#!/usr/bin/env python3
"""LCOS 1.1 Settings-menu removal: menu checks on a merged file tree.

Usage: test_menu.py ROOT
ROOT looks like / (ISO squashfs with the lcos-desktop-config overlay on
top). PATH should hold stubs for ROOT's programs so TryExec resolves as on
the ISO (run.sh makes them). Exit 0 when every check passes.

Checks (libgarcon, the panel's own menu library, via garcon_menu.py):
  1. no Settings, Screensavers or Other menu is shown on the stock tree
  2. LCOS Command Center is at the top level, right after Run Program and
     a separator, and appears exactly once in the whole menu
  3. Check for updates, Synaptic and Install LCOS are in System only
  4. About This Computer (xfce4-about) is at the top level only;
     org.lunduke.AboutThisComputer and calamares (Install System) are hidden
  5. the hidden settings programs are not shown anywhere
  6. a third-party settings-only entry appears in Other settings only
Static check (no libgarcon, independent of TryExec on this host):
  7. every displayable desktop entry is claimed by a shown category menu
     or kept out of Other by its settings categories
  8. the Advanced Network / Print Settings entries call cc-redirect --real
"""
import configparser
import os
import sys
import xml.etree.ElementTree as ET

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import garcon_menu  # noqa: E402

CC = "org.lunduke.LcosSettings.desktop"
ABOUT = "xfce4-about.desktop"
ABOUT_DUP = "org.lunduke.AboutThisComputer.desktop"
INSTALLER = "lcos-installer.desktop"
CALAMARES = "calamares.desktop"
SYSTEM_ONLY = ["org.lunduke.LcosUpdates.desktop", "synaptic.desktop", INSTALLER]
ADVANCED = {
    "lcos-advanced-network.desktop": "nm-connection-editor",
    "lcos-advanced-printers.desktop": "system-config-printer",
}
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
    ABOUT_DUP, CALAMARES,
]
SETTINGS_CATS = {"Settings", "X-XFCE-SettingsDialog", "DesktopSettings",
                 "HardwareSettings", "Screensaver"}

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


def read_desktop(path):
    cp = configparser.RawConfigParser(strict=False, interpolation=None)
    cp.optionxform = str
    cp.read(path, encoding="utf-8")
    return cp["Desktop Entry"]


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
            try:
                e = read_desktop(os.path.join(d, f))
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


def find_desktop(root, name):
    for d in (f"{root}/usr/local/share/applications", f"{root}/usr/share/applications"):
        path = os.path.join(d, name)
        if os.path.isfile(path):
            return path
    return None


def main(root):
    tree = garcon_menu.shown(garcon_menu.load(root))
    all_menus = list(menus(tree))
    names = {m[-1] for m in all_menus}
    check("Settings" not in names, "no Settings submenu")
    check("Screensavers" not in names, "no Screensavers submenu")
    check("Other" not in names, "no Other menu (nothing unallocated)")
    # Other settings is empty on the stock ISO (Advanced TryExec is the
    # diverted .lcos path, which is not on this host), so garcon hides it.

    top = [el for el in tree]
    first = [el.get("id") or el["type"] for el in top[:3]]
    check(first == ["xfce4-run.desktop", "separator", CC],
          f"top level starts Run Program, separator, Command Center (got {first})")
    cc_hits = [p for p, it in items(tree) if it["id"] == CC]
    check(cc_hits == [()], f"Command Center appears once, at the top level (found in {cc_hits})")

    about_hits = [p for p, it in items(tree) if it["id"] == ABOUT]
    check(about_hits == [()], f"About This Computer (xfce4-about) only at the top level (found in {about_hits})")
    about_names = [(p, it["name"]) for p, it in items(tree) if it["name"] == "About This Computer"]
    check(len(about_names) == 1 and about_names[0][0] == (),
          f"About This Computer appears once, at the top level (found {about_names})")

    for did in SYSTEM_ONLY:
        where = [p for p, it in items(tree) if it["id"] == did]
        if find_desktop(root, did):
            check(where == [("System",)], f"{did} only in System (found in {where})")

    install_hits = [(p, it["id"], it["name"]) for p, it in items(tree)
                    if it["id"] in (INSTALLER, CALAMARES)
                    or it["name"] in ("Install LCOS", "Install System")]
    check(install_hits == [(("System",), INSTALLER, "Install LCOS")],
          f"only Install LCOS under System (found {install_hits})")

    for did in HIDDEN:
        where = [p for p, it in items(tree) if it["id"] == did]
        check(not where, f"{did} not shown (found in {where})")

    leak = [(p, it["id"]) for p, it in items(tree)
            if it["id"] != CC and set(it["categories"]) & SETTINGS_CATS]
    check(not leak, f"stock tree: no other shown entry has a settings category (found {leak})")

    lost = static_unallocated(root)
    check(not lost, f"static: no displayable entry would fall into Other (found {lost})")

    for did, prog in ADVANCED.items():
        path = find_desktop(root, did)
        check(path is not None, f"{did} is shipped")
        if path is None:
            continue
        e = read_desktop(path)
        check(e.get("NoDisplay", "false").lower() != "true", f"{did} is not NoDisplay")
        exec_line = e.get("Exec", "")
        check(exec_line.startswith("/usr/libexec/lcos-desktop-config/cc-redirect --real ")
              and exec_line.endswith(prog),
              f"{did} Exec is cc-redirect --real {prog} (got {exec_line!r})")
        check(e.get("TryExec") == f"/usr/bin/{prog}.lcos",
              f"{did} TryExec is /usr/bin/{prog}.lcos")
        cats = {x for x in e.get("Categories", "").split(";") if x}
        check("Settings" in cats, f"{did} has a Settings category")

    # Third-party settings-only tool: must land in Other settings only.
    dummy_dir = f"{root}/usr/local/share/applications"
    os.makedirs(dummy_dir, exist_ok=True)
    dummy = os.path.join(dummy_dir, "_lcos_test_other_settings.desktop")
    with open(dummy, "w", encoding="utf-8") as fh:
        fh.write(
            "[Desktop Entry]\nType=Application\nName=Dummy Settings Tool\n"
            "Exec=/bin/true\nTryExec=/bin/true\n"
            "Categories=Settings;\n"
        )
    try:
        tree2 = garcon_menu.shown(garcon_menu.load(root))
        names2 = {m[-1] for m in menus(tree2)}
        check("Other settings" in names2,
              f"Other settings submenu appears when a settings-only tool is present (menus {sorted(names2)})")
        check("Settings" not in names2, "Settings submenu still absent with a third-party tool")
        check("Other" not in names2, "Other still empty with a third-party settings tool")
        where = [p for p, it in items(tree2) if it["id"] == "_lcos_test_other_settings.desktop"]
        check(where == [("Other settings",)],
              f"dummy settings-only tool only in Other settings (found in {where})")
        cc2 = [p for p, it in items(tree2) if it["id"] == CC]
        check(cc2 == [()], f"Command Center still top-level only with Other settings (found in {cc2})")
        sys_only = [p for p, it in items(tree2) if it["id"] == INSTALLER]
        if find_desktop(root, INSTALLER):
            check(sys_only == [("System",)],
                  f"Install LCOS still only in System with Other settings (found in {sys_only})")
    finally:
        try:
            os.unlink(dummy)
        except OSError:
            pass

    print(f"\n{len(failures)} failure(s)")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main(os.path.abspath(sys.argv[1])))
