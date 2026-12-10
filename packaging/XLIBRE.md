# XLibre from-source rebuild (LCOS 0.3)

Rebuilt 2026-08-25 (America/New_York) for this 0.3 recipe only.
**Not** added to the already-signed `packaging/apt-repo/` (that would
invalidate InRelease / Release.gpg). **Not** a user-facing apt source.
Bake installs these from `config/packages.chroot/`; the same bytes live
in `packaging/debs/xlibre/`.

Rollback of the previous vendored 25.0.0.12 / 7.8+4 set is under
`packaging/debs/xlibre-25.0.0.12-vendor/`.

No ISO was baked. Nothing was uploaded. `xlibre-deb.github.io` was not
added. LCOS-Branding was not used.

## Build environment

| Item | Value |
|------|-------|
| Method | Devuan Excalibur amd64 **chroot** (not a Trixie host build) |
| Bootstrap | `debootstrap --variant=minbase` using helper `lcos-live-03/helpers/debootstrap-excalibur` |
| Mirror | `http://ftp.fau.de/devuan/merged` |
| Keyring | `/usr/share/keyrings/devuan-archive-keyring.gpg` (devuan-keyring 2026.01.13) |
| Chroot libc | `libc6` 2.41-12+deb13u3 (Excalibur). Depends use `libc6 (>= 2.38)` or shlibdeps; nothing newer than Excalibur. |
| Toolchain | gcc 14.2.0, meson 1.7.0, ninja 1.12.1 |
| Maintainer | LCOS <lcos@lunduke.com> |
| Signing | **UNSIGNED** (`dpkg-deb --build`) |
| Server meson | `--buildtype=release`, `-Dxorg=true`, Xephyr/Xnest/Xvfb/xfbdev off, `-Dsystemd_logind=false`, `-Dseatd_libseat=true`, `-Dlegacy_nvidia_padding=false` |

Work lived under `/workspace/lcos-live-03` and `/tmp` (chroot `/tmp/excalibur-xlibre`, sources `/tmp/xlibre-build`). `/workspace/lcos-live` (0.2) was not touched.

## ABI (from xlibre-xserver-25.1.9)

Read after `ninja install` from `xorg-server.pc` and
`hw/xfree86/common/xf86Module.h`.

| Variable | Value | Notes |
|----------|-------|--------|
| `abi_xinput` | **26.0** | pkg-config + header `ABI_XINPUT_VERSION` |
| `abi_videodrv` (active) | **28.0** | `legacy_nvidia_padding=false` → `SET_ABI_VERSION(28, 0)` |
| pkg-config `abi_videodrv` raw | `28.128.0` | meson awk matches both `#ifdef` lines in `xf86Module.h` and concatenates `28.1`+`28.0`. **Ignored.** Provides use major **28**. |
| module dir | `/usr/lib/xorg/modules/xlibre-25` | 25.1 ABI tag (was `xlibre-25.0` on 25.0.0.12) |

`xserver-xlibre-core` Provides: `xorg-input-abi-26`, `xorg-video-abi-28`,
`xorg-video-abi-25` (NVIDIA compat, same as the old 25.0.0.12 package),
`xserver-xorg-core (= 2:21.98)`, `xserver-xorg-video-modesetting`.

Drivers Depend on those ABI virtuals plus `xserver-xlibre-core (>= 2:25.1.9)`.

## Git tags (shallow clone `--depth 1 --branch TAG`, not master)

