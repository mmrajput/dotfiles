#!/bin/bash
# Sourced by dev-shell.sh and dev-rebuild.sh.
# Exports REPOS_DIR: the host folder with your cloned repos, mounted at /workspaces.
# Asked once per machine and saved outside the repo, so no local path is ever committed.

REPOS_CONFIG="$HOME/.config/dotfiles/repos-dir"

# Prints the cleaned path, or explains the problem and fails
check_repos_dir() {
    local dir="$1"
    # shellcheck disable=SC2088  # a typed "~/" arrives as literal text
    [[ "$dir" != "~/"* ]] || dir="$HOME/${dir#\~/}"
    [ "$dir" = / ] || dir="${dir%/}"
    case "$dir" in
        [A-Za-z]:*) echo "❌ Use the WSL path, for example /mnt/d/repos instead of a D: path" >&2; return 1 ;;
        *,*)        echo "❌ The path must not contain a comma" >&2; return 1 ;;
        /*)         ;;
        *)          echo "❌ Enter a full path, starting with / or ~/" >&2; return 1 ;;
    esac
    if [ "$dir" = / ] || [ "$dir" = "$HOME" ]; then
        echo "❌ Choose a folder for repos, not / or your whole home folder" >&2; return 1
    fi
    echo "$dir"
}

save_repos_dir() {
    mkdir -p "$1" "$(dirname "$REPOS_CONFIG")" || return 1
    printf '%s\n' "$1" > "$REPOS_CONFIG"
    echo "✅ Repos folder: $1 (saved in $REPOS_CONFIG)"
}

load_repos_dir() {
    local answer dir
    if [ ! -s "$REPOS_CONFIG" ]; then
        if [ ! -t 0 ] && [ -z "${REPOS_DIR_PROMPT:-}" ]; then
            echo "❌ No repos folder set. Run: bash ~/dotfiles/scripts/dev-shell.sh --repos <folder>" >&2
            return 1
        fi
        echo "First start on this machine: which folder holds your cloned repos?"
        echo "It is created if missing and appears as /workspaces in the container."
        while true; do
            read -r -p "Repos folder [$HOME/repos]: " answer || return 1
            dir=$(check_repos_dir "${answer:-$HOME/repos}") && break
        done
        save_repos_dir "$dir" || return 1
    fi
    REPOS_DIR=$(<"$REPOS_CONFIG")
    if [ ! -d "$REPOS_DIR" ]; then
        echo "❌ Repos folder not found: $REPOS_DIR" >&2
        echo "   Is the drive mounted? To choose another folder: dcs --repos <folder>" >&2
        return 1
    fi
    export REPOS_DIR
}
