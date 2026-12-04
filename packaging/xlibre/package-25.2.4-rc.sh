#!/bin/bash
# Repackage XLibre 25.2.4-rc2 into the LCOS deb layout, using the 25.1.11-1+lcos3 debs as templates.
set -euo pipefail
W=/workspace/xlibre-2524-rc
C=/tmp/excalibur-xlibre-2524
D=$C/dest
OLDV=25.1.11-1+lcos3
NEWV=25.2.4~rc2-1+lcos1
TAG=xlibre-xserver-25.2.4-rc2
COMMIT=28232edb71bdb3a0ab814d57a3be3b0f8f9b1a51
OUT=$W/debs; NEW=$W/new
rm -rf "$NEW" "$OUT"; mkdir -p "$NEW" "$OUT"
export SOURCE_DATE_EPOCH=$(git -C /tmp/xlibre-2524-src log -1 --format=%ct)
DATE_R=$(date -R)
for o in $W/old/*_${OLDV}_*; do
  b=$(basename $o); n=${b/$OLDV/$NEWV}; cp -a "$o" "$NEW/$n"
  sed -i "s/25\.1\.11-1+lcos3/$NEWV/g" "$NEW/$n/DEBIAN/control"
done
core=$NEW/xserver-xlibre-core_${NEWV}_amd64
common=$NEW/xserver-xlibre-common_${NEWV}_all
# core payload
rm -rf $core/usr/bin $core/usr/lib/xorg/modules $core/usr/share/X11/xorg.conf.d $core/usr/share/man
mkdir -p $core/usr/bin $core/usr/lib/xorg $core/usr/share/X11 $core/usr/share/man/{man1,man4,man5}
cp -a $D/usr/bin/Xorg $D/usr/bin/gtf $core/usr/bin/; ln -s Xorg $core/usr/bin/X
cp -a $D/usr/lib/xorg/modules $core/usr/lib/xorg/
cp -a $D/usr/share/X11/xorg.conf.d $core/usr/share/X11/
for m in man1/Xorg.1 man1/gtf.1 man4/exa.4 man4/fbdevhw.4 man4/inputtestdrv.4 man4/modesetting.4 man5/xorg.conf.5 man5/xorg.conf.d.5; do
  gzip -9nc $D/usr/share/man/$m > $core/usr/share/man/$m.gz; done
strip --strip-unneeded --remove-section=.comment --remove-section=.note $core/usr/bin/Xorg $core/usr/bin/gtf
find $core/usr/lib/xorg/modules -name '*.so' -exec strip --strip-unneeded --remove-section=.comment --remove-section=.note {} +
# libdrm floor from dpkg-shlibdeps on the 25.2 build
sed -i 's/libdrm2 (>= 2.4.89)/libdrm2 (>= 2.4.116)/' $core/DEBIAN/control
# description: source note
python3 - "$core/DEBIAN/control" "$TAG" "$COMMIT" <<'PY'
import sys,re
p,tag,c=sys.argv[1:]
s=open(p).read()
s=re.sub(r" This package is built from the XLibre xserver module tag\n(?: .*\n)*$",
 f" This package is built from the XLibre xserver release candidate tag\n {tag} ({c}).\n Pre-release: test build for LCOS 1.1 only. SingleDriver is upstream\n in this tag, so no LCOS patches are applied.\n", s)
open(p,"w").write(s)
PY
# common payload
cp -a $D/usr/lib/xorg/protocol.txt $common/usr/lib/xorg/protocol.txt
gzip -9nc $D/usr/share/man/man1/Xserver.1 > $common/usr/share/man/man1/Xserver.1.gz
# changelog stanzas
for pkgdir in $core $common; do
  pkg=$(sed -n 's/^Package: //p' $pkgdir/DEBIAN/control); cl=$pkgdir/usr/share/doc/$pkg/changelog.gz
  { printf '%s (2:%s) unstable; urgency=medium\n\n' xlibre-server "$NEWV"
    printf '  * LCOS 1.1 test build of XLibre %s (%s).\n' "$TAG" "$COMMIT"
    printf '  * Drop the SingleDriver cherry-picks 54a4b5f67 and 7d7a6c513: both are\n    upstream in 25.2.4-rc2.\n'
    printf '  * Pre-release. To be rebuilt from the 25.2.4 final tag.\n\n'
    printf ' -- LCOS <lcos@lunduke.com>  %s\n\n' "$DATE_R"
    zcat $cl; } | gzip -9n > $cl.new; mv $cl.new $cl
done
for d in $NEW/*; do
  sz=$(du -sk --exclude=DEBIAN $d | cut -f1); sed -i "s/^Installed-Size: .*/Installed-Size: $sz/" $d/DEBIAN/control
  (cd $d && find . -path ./DEBIAN -prune -o -type f -printf '%P\0' | sort -z | xargs -0 md5sum > DEBIAN/md5sums)
  sudo chown -R root:root $d
  sudo dpkg-deb --root-owner-group -Zxz --build $d $OUT/ >/dev/null
  sudo chown -R box:box $d
done
sudo chown box:box $OUT/*.deb
cd $OUT && sha256sum *.deb > SHA256SUMS && cat SHA256SUMS
