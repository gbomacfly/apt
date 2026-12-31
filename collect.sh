#!/usr/bin/env bash
# Downloads the packages of the last releases: collect.sh FOLDER
# Older ones stay for a while, so that somebody can go back: apt install groovelint=0.21.0
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
keep=3
pool=$1/pool
mkdir -p "$pool"
while read -r repo _; do
    if [[ -z $repo || $repo == \#* ]]; then continue; fi
    name=${repo#*/}
    name=${name,,}
    gh api "repos/$repo/releases?per_page=30" --jq "
        [.[] | select((.draft or .prerelease) | not) | .assets | map(select(.name | endswith(\".deb\"))) | select(length > 0)]
        | .[:$keep][][] | [.name, .digest, .browser_download_url] | @tsv" >"$pool/list"
    if [[ ! -s $pool/list ]]; then echo "$repo has no packages" >&2; exit 1; fi
    while IFS=$'\t' read -r file digest url; do
        if [[ ! $file =~ ^[a-z0-9][A-Za-z0-9.+~_-]*\.deb$ ]]; then echo "strange name: $file" >&2; exit 1; fi
        # Debian has one name, armhf, for ARMv6 and ARMv7. The one for v6 runs on both.
        if [[ $file == *armv7* ]]; then continue; fi
        curl -fsSL --retry 3 -o "$pool/new" "$url"
        echo "${digest#sha256:}  $pool/new" | sha256sum -c --quiet
        if [[ $(dpkg-deb -f "$pool/new" Package) != "$name" ]]; then
            echo "$file of $repo is another package" >&2
            exit 1
        fi
        # apt-ftparchive needs the architecture at the end of the name
        to=$pool/${name}_$(dpkg-deb -f "$pool/new" Version)_$(dpkg-deb -f "$pool/new" Architecture).deb
        if [[ -e $to ]]; then echo "$repo has ${to##*/} twice" >&2; exit 1; fi
        mv "$pool/new" "$to"
        echo "${to##*/}"
    done <"$pool/list"
    rm "$pool/list"
    # what a release has announced has to be there
    if [[ -f $here/released/$name ]]; then
        wanted=$(<"$here/released/$name")
        newest=$(for f in "$pool/${name}_"*.deb; do dpkg-deb -f "$f" Version; done | sort -V | tail -n 1)
        if ! dpkg --compare-versions "$newest" ge "$wanted"; then
            echo "$name $wanted is missing, the newest is $newest" >&2
            exit 1
        fi
    fi
done <"$here/packages"
