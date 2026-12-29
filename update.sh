#!/bin/bash
# (c) 2022 Orlando Chamberlain

set -euo pipefail

ARCH_VER=$(curl -s https://archlinux.org/packages/core/x86_64/linux/ | \
	grep "Arch Linux - linux" | \
	tr " " $'\n' | grep arch | cut -d- -f1)

VER=$ARCH_VER
OLD_VER=$(grep "^pkgver=" PKGBUILD | cut -d= -f2-)
OLD_PKGREL=$(grep "^pkgrel=" PKGBUILD | cut -d= -f2-)

# t2linux/linux-t2-patches main tracks whatever kernel series upstream is
# preparing for (e.g. 7.4), which is not always the series Arch currently
# ships (e.g. 7.3.x). Always resolve the patch commit whose `version` file
# targets the same major.minor series as VER; use main HEAD only when it
# itself matches.
PATCH_REPO=https://github.com/t2linux/linux-t2-patches.git
KERNEL_SERIES=$(echo "$VER" | cut -d. -f1-2)

resolve_patch_hash() {
	local tmp main_sha ver c
	tmp=$(mktemp -d)
	trap 'rm -rf "$tmp"' RETURN
	git clone -q --no-checkout "$PATCH_REPO" "$tmp"
	main_sha=$(git -C "$tmp" rev-parse HEAD)
	ver=$(git -C "$tmp" show "${main_sha}:version" 2>/dev/null || true)
	if echo "$ver" | grep -Eq "^KVER=${KERNEL_SERIES}([.-]|$)"; then
		echo "$main_sha"
		return
	fi
	while read -r c; do
		[ -n "$c" ] || continue
		ver=$(git -C "$tmp" show "${c}:version" 2>/dev/null || true)
		if echo "$ver" | grep -Eq "^KVER=${KERNEL_SERIES}([.-]|$)"; then
			echo "$c"
			return
		fi
	done < <(git -C "$tmp" log --format=%H "$main_sha" -- version)
	echo "ERROR: no commit in $PATCH_REPO targets kernel series $KERNEL_SERIES" >&2
	exit 1
}

T2_PATCH_HASH=$(resolve_patch_hash)
OLD_T2_PATCH_HASH=$(grep "^T2_PATCH_HASH=" PKGBUILD | cut -d= -f2-)
echo "T2 patches for kernel series $KERNEL_SERIES: $T2_PATCH_HASH"

if [ "$OLD_VER" == "$VER" ]; then
	if [ "$OLD_T2_PATCH_HASH" == "$T2_PATCH_HASH" ]; then
		echo "Up to date ($VER)."
		exit 0
	else
		echo "Kernel version unchanged, but T2 patches updated. Incrementing pkgrel."
		NEW_PKGREL=$((OLD_PKGREL + 1))
		sed -i "s/^T2_PATCH_HASH=.*/T2_PATCH_HASH=$T2_PATCH_HASH/" PKGBUILD
		sed -i "s/^pkgrel=.*/pkgrel=$NEW_PKGREL/" PKGBUILD
		updpkgsums
		touch do_pr
		exit 0
	fi
fi

curl -sf https://gitlab.archlinux.org/archlinux/packaging/packages/linux/-/raw/main/PKGBUILD > PKGBUILD.orig
curl -sf https://gitlab.archlinux.org/archlinux/packaging/packages/linux/-/raw/main/config.x86_64 > config.x86_64

sed -i "s/^T2_PATCH_HASH=.*/T2_PATCH_HASH=$T2_PATCH_HASH/" PKGBUILD
sed -i "s/^pkgrel=.*/pkgrel=1/" PKGBUILD
sed -i "s/^pkgver=.*/pkgver=$VER/" PKGBUILD

updpkgsums

touch do_pr
