# LCOS 1.1 Beta 1 — boot menu notes

Beta only. The excalibur suite (LCOS 1.0.x) does not ship `lcos-bootmenu`
or these `lcos-base` 1.1.0-7 changes. Nothing here changes a 1.0.x boot
unless someone opts into the `lcos-beta` suite and installs the package.

## Secure Boot

LCOS does not support Secure Boot. The live ISO has no shim and no
signed GRUB (auto/config: `--uefi-secure-boot disable`), and the
Lunduke kernel is unsigned. With Secure Boot on, the firmware refuses
the ISO's first loader (the LCOS rEFInd picker) before any LCOS screen
appears; depending on the firmware that is a "Security violation" style
message or a silent fall-through to the next boot device. That looks
like a bad download. It is not.

Turn Secure Boot off in the firmware setup, then boot the disk again.
Do not enroll a MOK. The GRUB `lockdown=y` notice in the live menu
(config.cfg) is kept, but on 1.1 media it is only reached if something
else (another shim) starts the live GRUB with Secure Boot on. GRUB 2.12
has no `secure_boot` variable, and its script language has no `&&`;
use `-a`.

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

**UEFI (64-bit):** the firmware starts the LCOS rEFInd picker
(`EFI/boot/bootx64.efi`, the patched rEFInd and Mac-style theme from
`lcos-bootmenu`, the same picker an install gets). It shows one
**LCOS Live** tile and the shutdown, restart and firmware tools, waits
5 seconds, then starts the live GRUB (`EFI/lcos-live/grubx64.efi`)
with its menu hidden, which boots LCOS Live straight away ("Starting
LCOS..."). **F2** (or Tab) on the tile opens **Boot options**
(`EFI/lcos-live/menux64.efi`): the full live GRUB menu below, with its
30 second countdown. Holding Shift as GRUB starts does the same. The
picker writes nothing to the stick (`use_nvram` stays on, so rEFInd
remembers the last choice in firmware NVRAM, not in `efi.img`).
Built at bake time by `local/live-build/scripts/build/lcos-live-efi`;
`config/hooks/normal/0120-lcos-refind-efi-guard.hook.binary` fails
the bake when rEFInd, its config or its theme is missing from
`boot/grub/efi.img` or `EFI/boot`.

**BIOS, and 32-bit UEFI (`bootia32.efi`):** no picker; the themed GRUB
menu below shows as before.

GRUB live menu entries: **LCOS Live**, **LCOS Live (safe graphics)**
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
