#!/usr/bin/env python3
"""Load an XFCE applications menu with libgarcon (the library the panel's
applicationsmenu plugin and xfdesktop use) through ctypes, and return or
print the visible tree.

Usage: garcon_menu.py ROOT [MENUFILE]
ROOT is a file tree laid out like /, e.g. an unpacked ISO squashfs with
the package overlay copied on top. XDG_DATA_DIRS and XDG_CONFIG_DIRS are
pointed into ROOT before libgarcon is loaded. TryExec is checked against
PATH, so callers set PATH to a directory of stubs for ROOT's /usr/bin.
"""
import ctypes
import json
import os
import sys


def load(root, menu_file=None):
    root = os.path.abspath(root)
    os.environ["XDG_DATA_DIRS"] = f"{root}/usr/local/share:{root}/usr/share"
    os.environ["XDG_CONFIG_DIRS"] = f"{root}/etc/xdg/lcos:{root}/etc/xdg"
    os.environ.setdefault("XDG_DATA_HOME", "/nonexistent-lcos-test")
    os.environ.setdefault("XDG_CONFIG_HOME", "/nonexistent-lcos-test")
    menu_file = menu_file or f"{root}/etc/xdg/menus/xfce-applications.menu"

    gobject = ctypes.CDLL("libgobject-2.0.so.0")
    glib = ctypes.CDLL("libglib-2.0.so.0")
    garcon = ctypes.CDLL("libgarcon-1.so.0")

    class GList(ctypes.Structure):
        pass
    GList._fields_ = [("data", ctypes.c_void_p),
                      ("next", ctypes.POINTER(GList)),
                      ("prev", ctypes.POINTER(GList))]

    vp = ctypes.c_void_p
    garcon.garcon_set_environment.argtypes = [ctypes.c_char_p]
    garcon.garcon_menu_new_for_path.restype = vp
    garcon.garcon_menu_new_for_path.argtypes = [ctypes.c_char_p]
    garcon.garcon_menu_load.restype = ctypes.c_int
    garcon.garcon_menu_load.argtypes = [vp, vp, ctypes.POINTER(vp)]
    garcon.garcon_menu_get_elements.restype = ctypes.POINTER(GList)
    garcon.garcon_menu_get_elements.argtypes = [vp]
    for fn in ("garcon_menu_get_type", "garcon_menu_item_get_type",
               "garcon_menu_separator_get_type"):
        getattr(garcon, fn).restype = ctypes.c_size_t
    gobject.g_type_check_instance_is_a.restype = ctypes.c_int
    gobject.g_type_check_instance_is_a.argtypes = [vp, ctypes.c_size_t]
    for fn in ("garcon_menu_element_get_name", "garcon_menu_item_get_desktop_id",
               "garcon_menu_item_get_command"):
        getattr(garcon, fn).restype = ctypes.c_char_p
        getattr(garcon, fn).argtypes = [vp]
    garcon.garcon_menu_element_get_visible.restype = ctypes.c_int
    garcon.garcon_menu_element_get_visible.argtypes = [vp]
    garcon.garcon_menu_item_get_categories.restype = ctypes.POINTER(GList)
    garcon.garcon_menu_item_get_categories.argtypes = [vp]
    glib.g_list_free.argtypes = [ctypes.POINTER(GList)]

    garcon.garcon_set_environment(b"XFCE")
    t_menu = garcon.garcon_menu_get_type()
    t_item = garcon.garcon_menu_item_get_type()
    t_sep = garcon.garcon_menu_separator_get_type()

    menu = garcon.garcon_menu_new_for_path(menu_file.encode())
    err = vp()
    if not garcon.garcon_menu_load(menu, None, ctypes.byref(err)):
        raise RuntimeError(f"garcon could not load {menu_file}")

    def s(b):
        return b.decode() if b else ""

    def walk(m):
        out = []
        node = garcon.garcon_menu_get_elements(m)
        head = node
        while node:
            el = node.contents.data
            if gobject.g_type_check_instance_is_a(el, t_sep):
                out.append({"type": "separator"})
            elif gobject.g_type_check_instance_is_a(el, t_menu):
                children = walk(el)
                visible = bool(garcon.garcon_menu_element_get_visible(el))
                out.append({"type": "menu", "name": s(garcon.garcon_menu_element_get_name(el)),
                            "visible": visible, "children": children})
            elif gobject.g_type_check_instance_is_a(el, t_item):
                cats = []
                c = garcon.garcon_menu_item_get_categories(el)
                while c:
                    cats.append(ctypes.cast(c.contents.data, ctypes.c_char_p).value.decode())
                    c = c.contents.next
                out.append({"type": "item", "id": s(garcon.garcon_menu_item_get_desktop_id(el)),
                            "name": s(garcon.garcon_menu_element_get_name(el)),
                            "command": s(garcon.garcon_menu_item_get_command(el)),
                            "categories": cats,
                            "visible": bool(garcon.garcon_menu_element_get_visible(el))})
            node = node.contents.next
        if head:
            glib.g_list_free(head)
        return out

    return walk(menu)


def shown(tree):
    """Drop invisible items and menus with nothing visible, like the panel."""
    res = []
    for el in tree:
        if el["type"] == "item":
            if el["visible"]:
                res.append(el)
        elif el["type"] == "menu":
            kids = shown(el["children"])
            if el["visible"] and any(k["type"] != "separator" for k in kids):
                res.append(dict(el, children=kids))
        else:
            res.append(el)
    return res


def dump(tree, indent=0):
    for el in tree:
        pad = "  " * indent
        if el["type"] == "separator":
            print(pad + "---")
        elif el["type"] == "menu":
            print(f"{pad}[{el['name']}]")
            dump(el["children"], indent + 1)
        else:
            print(f"{pad}{el['id']} | {el['name']} | {';'.join(el['categories'])}")


if __name__ == "__main__":
    t = shown(load(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else None))
    if os.environ.get("JSON"):
        print(json.dumps(t, indent=1))
    else:
        dump(t)
