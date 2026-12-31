#!/usr/bin/env bash
# Tries build.sh with small packages and a key of its own: an update, going back, and an
# archive that somebody has changed.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
chmod 755 "$work"
port=39081
export GNUPGHOME=$work/key
mkdir -m 700 "$GNUPGHOME"
trap 'gpgconf --kill all; kill "${server:-}" 2>/dev/null || true; rm -rf "$work"' EXIT
new_key() {
    gpg --batch --quiet --pinentry-mode loopback --passphrase '' --quick-gen-key "$1" ed25519 sign never
    gpg --batch --armor --export "$1"
}
new_key test >"$work/test.asc"
new_key other >"$work/other.asc"
SIGNING_KEY=$(gpg --batch --armor --export-secret-keys test)
export SIGNING_KEY
package() {
    for arch in amd64 arm64; do
        root=$work/root
        rm -rf "$root"
        mkdir -p "$root/DEBIAN" "$root/usr/bin" "$work/site/pool"
        printf '#!/bin/sh\necho %s\n' "$1" >"$root/usr/bin/tryout"
        chmod 755 "$root" "$root/usr/bin/tryout"
        printf 'Package: tryout\nVersion: %s\nArchitecture: %s\nMaintainer: nobody <nobody@example.org>\nDescription: test\n' \
            "$1" "$arch" >"$root/DEBIAN/control"
        dpkg-deb --root-owner-group --build "$root" "$work/site/pool/tryout_$1_$arch.deb" >/dev/null
    done
}
package 1.9.0
bash "$here/build.sh" "$work/site" "$work/test.asc"
old=$(sha512sum "$work/site/dists/stable/main/binary-amd64/Packages.gz" | cut -d' ' -f1)
cp -r "$work/site" "$work/now"
python3 -m http.server -b 127.0.0.1 -d "$work/now" "$port" >/dev/null 2>&1 &
server=$!
sleep 1
package 1.10.0
PREVIOUS=http://127.0.0.1:$port bash "$here/build.sh" "$work/site" "$work/test.asc"
test -f "$work/site/dists/stable/main/binary-amd64/by-hash/SHA512/$old"
# the wrong key is noticed before anybody gets the archive
if bash "$here/build.sh" "$work/now" "$work/other.asc" 2>/dev/null; then echo "signed with another key" >&2; exit 1; fi
bash "$here/build.sh" "$work/now" "$work/test.asc"
docker run --rm --network host -v "$work:/work" "${1:-debian:13}" bash -c '
set -e
export DEBIAN_FRONTEND=noninteractive
rm -rf /etc/apt/sources.list /etc/apt/sources.list.d/*
mkdir -p /etc/apt/keyrings
cp /work/test.asc /etc/apt/keyrings/gbomacfly.asc
sed "s|^URIs:.*|URIs: http://127.0.0.1:'"$port"'|" /work/now/gbomacfly.sources >/etc/apt/sources.list.d/gbomacfly.sources
# without the old lists: within the same second, the web server says that nothing is new
update() { rm -rf /var/lib/apt/lists/*; apt-get update -q -o APT::Update::Error-Mode=any; }
update && apt-get install -y -q tryout
test "$(tryout)" = 1.9.0
cp -r /work/site/. /work/now/
update && apt-get upgrade -y -q
test "$(tryout)" = 1.10.0
apt-get install -y -q --allow-downgrades tryout=1.9.0
test "$(tryout)" = 1.9.0
sed -i "s/^Suite: stable/Suite: stable /; s/^Origin: gbomacfly/Origin: somebody/" /work/now/dists/stable/InRelease
if update; then echo "a changed archive was accepted"; exit 1; fi
cp /work/site/dists/stable/InRelease /work/now/dists/stable/
for f in /work/now/pool/*1.10.0*; do echo >>"$f"; done
if update && apt-get install -y -q tryout=1.10.0; then echo "a changed package was accepted"; exit 1; fi
test "$(tryout)" = 1.9.0
echo "all good"
'
