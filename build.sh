#!/usr/bin/env bash
# Makes an archive for apt out of the packages in FOLDER/pool: build.sh FOLDER PUBLIC-KEY
# SIGNING_KEY is the private key. PREVIOUS is the address of the archive as it is now.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
public=$(realpath "$2")
cd "$1"
dist=dists/stable
rm -rf dists
archs=$(for f in pool/*.deb; do dpkg-deb -f "$f" Architecture; done | sort -u | tr '\n' ' ')
archs=${archs% }
for arch in $archs; do
    dir=$dist/main/binary-$arch
    mkdir -p "$dir"
    apt-ftparchive --arch "$arch" packages pool >"$dir/Packages"
    if [[ ! -s $dir/Packages ]]; then echo "no packages for $arch" >&2; exit 1; fi
    gzip -9nk "$dir/Packages"
done

# For software centers such as KDE Discover and GNOME Software: packages that have a metainfo
# file, with description, pictures and an icon from icons/
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
names=$(for f in pool/*.deb; do dpkg-deb -f "$f" Package; done | sort -u)
infos=()
for name in $names; do
    if [[ ! -d $here/icons/$name ]]; then continue; fi
    newest=$(printf '%s\n' "pool/${name}_"*_amd64.deb | sort -V | tail -n 1)
    dpkg-deb -x "$newest" "$work/$name"
    infos+=("$work/$name"/usr/share/metainfo/*.metainfo.xml)
    for size in 48x48 64x64 128x128; do
        mkdir -p "$work/$size"
        cp "$here/icons/$name/$size.png" "$work/$size/${name}_$name.png"
    done
done
if [[ ${#infos[@]} != 0 ]]; then
    dep11=$dist/main/dep11
    mkdir -p "$dep11"
    python3 "$here/appstream-catalog.py" "$work/catalog.yml" "${infos[@]}"
    for arch in $archs; do cp "$work/catalog.yml" "$dep11/Components-$arch.yml"; done
    for size in 48x48 64x64 128x128; do
        # without a folder in the names, as the software centers expect it
        (cd "$work/$size" && tar --owner=0 --group=0 --numeric-owner --mode=u=rw,go=r -cf - -- *.png) >"$dep11/icons-$size.tar"
    done
    gzip -9nk "$dep11"/*
fi

field() { printf 'APT::FTPArchive::Release::%s=%s' "$1" "$2"; }
release=$(apt-ftparchive -o APT::FTPArchive::MD5=false -o APT::FTPArchive::SHA1=false \
    -o "$(field Origin gbomacfly)" -o "$(field Label gbomacfly)" \
    -o "$(field Suite stable)" -o "$(field Codename stable)" \
    -o "$(field Architectures "$archs")" -o "$(field Components main)" \
    -o "$(field Acquire-By-Hash yes)" release "$dist")
printf '%s\n' "$release" >"$dist/Release"

# Web servers and proxies keep files for some minutes. Under its hash, a list always fits the
# Release file that names it, whichever of the two is newer; so the last ones stay as well.
for file in "$dist"/main/binary-*/Packages* "$dist"/main/dep11/*.*; do
    if [[ ! -f $file ]]; then continue; fi
    for sum in 256 512; do
        by=$(dirname "$file")/by-hash/SHA$sum
        mkdir -p "$by"
        cp "$file" "$by/$("sha${sum}sum" "$file" | cut -d' ' -f1)"
    done
done
if [[ -n ${PREVIOUS:-} ]] && old=$(curl -fsSL "$PREVIOUS/$dist/InRelease"); then
    awk '/^SHA/ { sum = substr($1, 1, 6); next } /^ [0-9a-f]+ / && $3 ~ /^main\// { print sum, $1, $3 }' <<<"$old" |
        while read -r sum hash file; do
            by=$dist/$(dirname "$file")/by-hash/$sum
            if [[ ! $file =~ ^main/(binary-[a-z0-9]+/Packages|dep11/[A-Za-z0-9-]+\.(yml|tar))(\.gz)?$ || ! -d $by || -e $by/$hash ]]; then continue; fi
            if curl -fsSL -o "$by/new" "$PREVIOUS/$by/$hash" && [[ $("${sum,,}sum" "$by/new" | cut -d' ' -f1) == "$hash" ]]; then
                mv "$by/new" "$by/$hash"
            else
                rm -f "$by/new"
            fi
        done
fi

GNUPGHOME=$(mktemp -d)
export GNUPGHOME
trap 'gpgconf --kill all; rm -rf "$GNUPGHOME" "$work"' EXIT
gpg --batch --quiet --import <<<"$SIGNING_KEY"
gpg --batch --quiet --digest-algo SHA512 --armor --detach-sign -o "$dist/Release.gpg" "$dist/Release"
gpg --batch --quiet --digest-algo SHA512 --clearsign -o "$dist/InRelease" "$dist/Release"
# with the key that people have, not with the one just used
gpg --batch --quiet --dearmor <"$public" >"$GNUPGHOME/public.gpg"
gpgv --quiet --keyring "$GNUPGHOME/public.gpg" "$dist/InRelease" >/dev/null
gpgv --quiet --keyring "$GNUPGHOME/public.gpg" "$dist/Release.gpg" "$dist/Release"
cp "$public" gbomacfly.asc
cp "$here/gbomacfly.sources" "$here/index.html" .
