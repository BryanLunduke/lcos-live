#!/bin/bash
# Refuse to restage a (package, version) that lcos-beta already published
# with different bytes. Same bytes are allowed. A version that is not in
# the index is allowed. If the index cannot be fetched, warn and exit 0
# so an offline bake still works; the staging script in lcosrepo1
# (tools/stage-lcos-beta.sh, not in this repository) should treat a
# missing index as a failure when it is about to replace pool-beta.
#
# Usage: packaging/check-beta-deb-reuse.sh deb [deb...]
# Optional: LCOS_BETA_PACKAGES=/path/to/Packages (uncompressed) skips the fetch.
set -euo pipefail

if [ "$#" -lt 1 ]; then
	echo "usage: check-beta-deb-reuse.sh deb [deb...]" >&2
	exit 2
fi

index=""
cleanup() { [ -n "$index" ] && [ -f "$index" ] && rm -f "$index"; }
if [ -n "${LCOS_BETA_PACKAGES:-}" ]; then
	index=$LCOS_BETA_PACKAGES
	cleanup() { :; }
else
	index=$(mktemp)
	url="https://lcos.lunduke.com/apt/dists/lcos-beta/main/binary-all/Packages.gz"
	if ! curl -fsSL --max-time 30 "$url" | gzip -dc > "$index"; then
		echo "check-beta-deb-reuse: could not read $url; not checking for republished bytes" >&2
		rm -f "$index"
		exit 0
	fi
	amd=$(mktemp)
	if curl -fsSL --max-time 30 "https://lcos.lunduke.com/apt/dists/lcos-beta/main/binary-amd64/Packages.gz" | gzip -dc > "$amd"; then
		cat "$amd" >> "$index"
	fi
	rm -f "$amd"
fi
trap cleanup EXIT

fail=0
for deb in "$@"; do
	[ -f "$deb" ] || { echo "check-beta-deb-reuse: not a file: $deb" >&2; exit 2; }
	name=$(dpkg-deb -f "$deb" Package)
	ver=$(dpkg-deb -f "$deb" Version)
	sha=$(sha256sum "$deb" | awk '{print $1}')
	# Walk stanzas. A stanza ends at a blank line.
	published=""
	p="" v="" s=""
	while IFS= read -r line || [ -n "$line" ]; do
		case "$line" in
			"")
				if [ "$p" = "$name" ] && [ "$v" = "$ver" ]; then
					published=$s
				fi
				p="" v="" s=""
				;;
			Package:\ *) p=${line#Package: } ;;
			Version:\ *) v=${line#Version: } ;;
			SHA256:\ *) s=${line#SHA256: } ;;
		esac
	done < "$index"
	if [ "$p" = "$name" ] && [ "$v" = "$ver" ]; then
		published=$s
	fi
	if [ -z "$published" ]; then
		echo "check-beta-deb-reuse: $name $ver is not in lcos-beta ($sha)"
		continue
	fi
	if [ "$published" = "$sha" ]; then
		echo "check-beta-deb-reuse: $name $ver matches published bytes"
		continue
	fi
	echo "check-beta-deb-reuse: $name $ver already published with sha256 $published, this deb is $sha" >&2
	fail=1
done

exit "$fail"
