# LCOS 1.1 Beta 1 — boot menu notes

Beta only. The excalibur suite (LCOS 1.0.x) does not ship `lcos-bootmenu`
or these `lcos-base` 1.1.0-7 changes. Nothing here changes a 1.0.x boot
unless someone opts into the `lcos-beta` suite and installs the package.

## Secure Boot

LCOS does not support Secure Boot. The live ISO uses Debian's signed shim
and GRUB, and the Lunduke kernel is unsigned. With Secure Boot on, the
themed menu appears and then the firmware rejects the kernel. That error
looks like a bad download. It is not.

Turn Secure Boot off in the firmware setup, then boot the disk again.
The UEFI live menu prints this when GRUB reports `lockdown=y` (shim with
Secure Boot on), and points at the LCOS download page. GRUB 2.12 has no
`secure_boot` variable, and its script language has no `&&`; use `-a`.
Do not enroll a MOK.

## Installer: Encrypt on a slow machine (Beta known issue)

On a slow VM (TCG, no KVM) a fast click on Encrypt in Calamares can crash
the installer. The log shows a partition-model / BootLoaderModel race in
Calamares 3.3.14. The same warning shows up in install logs that still
finish. Real hardware is less likely to hit it, and that has not been
measured.

What to do: wait until the partition page has finished drawing, then
click Encrypt once. If Calamares closes, start the installer again; the
disk was not committed if the crash was on that page before Erase.
There is no low-risk config change that picks the encryption state
ahead of time without changing what the page offers, so this stays a
known issue for Beta. A newer Calamares is the real fix and is not in
this image.

## LUKS and the keyboard

The passphrase typed at the installed system's GRUB prompt uses the US
layout when the prompt is drawn by the GRUB EFI image. That is the case
when `/boot` is encrypted: the prompt happens before `grub.cfg` is read,
and this package does not rebuild the system GRUB image.

When `/boot` is plain and only the root filesystem is encrypted, the
prompt is in `grub.cfg`. `lcos-bootmenu install` writes
`/boot/grub/lcos.gkb` from `/etc/default/keyboard`, and
`/etc/grub.d/00_00_lcos_keymap` loads it before GRUB's `cryptomount`.
Type that passphrase in the layout you chose in the installer.

The second prompt, from the installed system (initramfs), uses the
console keymap from `console-setup`.

## Other systems and USB

The rEFInd picker hides this disk's `EFI/lcos`, `EFI/debian` and
`EFI/devuan` so they are not a second copy of the LCOS tile. Windows
(`EFI/Microsoft`) is shown. Another disk's Debian or Devuan directory
is shown when the ESP's PARTUUID could be read. USB installers are
scanned (`bootx64.efi` is not hidden by name). If a USB stick does not
appear, use the firmware boot menu: the firmware tool on the picker, or
the machine's one-time boot key.

## Live menu

Entries, on BIOS and UEFI: **LCOS Live**, **LCOS Live (safe graphics)**
(`nomodeset`), **LCOS Live (failsafe)** (`nomodeset` and `nosplash`;
SMP and ACPI stay on). Utilities: memory test (`memtest86+` from
Excalibur), verify integrity, and on UEFI the firmware setup. The menu
waits 30 seconds, then boots the first entry. The theme says
"LCOS 1.1 Beta 1". The picture mode is capped at 1920x1080.

## Installed menu

"LCOS (safe graphics)" is the newest kernel plus `nomodeset`. The normal
recovery entry is unchanged. rEFInd is the UEFI picker only after
`lcos-bootmenu install` has copied it, built the Boot options image, and
`efibootmgr` shows "LCOS Boot Menu". Until then GRUB stays visible.
