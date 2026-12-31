#!/usr/bin/env bash
# Once, on the computer of the maintainer: creates the repository on GitHub, the key that signs
# the archive, and the keys with which the projects announce their releases. Can be run again.
set -euo pipefail
cd "$(dirname "$0")"
repo=gbomacfly/apt
backup=$HOME/apt-signing-key.asc
gh auth status >/dev/null
if ! command -v gpg >/dev/null; then brew install gnupg; fi
if [[ -d github ]]; then mv github .github; fi
if [[ ! -d .git ]]; then git init -q -b main; fi
if ! gh repo view "$repo" >/dev/null 2>&1; then
    gh repo create "$repo" --public --description "WatchYourLAN, groovelint and rbtop for Debian and Ubuntu" \
        --homepage https://gbomacfly.github.io/apt/
fi
if ! git remote get-url origin >/dev/null 2>&1; then git remote add origin "https://github.com/$repo.git"; fi

# not in the folder for temporary files of macOS: its path is too long for gpg
work=$(mktemp -d /tmp/apt.XXXXXX)
export GNUPGHOME=$work
trap 'gpgconf --kill all; rm -rf "$work"' EXIT
if [[ ! -f gbomacfly.asc ]]; then
    gpg --batch --quiet --pinentry-mode loopback --passphrase '' \
        --quick-gen-key "gbomacfly apt archive" ed25519 sign never
    (umask 077 && gpg --batch --armor --export-secret-keys >"$backup")
    gh secret set SIGNING_KEY --repo "$repo" <"$backup"
    gpg --batch --armor --export >gbomacfly.asc
fi
while read -r from; do
    secrets=$(gh secret list --repo "$from" </dev/null)
    if grep -q '^APT_KEY' <<<"$secrets"; then continue; fi
    key=$work/${from#*/}
    ssh-keygen -q -t ed25519 -N '' -C "releases of $from" -f "$key" </dev/null
    gh repo deploy-key add "$key.pub" --repo "$repo" --allow-write --title "releases of $from" </dev/null
    gh secret set APT_KEY --repo "$from" <"$key"
done < <(grep '^[^#]' packages)

git add -A
if ! git diff --cached --quiet; then git commit -q -m "Archive for Debian and Ubuntu"; fi
git push -q -u origin main
if ! gh api "repos/$repo/pages" >/dev/null 2>&1; then
    gh api -X POST "repos/$repo/pages" -f build_type=workflow >/dev/null
fi
echo "The first archive is being made, this takes some minutes."
until id=$(gh run list --repo "$repo" --workflow apt.yml --commit "$(git rev-parse HEAD)" -L1 --json databaseId -q '.[0].databaseId') && [[ -n $id ]]; do sleep 3; done
result=0
gh run watch "$id" --repo "$repo" --exit-status || result=$?
if [[ -f $backup ]]; then
    echo
    echo "Keep $backup in your password manager, then delete the file."
    echo "Without this key, everybody would have to add a new one one day."
fi
exit $result
