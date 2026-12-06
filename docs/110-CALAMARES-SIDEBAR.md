# Calamares black sidebar (110-06 QA) and the "no autologin" note

2026-12-06 CT. Recipe-only fix. No package changed (the files live in
`config/includes.chroot`, not in an lcos-* deb).

## Black side panels
- Cause: Calamares 3.3.14 style keys in `branding.desc` are case-sensitive and
  start with a capital: `SidebarBackground`, `SidebarBackgroundCurrent`,
  `SidebarText`, `SidebarTextCurrent`. LCOS used the old 3.2 names
  (`sidebarBackground`, `sidebarText`, `sidebarTextSelect`,
  `sidebarTextHighlight`). Calamares logs `Unknown branding *style* entry` for
  all four, so the sidebar colours stay empty: black background and black step
  names on black (only the logo and the current-step highlight showed).
- Fix: use the 3.3 names with the same colours (navy `#0a1628` background,
  `#f5f5f5` step text, `#39ff14` current step). The 3.2 "TextHighlight" colour
  (`#0a1628`, same as the sidebar) becomes `SidebarBackgroundCurrent`.
- Also added `stylesheet.qss`: the About/Debug buttons at the foot of the sidebar
  use dark button text, unreadable on navy. The sheet gives them `#f5f5f5`.
- Window size (`900px,560px`) and the slideshow PNGs are not involved.

## Installed system lands on the LightDM greeter
- Not a bug. Autologin is ON by default (`users.conf` `doAutologin: true`), and
  `lcos-calamares-fix-lightdm` honours the box. The 110-0x QA install driver
  (`gui06.py`) clicks the checkbox OFF unless `KEEPAUTO=1` is set, so the greeter
  is the correct result for those runs. 0.9.7 installs run with `KEEPAUTO=1`
  autologged in on UEFI and BIOS.