| Repo | Tag | Commit |
|------|-----|--------|
| [X11Libre/xserver](https://github.com/X11Libre/xserver) | **xlibre-xserver-25.1.9** | `f844d7a86c10fd5cc89083e7daf97b862b8ca1fd` |
| [X11Libre/xf86-input-libinput](https://github.com/X11Libre/xf86-input-libinput) | xlibre-xf86-input-libinput-25.0.1 | `4eb6691efeef4969a05b1d6b77d980943fb9760e` |
| [X11Libre/xf86-video-amdgpu](https://github.com/X11Libre/xf86-video-amdgpu) | xlibre-xf86-video-amdgpu-25.1.2 | `8b491b5a07064d9d8f849c51c9dd8354706a2337` |
| [X11Libre/xf86-video-ati](https://github.com/X11Libre/xf86-video-ati) | xlibre-xf86-video-ati-25.0.1 | `e192d6a87495e3b91a1c85c3a2243def23abecd7` |
| [X11Libre/xf86-video-fbdev](https://github.com/X11Libre/xf86-video-fbdev) | xlibre-xf86-video-fbdev-25.0.0 | `b69995d4da347283400d9cc185eeda041288c9da` |
| [X11Libre/xf86-video-nouveau](https://github.com/X11Libre/xf86-video-nouveau) | xlibre-xf86-video-nouveau-25.0.1 | `6cfa57f1eeb19a9a09f0aaea49d5cf24a37905ee` |
| [X11Libre/xf86-video-vesa](https://github.com/X11Libre/xf86-video-vesa) | xlibre-xf86-video-vesa-25.0.0 | `850ec6dc643bf18d9011770b5b6fef7edfb927ce` |
| [X11Libre/xf86-video-vmware](https://github.com/X11Libre/xf86-video-vmware) | xlibre-xf86-video-vmware-25.0.0 | `3580a57072304cecdf256733acfba1dc11cd366d` |

No `xf86-video-radeon` repo (radeon lives in ati). No invented tags.
No intel/qxl/legacy tail. 25.2.2 was not used.

## Package table

| Package | Version | Tag | ABI | Bytes | SHA256 | Status |
|---------|---------|-----|-----|------:|--------|--------|
| xserver-xlibre-core | 2:25.1.9-1+lcos1 | xlibre-xserver-25.1.9 | provides input-26 / video-28 | 1553512 | e34b86d703cf851988f799f9bd125ad98a48a5ff28bdfe459010806cbb2f3821 | ok |
| xserver-xlibre-common | 2:25.1.9-1+lcos1 | xlibre-xserver-25.1.9 | n/a | 16488 | 476bb5fcc91db89958811388c7c0992fb0b49b8110b19b4eecad14e5b5f2ad0a | ok |
| xserver-xlibre | 1:25.1.9-1+lcos1 | metapackage | n/a | 1380 | a460c0c5ace3e037ebf3edff1717c1fbcfdaaeb198edb37ad3403fb2c7217760 | ok |
| xlibre | 1:25.1.9-1+lcos1 | metapackage | n/a | 1476 | e0d8ddda1cda7493aff3ef736176238b747469890cb9b8dd98929c6e420f274c | ok |
| xlibre-x11-common | 1:25.1.9-1+lcos1 | session scripts (see notes) | n/a | 18392 | 2f977684848deb6861d1d85cbbcc53a5d0c993f950f428ac45e6420355c15156 | ok |
| xserver-xlibre-input-libinput | 25.0.1-1+lcos1 | xlibre-xf86-input-libinput-25.0.1 | input-26 | 43408 | 117afb33c0bbc2ac538beed60db7cea17b2b8425a08fcc1d6f41ce45f87ea2ec | ok |
| xserver-xlibre-input-all | 1:25.1.9-1+lcos1 | metapackage (Depends: libinput) | n/a | 1372 | f9f97b32ea398c363f9f844b4a91cca1b958207535b7ecbcf49277c0c709b77d | ok |
| xserver-xlibre-video-amdgpu | 25.1.2-1+lcos1 | xlibre-xf86-video-amdgpu-25.1.2 | video-28 | 71612 | 3e03da6ec399fadcf588f55f61504b3fc13124cbd770b153811b8afbd2bd5c67 | ok |
| xserver-xlibre-video-ati | 1:25.0.1-1+lcos1 | xlibre-xf86-video-ati-25.0.1 | video-28 | 146972 | d6dbccaea6995a0fb88fa3c0f4efd4aef92bbf4d384672ef40195c88831f421a | ok (ati+radeon) |
| xserver-xlibre-video-fbdev | 1:25.0.0-1+lcos1 | xlibre-xf86-video-fbdev-25.0.0 | video-28 | 10400 | d3e287036d8ec34495e8b261e72b7781d99a5331937c73c466d8db66a2b66389 | ok |
| xserver-xlibre-video-nouveau | 1:25.0.1-1+lcos1 | xlibre-xf86-video-nouveau-25.0.1 | video-28 | 85232 | b9d8acb02f60f8c9dcd74d6adcf7d27558b5e29ba53cbbb8e7eab8473ebd027d | ok |
| xserver-xlibre-video-vesa | 1:25.0.0-1+lcos1 | xlibre-xf86-video-vesa-25.0.0 | video-28 | 12708 | 6edf0cfd6c242759592e23b8bd74594fd320e12aa31c2f5f45fb09823a1c08e9 | ok |
| xserver-xlibre-video-vmware | 1:25.0.0-2+lcos1 | xlibre-xf86-video-vmware-25.0.0 | video-28 | 72620 | a5a920a8ad076458e06e5d5b7304e64856477e4a0d2fa75f1830c0d129ca6011 | ok (vmwgfx/KMS) |
| xserver-xlibre-video-all | 1:25.1.9-1+lcos1 | metapackage | n/a | 1416 | ee84ab83cb0a757325f3cbb45d6696b5cfc4e088dedc465eb77305f01e108fbb | ok |

`config/package-lists/xlibre.list.chroot` still lists names only so `lb`
installs these debs. Epochs kept where the old package had them (server
epoch 2; ati/fbdev/nouveau/vesa/vmware epoch 1) so versions sort newer
than 2:25.0.0.12-1 / 1:7.8+4 / 1:22.0.0.3-1.

## What failed / skipped / notes

| Item | Result |
|------|--------|
| Server 25.1.9 | Built (meson). `XLibre X Server 1.25.1.9` reported by `Xorg -version`. |
| libinput 25.0.1 | Built (meson) into `…/xlibre-25/input/libinput_drv.so`. |
| amdgpu 25.1.2 | Built (meson). Default meson `moduledir` is `xorg/modules`; rebuilt with `-Dmoduledir=xorg/modules/xlibre-25` so it matches the 25.1 loader path. |
| ati 25.0.1 | Built (autotools) against 25.1.9 ABI. **No 25.1 tag exists**; 25.0.1 is the latest xlibre tag and it compiled. Ships **both** `ati_drv.so` and `radeon_drv.so` in this one package (no invented xf86-video-radeon repo/package). Old 25.0.0.12 ati wrapper depended on a missing `xserver-xlibre-video-radeon`. |
| fbdev / nouveau / vesa | Built (autotools). |
| vmware 25.0.0 | Rebuilt 2026-08-25 (ET) with vmwgfx/KMS as `1:25.0.0-2+lcos1`. This tag’s `configure.ac` never assigns `BUILD_VMWGFX=yes` (no `--enable-vmwgfx` flag). Forced with `export BUILD_VMWGFX=yes` before `./configure --with-xorg-module-dir=/usr/lib/xorg/modules/xlibre-25 --enable-vmwarectrl-client`. libdrm / xatracker / libudev already present in the Excalibur chroot; configure printed “whether to build Kernel Mode Setting and 3D: yes” and `config.h` has `#define BUILD_VMWGFX 1`. Stripped `vmware_drv.so` is 178584 B (2D-only was 65224 B) and links libxatracker2 / libdrm2 / libeudev1. Also ships `vmwarectrl`. Old 2D deb kept as `packaging/debs/xlibre/xserver-xlibre-video-vmware_25.0.0-1+lcos1.2d-only.deb`. No `xlibre-xf86-video-vmware-25.1.*` tag exists (only 25.0.0). |
| intel, qxl, evdev, wacom, … | Skipped (not needed; video-all Depends only on drivers actually built). |
| Xephyr / Xvfb / Xnest / -dev / -dbgsym / -legacy | Not packaged. |
| xlibre-x11-common files | Session infrastructure (`Xsession`, `Xsession.d`, `rgb.txt`, init script) reused from the old 7.8+4 vendor package (not ABI-dependent; xserver source does not ship them). Repackaged 1:25.1.9-1+lcos1. Dropped the old `changelog.xorg.old.gz`, which is why the deb is ~18 KiB vs ~215 KiB. |
| Trixie host build | Not used. Host `apt` on Trixie had a security/base version skew (`libxfont2` 1:2.0.6-1+deb13u1 vs -dev 1:2.0.6-1+b3); Excalibur chroot avoided that. |
| Install test | In the Excalibur chroot: all 13 runtime/meta debs (everything except the `xlibre` fonts/apps metapackage) `dpkg -i` + configure together. `dpkg -C` clean. `xlibre-x11-common` Conflicts/Provides `x11-common` as designed (had to remove Debian `x11-common` first in the build chroot because `keyboard-configuration` had pulled it). No leftover Depends on 25.0.0.12 packages. |

## video-all Depends (built set)

`xserver-xlibre-video-amdgpu, xserver-xlibre-video-ati, xserver-xlibre-video-fbdev, xserver-xlibre-video-nouveau, xserver-xlibre-video-vesa, xserver-xlibre-video-vmware`

## Module layout on disk

```
/usr/lib/xorg/modules/xlibre-25/
  libglamoregl.so libexa.so libfbdevhw.so libint10.so
  libshadow.so libshadowfb.so libvgahw.so libwfb.so
  extensions/libglx.so
  drivers/modesetting_drv.so          (from core)
  drivers/{amdgpu,ati,radeon,fbdev,nouveau,vesa,vmware}_drv.so
  input/libinput_drv.so
  input/inputtest_drv.so              (from core; unused)
```

xlibre-debian `debian/` from `xlibre-debian/xlibre-server` was inspected as a
**template** only (file split, Provides). Their apt source was not added.

## SHA256SUMS

See `packaging/debs/xlibre/SHA256SUMS` (same bytes as `config/packages.chroot/`).

## Update: 25.1.11-1+lcos1 (2026-11-04, America/Chicago)

Rebuilt from tag **xlibre-xserver-25.1.11** (`ec1f2d37daa1450d8452abb547de4546321d7bb9`) with the
recipe above; only tag and version changed. Excalibur chroot re-created over HTTPS
(`https://ftp.fau.de/devuan/merged`; plain HTTP is blocked from the build box) with
libc6 2.41-12+deb13u4. Meson needs `--libdir=lib` to keep `/usr/lib/xorg/modules/xlibre-25`
(default would be the multiarch path). ABI unchanged (input 26.0, video 28.0, ext 11.0), so the
drivers were **not** rebuilt. Details and SHA256s: `config/packages.chroot/SEED-xlibre-25.1.11-1.txt`.
25.1.9 debs kept in `packaging/debs/xlibre-25.1.9-rollback/`.

| Package | Version | SHA256 |
|---|---|---|
| xlibre-x11-common | 1:25.1.11-1+lcos1 | d399b08e512b3269385ec342e0882ce3edd046717e8242e0c85817985baa3ccc |
| xlibre | 1:25.1.11-1+lcos1 | 9d3521a16007fffa6d57b0f1230f69e9a0ab752d21e999593a161e70215f1330 |
| xserver-xlibre-common | 2:25.1.11-1+lcos1 | 22ef0de657658a2dd9afe1d145dccd51f999ea69d702be14441d88b40b4eeed5 |
| xserver-xlibre-core | 2:25.1.11-1+lcos1 | 97cf1a6fb042e9d2cd3249ae420398a2adaa57d964f199913b0ad6989abbd6b2 |
| xserver-xlibre-input-all | 1:25.1.11-1+lcos1 | 8110eaad5fd06698ec1658a0e7b3464edbafe286e94e5132b324e62e10e3947f |
| xserver-xlibre-video-all | 1:25.1.11-1+lcos1 | e2eb436353f7ea6b75c9f88c94959d5337ee6ee0bf50486cb4f683ceb8c09d6b |
| xserver-xlibre | 1:25.1.11-1+lcos1 | 4aa7391aa6a88f01d6a16eb2e601af616591c81aaf42593ef5385be26adb1f84 |

## Update: 25.1.11-1+lcos2 (2026-11-12, America/Chicago)

Port of the LCOS 1.0.2 #202 hotfix onto the 1.1 tree. The seven debs are the
same bytes as tag `lcos-1.0.2-release` (commit 951696e9). Built from the same
tag as 25.1.11-1+lcos1
(**xlibre-xserver-25.1.11** = `ec1f2d37daa1450d8452abb547de4546321d7bb9`) plus two
cherry-picks of XLibre master, applied cleanly with `git apply`:

| Patch | Upstream commit | What |
|---|---|---|
| `packaging/xlibre/hotfix-202/0001-xfree86-common-introduce-SingleDriver-server-flag.patch` | `54a4b5f670de257c83cdb8b6a743a1592e2e78d4` | SingleDriver server flag |
| `packaging/xlibre/hotfix-202/0002-xfree86-man-add-SingleDriver-server-flag-to-man-page.patch` | `7d7a6c513be268483ecb52ceb341d5600a7878c5` | man page |

The third commit on XLibre PR #1749 (`f06db2d6c`) was not included. The amdgpu DDX was
not rebuilt: ABI is still input 26.0 / video 28.0 / extension 11.0
(`legacy_nvidia_padding=false` selects `SET_ABI_VERSION(28, 0)`; pkg-config still
prints the raw `28.128.0` and that value is still ignored). Drivers stay at +lcos1.
`xserver-xlibre-video-amdgpu` SHA256 is unchanged
(`3e03da6ec399fadcf588f55f61504b3fc13124cbd770b153811b8afbd2bd5c67`).

The option does nothing unless a config turns it on. That file is
`/usr/share/X11/xorg.conf.d/05-lcos-singledriver.conf` in **lcos-base 1.1.0-2**,
not in the xserver deb. `/usr/share/X11/xorg.conf.d` is where lcos-base already
shipped X server policy. A later ServerFlags section can set SingleDriver off.

### Build environment

Devuan Excalibur amd64 chroot, `debootstrap --variant=minbase` with
`helpers/debootstrap-excalibur`, mirror `https://ftp.fau.de/devuan/merged`.
Keyring package on that mirror is **devuan-keyring 2025.08.09** (the 2026.01.13
keyring named in the 25.1.11 note is not published there now). libc6
**2.41-12+deb13u4**. Toolchain: gcc **14.2.0** (Debian 14.2.0-19), meson **1.7.0**,
ninja **1.12.1**. `libunwind-dev` 1.8.1-0.1 and `nettle-dev` 3.10.1-1 were
installed. The xfont development package on Excalibur is `libxfont-dev`
(1:2.0.6-1+deb13u1), which provides libxfont2. Unsigned `dpkg-deb`. No ISO bake,
no apt publish.

### Meson command

Run from the patched tag checkout. This is the command that produced the debs.
`-Dsha1=libnettle` and `-Dlibunwind=true` are explicit because the defaults do
not select them: sha1 `auto` prefers libmd when `libmd-dev` is installed, and
libunwind defaults to false. That is the 25.1.11 drift (SHA1 from libmd, no
libunwind, no SECURITY extension). `-Dxcsecurity=true` turns the extension back
on. `-Dglamor=true`, `-Dudev=true` and `-Dudev_kms=true` match what 25.1.9 and
25.1.11 shipped. Xephyr, Xnest, Xvfb and xfbdev stay off, as in the 25.1.9 recipe.
GLX stays linked into Xorg; that comes from upstream 25.1.11 (2e425acb3), not
from a meson drift, and was left as upstream shipped it.

```
meson setup /tmp/xlibre-build \
  --prefix=/usr \
  --libdir=lib \
  --buildtype=release \
  -Dxorg=true \
  -Dxephyr=false \
  -Dxnest=false \
  -Dxvfb=false \
  -Dxfbdev=false \
  -Dglamor=true \
  -Dudev=true \
  -Dudev_kms=true \
  -Dsystemd_logind=false \
  -Dseatd_libseat=true \
  -Dlegacy_nvidia_padding=false \
  -Dxcsecurity=true \
  -Dlibunwind=true \
  -Dsha1=libnettle \
  -Ddocs=true \
  -Ddevel-docs=false \
  -Ddocs-pdf=false
```

Meson 1.7.0 reported `xcsecurity: true`, `libunwind: true`, `sha1: libnettle`,
`seatd_libseat: true`, `systemd_logind: false`. Generated `dix-config.h` has
`#define XCSECURITY 1`, `#define HAVE_LIBUNWIND` and
`#define HAVE_SHA1_IN_LIBNETTLE 1`. `ninja` then
`DESTDIR=... ninja install`. Packaged files are the same set as 25.1.11-1+lcos1
(no headers, no Xephyr/Xvfb). Binaries stripped.

### Checks

`Xorg -version` prints `XLibre X Server 1.25.1.11`. NEEDED on the packaged Xorg:
libnettle.so.8 and libunwind.so.8 are back (25.1.9 had them; 25.1.11-1+lcos1 had
libmd.so.0 and no libunwind). libGL.so.1 is still needed, as in 25.1.11-1+lcos1.
Glamor dlopens libEGL through libepoxy, and this xserver deb does not Depend
on libegl1. lcos-base 1.1.0-2 does, and `base.list.chroot` lists it, so
autoremove cannot drop it when Qt or VLC is removed.
`Xorg -help` lists SECURITY as a runtime extension; the shipped 25.1.11-1+lcos1
binary does not. `strings` contains `SingleDriver` and
`Allowing %s one driver to add non-GPU screens`. `xorg.conf(5)` documents
SingleDriver. An Xvfb built from the same tree with the same options except
`-Dxvfb=true -Ddocs=false` came up on `:99`; `xdpyinfo` reported vendor XLibre,
release 12501011, and the extension list included SECURITY.
`Xorg -showopts` segfaults in this chroot for both this binary and the shipped
25.1.11-1+lcos1 binary (null deref while scanning modules), so it was not used
as the SingleDriver check.

25.1.11-1+lcos1 debs of the seven rebuilt packages are in
`packaging/debs/xlibre-25.1.11-1+lcos1-rollback/`.

| Package | Version | SHA256 |
|---|---|---|
| xlibre-x11-common | 1:25.1.11-1+lcos2 | f99127db9fca72c0f6aa0746f922c32410e33d2b6691def3760e17567c906fdf |
| xlibre | 1:25.1.11-1+lcos2 | e068f7cb6da9e24e813572db25e291b0c5aca58726ffb889e428b2e65f95c0f0 |
| xserver-xlibre-common | 2:25.1.11-1+lcos2 | 88e3cf2d087e0fd7d5bd39ed9498efdf4d2181e132e2d4398fe886f3875a52a1 |
| xserver-xlibre-core | 2:25.1.11-1+lcos2 | 5347d94ed6587f9f2e5fb2df193d658d0bd8c99d9647e1e517a4d9f734bc9a2b |
| xserver-xlibre-input-all | 1:25.1.11-1+lcos2 | 36891a07e013a8a6d8509f558e36f41b474ae125bf401c6c59fa539b9d996289 |
| xserver-xlibre-video-all | 1:25.1.11-1+lcos2 | 8e086a2ce2560c4e3b5c05b26402089476c8cbbbc36aeeb412d05edec1553d1e |
| xserver-xlibre | 1:25.1.11-1+lcos2 | 053663afe0080915eb69dc8f6ed35a27c661b533fd9117d38d8d165e1e053120 |

## Update: 25.1.11-1+lcos3 (2026-11-30)

The seeded XLibre server and metapackages are `25.1.11-1+lcos3`. They are
the `+lcos2` build above, reversioned so an upgrade from either `+lcos1` or
`+lcos2` selects them. They were not compiled again. The XLibre server
binary is byte-identical to that build (BuildID
`61c36fb470d674050d83680064715fadb75d5382`). NEEDED still includes
`libnettle.so.8`, `libunwind.so.8`, and `libGL.so.1`. `strings` has
`SingleDriver`. `xorg.conf(5)` documents it. Source is tag
**xlibre-xserver-25.1.11** (`ec1f2d37daa1450d8452abb547de4546321d7bb9`) plus
the two cherry-picks in `packaging/xlibre/hotfix-202/`. The third commit on
XLibre PR #1749 (`f06db2d6c`) was not taken. ABI is unchanged, so the
drivers stay `+lcos1`. `xserver-xlibre-video-amdgpu` SHA256 is still
`3e03da6ec399fadcf588f55f61504b3fc13124cbd770b153811b8afbd2bd5c67`.

`+lcos1.1` does not sort above `+lcos2`. After the shared prefix `1+lcos`,
the numbers 1 and 2 decide it, so the `.1` is never compared. A revision of
`1.1+lcos1` would sort higher (`.` sorts after `+`) but it leaves the
`+lcosN` series used since 25.1.9. `+lcos3` stays in that series.

Control fields that embed the revision (`Version`, `Depends` lower bounds,
`Provides` versions) say `+lcos3`. `xserver-xlibre-core` and
`xserver-xlibre-common` also gain a `+lcos3` changelog stanza. The other
five payloads match `+lcos2`. Previous `+lcos1` debs of these seven
packages stay in `packaging/debs/xlibre-25.1.11-1+lcos1-rollback/`.

[XLibre PR #4080](https://github.com/X11Libre/xserver/pull/4080) (merge
`c66273f7b623b7eba3e5b7cf958794673c918525`, patch
`6f3d19537721929b639d69739bb0873fdcc0747b`) is not in this build. It drops
`libxserver_glx` from the server link, which is the fix for the crash in
X11Libre issue #4076 (AMD Radeon 9070 / 9060 XT). Taking it means compiling
the server again, so these debs would no longer be the 1.0.2 binaries.

The option is turned on by
`/usr/share/X11/xorg.conf.d/05-lcos-singledriver.conf` in **lcos-base
1.1.0-4**. That package is master's 1.1.0-3 (firmware-mediatek pin, dirty
writeback sysctl, `Depends: libegl1`) plus this snippet. `libegl1` is also
listed in `base.list.chroot` and `xlibre.list.chroot`.

| Package | Version | SHA256 |
|---|---|---|
| xlibre-x11-common | 1:25.1.11-1+lcos3 | c5d9fb765810145720afaba0989d23654c0c0d59ba5d2717907af655a168067e |
| xlibre | 1:25.1.11-1+lcos3 | d84b0094229d7a7e18bece2efd48297434c5c3ff945678be109c0343f829ed06 |
| xserver-xlibre-common | 2:25.1.11-1+lcos3 | 430fc544b28fb06f05baef46c9dd3e420114eca2817dbed57b23ebda44fc01c3 |
| xserver-xlibre-core | 2:25.1.11-1+lcos3 | 8eec6ac88bf66ba58aaf813ec12a6158fc685bbf31e3aade1b73a2e902c4717e |
| xserver-xlibre-input-all | 1:25.1.11-1+lcos3 | 9fee90c3afcbbb06f1d26f48487a291517789e533aaa5e5ac1990ef0453acb1f |
| xserver-xlibre-video-all | 1:25.1.11-1+lcos3 | 65c8f0db13a899d03cb5b905adf675bb217240bb085c188442ec15671a7eddd5 |
| xserver-xlibre | 1:25.1.11-1+lcos3 | 347fd4172a690e86fa3e36de550ce8de1c1e40ddc98608c1b24670ceb947d04a |
| lcos-base | 1.1.0-4 | c54cf090742985643bba118f90b2a8e3d05652e78c945f8cf7eabeaddcc39f07 |

## Update: 25.2.4~rc1-1+lcos1 (2026-12-02, America/Chicago), PRE-RELEASE TEST BUILD

Editor's order 2026-12-02 8:00 PM CT: build the newest XLibre 25.2.4 release candidate
and test it in LCOS 1.1 before 25.2.4 final (expected Saturday 2026-12-05). These debs
must be rebuilt from the final tag before 1.1 ships.

Source: **xlibre-xserver-25.2.4-rc1** (`83f8573e02f74f9b6f0786e9e40df5e5a43e8720`,
lightweight tag, 2026-11-20). It was the only 25.2.4 RC tag upstream at build time.
`release/25.2` was at `da11999ffdee11a632da9e8e3fba8f1df263c1fb` and was not used.

### Patches

None. Both `packaging/xlibre/hotfix-202/` patches are dropped because upstream already has them:

| Patch | Status in 25.2.4-rc1 |
|---|---|
| 0001 SingleDriver server flag (`54a4b5f67`) | Upstream. Code in `xf86Bus.c`, `xf86Config.c` and `xf86Init.c` is identical. `singleDriver` sits in `include/xf86Privstr.h` (the header moved), so the old patch no longer applies. |
| 0002 man page (`7d7a6c513`) | Upstream. Reverse-applies cleanly. |

XLibre PR #4080 (the GLX link revert) is not needed either. The 25.2 Xorg has no
`libGL.so.1` in NEEDED; only the `libglx.so` module needs it.

### Build

The meson command is the +lcos2 one above, unchanged. It ran in a fresh Excalibur chroot:
libc6 2.41-12+deb13u5, gcc 14.2.0, meson 1.7.0, ninja 1.12.1. `-Ddocs=true` needs `xmlto`,
`xsltproc`, `docbook-xml` and `docbook-xsl`. `meson test` passed 11/11.
`Xorg -version` prints `XLibre X Server 1.25.2.4`; the version string drops the `-rc1`.
Packaging used `packaging/xlibre/package-25.2.4-rc.sh`, which takes the +lcos3 debs as
templates and swaps in the new payload. The file set is the same as +lcos3.
`dpkg-shlibdeps` raises the `libdrm2` floor to 2.4.116; Excalibur has 2.4.124.

### Version

`25.2.4~rc1-1+lcos1`. The `~` makes `2:25.2.4-1+lcos1` (final) sort above it, and rc2
sorts above rc1. It still sorts above `2:25.1.11-1+lcos3`.

### Drivers

ABI is unchanged: input 26.0, video 28.0 (`legacy_nvidia_padding=false`), extension 11.0,
and the module dir is still `xlibre-25`. The drivers were not rebuilt. A symbol check
using the same logic as the server's new `abi/check-symbols.sh` found 0 unresolved symbols
for amdgpu, ati, radeon, nouveau, vmware, fbdev, vesa and libinput. A header diff from
25.1.11 found no layout change in ScreenRec, WindowRec, ClientRec, ScrnInfoRec, GCRec or
PictureRec. `DamageRec`'s public part matches 25.1.9, the SDK the drivers were built
against. A cleaner option for the final build is rebuilding the drivers against the
25.2 SDK with upstream's `abi/run-matrix.sh`.

### Smoke test

TCG only, BIOS. The lcos-live-110-03 squashfs had these debs installed over +lcos3 with
`dpkg -i`, and `dpkg -C` was clean. It booted to the XFCE desktop with modesetting on
Virtual-1 at 1280x800, and SingleDriver was on. The only `(EE)` was glamor refusing
llvmpipe, which also happens with 25.1.11 in VMs. Real-hardware testing is still open.
That includes AMD and upstream issue #3527 (modesetting probe fallback).

| Package | Version | SHA256 |
|---|---|---|
| xlibre-x11-common | 1:25.2.4~rc1-1+lcos1 | afaedb287bc879be4ac8e565562a13a6ee836d15e5e76b3e96e9f8bf4f09adcd |
| xlibre | 1:25.2.4~rc1-1+lcos1 | f16f6a67f951f4d49abf59891164fa4e205ad099a6381ee0d29f0790670d6e28 |
| xserver-xlibre-common | 2:25.2.4~rc1-1+lcos1 | 5e66acb032aa9138a68a3dfbfd683a764a3a5df0561db293d4ee841d34123354 |
| xserver-xlibre-core | 2:25.2.4~rc1-1+lcos1 | ef5434bec99ed951ae152255415aac1c911c463f05b49e2a468eb958a0629703 |
| xserver-xlibre-input-all | 1:25.2.4~rc1-1+lcos1 | 909234041205b288a01107e309799ca0872b9574e0c6b8c71ab0239d03a31ab8 |
| xserver-xlibre-video-all | 1:25.2.4~rc1-1+lcos1 | 6e533b071dad7799c7c08ae0994de9beb8873c7fd7a1b0b16b2dee5e5ee5bc2d |
| xserver-xlibre | 1:25.2.4~rc1-1+lcos1 | 904f6e359ca42dd13a7de263fc76bc2574c8b2f8f4b47526ff1f9a6f4479f7ff |

## Update: 25.2.4~rc2-1+lcos1 (2026-12-04, America/Chicago), PRE-RELEASE TEST BUILD

Editor's order 2026-12-04 8:17 AM CT: build XLibre 25.2.4-rc2, seed it into lcos-live, and
have Chloe bake a test ISO. This seed does not include the bake. These debs must be rebuilt
from the 25.2.4 final tag before 1.1 ships.

Source: **xlibre-xserver-25.2.4-rc2** (`28232edb71bdb3a0ab814d57a3be3b0f8f9b1a51`,
lightweight tag, "release 25.2.4-rc2", committed 2026-12-03 10:21 PM CT). Announced in
[X11Libre discussion #576](https://github.com/orgs/X11Libre/discussions/576)
(2026-12-04 6:37 AM CT). `release/25.2` is identical to this tag and was not used as a
moving tip. 42 commits / 58 files since rc1.

### Patches

None. Same as rc1: both `packaging/xlibre/hotfix-202/` patches stay dropped because they
are upstream.

### Build

The meson command is the +lcos2 one above, unchanged. It ran in the existing Excalibur
chroot at `/tmp/excalibur-xlibre-2524` (the rc1 chroot, kept): libc6 2.41-12+deb13u5,
gcc 14.2.0, meson 1.7.0, ninja 1.12.1, libdrm 2.4.124. `meson test` passed 11/11.
`Xorg -version` prints `XLibre X Server 25.2.4-rc2`. Upstream now keeps the pre-release
suffix in the banner; rc1 printed `XLibre X Server 1.25.2.4` and dropped `-rc1`.
Packaging used `packaging/xlibre/package-25.2.4-rc.sh`, same template method as rc1.
`libdrm2` floor stays `>= 2.4.116`. File lists match the rc1 debs. Depends match rc1
aside from the version bump.

### Version

`25.2.4~rc2-1+lcos1`. `dpkg` sorts `2:25.2.4~rc2-1+lcos1` above `2:25.2.4~rc1-1+lcos1`
and below `2:25.2.4` (final).

### Drivers

ABI is unchanged: input 26.0, video 28.0 (`legacy_nvidia_padding=false`), extension 11.0,
and the module dir is still `xlibre-25`. Provides are still `xorg-input-abi-26` and
`xorg-video-abi-28`. The drivers were not rebuilt. A symbol check found 0 unresolved
symbols for amdgpu, ati, radeon, nouveau, vmware, fbdev, vesa and libinput.

### Notable rc2 changes (not in the seeded rc1)

CVE-2026-93536 (Xi `WindowGone` gesture sprite traces), CVE-2026-50264 (DRI2
`do_get_buffers` off-by-one heap overflow), modesetting records the real probed DRM node
before claiming an fb slot, modesetting is tried after hardware-specific drivers (#4239),
GPU hot-plug / multi-GPU slot fixes, Present `abort_vblank` routed to the CRTC's screen
(Reverse PRIME), and a software cursor forced on VM GPUs (`virtio_gpu`, `qxl`, `vmwgfx`,
and similar). Upstream #3527 (AMD modesetting probe fallback) is still open; the probe and
driver-order changes may help but are unconfirmed. No QEMU or real-hardware test in this
seed. Image name stays `lcos-live-110-05`.

| Package | Version | SHA256 |
|---|---|---|
| xlibre-x11-common | 1:25.2.4~rc2-1+lcos1 | f804a2a84a389dd8f7be7b44fad607e1ea81b91e0d92d8fa9c087a7d9fcf99e2 |
| xlibre | 1:25.2.4~rc2-1+lcos1 | 0b8bf6a9696173cbbbc31e4106bdda20d2dcfe30b71f49dec40ecb2455e6b368 |
| xserver-xlibre-common | 2:25.2.4~rc2-1+lcos1 | 5d54b76884b3face606cdb62d05a5a77ba07d5f786a5f986b36d5185a59ea956 |
| xserver-xlibre-core | 2:25.2.4~rc2-1+lcos1 | e941c7029efbb476b4267e688170cf337276a62f0b355f5301d3d5a2a239dd79 |
| xserver-xlibre-input-all | 1:25.2.4~rc2-1+lcos1 | 758e5a77d0bed18ca6db19d8413cd9bcaa849a58a10bb5c6bf2a76a2e65fd68b |
| xserver-xlibre-video-all | 1:25.2.4~rc2-1+lcos1 | ea504b0fc60a09d5f978e82c3efebafb68302ecac5743203e96ef117cd8c6891 |
| xserver-xlibre | 1:25.2.4~rc2-1+lcos1 | f3930941553b03304c92d3a35afe21d294077ac5a693647f3053cb5e909c48a9 |

## Update: 25.2.4-1+lcos1 (2026-12-09, America/Chicago), final release

Built from **xlibre-xserver-25.2.4** (`2c8d442e113324e03f849ed8bc466157fe70aac2`), the
25.2.4 final tag. It replaces the 25.2.4~rc2-1+lcos1 test build. From rc2 to final there
are three commits: the VT is left on termination only under libseat
(`hw/xfree86/common/xf86Events.c`), modesetting no longer blocks on an already-drained DRM fd
(`modesetting/vblank.c`), and the version bump. No SDK header changed, so the ABI is unchanged
(input 26.0, video 28.0, extension 11.0, module dir `xlibre-25`) and the +lcos1 drivers stay.
The meson command is the same as for +lcos2, run in a fresh build chroot. `meson test` passed 11/11.
Packaging uses `packaging/xlibre/package-25.2.4.sh`. The file lists and Depends match rc2.
A TCG smoke test of 110-06 with these debs reached the XFCE desktop on modesetting with SingleDriver on.
Details are in `config/packages.chroot/SEED-xlibre-25.2.4-1+lcos1.txt`.

| Package | Version | SHA256 |
|---|---|---|
| xlibre-x11-common | 1:25.2.4-1+lcos1 | 1c828c0dbfe7e6ac9c0ec7377888ab1edb25aae44fbc6408fe59156a09e037d8 |
| xlibre | 1:25.2.4-1+lcos1 | c99f1142876f97bebad33b36b65dc03e86813c9b95629803d0e795ec63d19f65 |
| xserver-xlibre-common | 2:25.2.4-1+lcos1 | 4825377723fd6134c146b6e2b05ae8e87dbca1524462ec4e31316076cf1ec963 |
| xserver-xlibre-core | 2:25.2.4-1+lcos1 | c45ee79f612e7fcffc76050cb4f9f73d8d291497dc17051d342aaa661d3bab67 |
| xserver-xlibre-input-all | 1:25.2.4-1+lcos1 | 0f3df57a345a9e1d7052566e0cb79bb4d46c0c0cbebe7f0584004f81d6cfb255 |
| xserver-xlibre-video-all | 1:25.2.4-1+lcos1 | 0b997ee7561933b120180e4e3b071d6c363f76b25a81a4db9dae7b48195f08ec |
| xserver-xlibre | 1:25.2.4-1+lcos1 | b3796ac3b3fd4365bc7622b8e3f61b95045356f35b23780974b0b5c94237d28f |
