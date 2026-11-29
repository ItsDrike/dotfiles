#!/usr/bin/env bash
set -euo pipefail

identity_dir="$HOME/.config/git/identities"

if ! git rev-parse --git-dir >/dev/null 2>&1; then
    printf '%s\n' "Not inside a Git repository." >&2
    exit 1
fi

shopt -s nullglob
identities=()
for file in "$identity_dir"/[^_]*.gitconfig; do
    [[ -f "$file" ]] && identities+=("$file")
done
if (( ${#identities} == 0 )); then
    printf '%s\n' "No identity files found in $identity_dir." >&2
    exit 1
fi

selected=$(printf '%s\n' "${identities[@]}" |
    fzf --prompt="Git identity: " --with-nth=-1 --delimiter=/) || exit $?

# Replace identity includes created by this script, preserving other includes.
mapfile -t includes < <(git config --local --get-all include.path)
for existing in "${includes[@]}"; do
    if [[ "$existing" == "$identity_dir"/[^_/]*.gitconfig ]]; then
        git config --local --fixed-value --unset-all include.path "$existing" || exit $?
    fi
done

git config --local --add include.path "$selected" || exit $?
printf 'Selected: %s\n' "${selected##*/}"
git var GIT_AUTHOR_IDENT
