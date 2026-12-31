#!/usr/bin/env bash
# Installs everything from a finished archive in Debian and Ubuntu, without their own archives: check.sh FOLDER [IMAGE...]
set -euo pipefail
cd "$1"
shift
if [[ $# == 0 ]]; then set -- debian:11 debian:12 debian:13 ubuntu:22.04 ubuntu:24.04 ubuntu:26.04; fi
port=39080
python3 -m http.server -b 127.0.0.1 "$port" >/dev/null 2>&1 &
server=$!
logs=$(mktemp -d)
trap 'kill $server; rm -rf "$logs"' EXIT
names=$(sed -n 's/^Package: //p' dists/stable/main/binary-amd64/Packages | sort -u | tr '\n' ' ')
# shellcheck disable=SC2016 # the container fills this in
inside='
set -e
export DEBIAN_FRONTEND=noninteractive
mkdir -p /etc/apt/keyrings
cp /site/gbomacfly.asc /etc/apt/keyrings/
rm -rf /etc/apt/sources.list /etc/apt/sources.list.d/*
sed "s|^URIs:.*|URIs: http://127.0.0.1:$PORT|" /site/gbomacfly.sources >/etc/apt/sources.list.d/gbomacfly.sources
# warnings about signatures count as well
apt-get update -o APT::Update::Error-Mode=any 2>&1 | tee /tmp/update
if grep -E "^(W|E):" /tmp/update; then exit 1; fi
cd /tmp
for name in $NAMES; do
    # other packages that one needs are not there
    if ! apt-get install -y -q "$name"; then
        apt-get download -q "$name"
        dpkg --force-depends -i "$name"_*.deb
    fi
    "$name" --help >/dev/null
    dpkg-query -W "$name"
done
'
jobs=()
for image in "$@"; do
    docker run --rm --network host -v "$PWD:/site:ro" -e PORT=$port -e NAMES="$names" "$image" bash -c "$inside" \
        >"$logs/${image//[:\/]/-}" 2>&1 &
    jobs+=($!)
done
bad=0
for image in "$@"; do
    if wait "${jobs[0]}"; then echo "$image: good"; else
        bad=1
        echo "$image: does not work"
        cat "$logs/${image//[:\/]/-}"
    fi
    jobs=("${jobs[@]:1}")
done
exit $bad
