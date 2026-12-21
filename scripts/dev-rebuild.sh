#!/bin/bash
# Safe rebuild of the DevContainer. Run on the WSL host, never inside the container.
# Usage: dev-rebuild.sh [--fresh]
#   --fresh   allow a first build when there is no container and no saved Claude state
#
# Order matters: the old container is removed only after the new image has built,
# the Claude Code state is on the host, a backup is readable and a snapshot exists.

set -euo pipefail

DEVCONTAINER_ROOT="${DEVCONTAINER_ROOT:-$HOME/dotfiles}"
STATE_DIR="$HOME/.claude-devcontainer"      # must match the mount in devcontainer.json
BACKUP_DIR="$HOME/.claude-backups"
export USER="${USER:-$(id -un)}"            # devcontainer.json names the container user after it
SNAPSHOT_IMAGE="devcontainer-rollback:latest"
KEEP_BACKUPS=10

die() { echo "❌ $*" >&2; exit 1; }
count_sessions() { find "$STATE_DIR" -path '*/projects/*' -name '*.jsonl' | wc -l; }
count_memory() { find "$STATE_DIR" -path '*/projects/*/memory/*' -type f | wc -l; }

[ ! -f /.dockerenv ] || die "Run this in a WSL terminal, not inside the container."
command -v devcontainer >/dev/null || die "devcontainer CLI not found: npm install -g @devcontainers/cli"
docker info >/dev/null 2>&1 || die "Docker is not running."
FRESH=no
[ "${1:-}" != "--fresh" ] || FRESH=yes

# shellcheck source=scripts/repos-dir.sh
source "$(dirname "${BASH_SOURCE[0]}")/repos-dir.sh"
load_repos_dir

umask 077
mkdir -p "$STATE_DIR" "$BACKUP_DIR"

OLD="${DEV_CONTAINER:-$(docker ps -aq --filter "label=devcontainer.local_folder=$DEVCONTAINER_ROOT" | head -1)}"
if [ -z "$OLD" ] && [ -z "$(ls -A "$STATE_DIR")" ] && [ "$FRESH" = no ]; then
    docker ps -a --format '  {{.Names}}  ({{.Image}}, {{.Status}})' >&2
    die "No container found for $DEVCONTAINER_ROOT and no saved Claude state.
   If one listed above is yours: DEV_CONTAINER=<name> $0
   If this is a new machine:     $0 --fresh"
fi

echo "🔨 1/5 Building the new image (the old container is untouched)..."
devcontainer build --workspace-folder "$DEVCONTAINER_ROOT"

if [ -n "$OLD" ]; then
    # Checked after the build, right before the state is copied
    PROCESSES=$(docker top "$OLD" -eo pid,args 2>/dev/null || true)   # empty if stopped
    if grep -Eq '(^|[ /])claude( |$)' <<<"$PROCESSES"; then
        die "Claude Code is still running in the container. Exit it, then run this again."
    fi

    echo "💾 2/5 Checking Claude Code state..."
    # The old container may have been built with a different user name than the new one
    OLD_USER=$(docker inspect -f '{{.Config.User}}' "$OLD")
    CLAUDE_HOME="/home/${OLD_USER:-$USER}/.claude"
    OLD_ID=$(docker inspect -f '{{.Id}}' "$OLD")
    MOUNTS=$(docker inspect -f '{{range .Mounts}}{{println .Destination}}{{end}}' "$OLD")
    if grep -qx "$CLAUDE_HOME" <<<"$MOUNTS"; then
        echo "   Already stored on the host."
    else
        # An earlier run copied this same container but stopped before replacing it: copy again
        if [ "$(cat "$STATE_DIR/.migrated-from" 2>/dev/null)" = "$OLD_ID" ]; then
            mv "$STATE_DIR" "$BACKUP_DIR/unfinished-$(date +%Y%m%d-%H%M%S)"
            mkdir -p "$STATE_DIR"
        fi
        [ -z "$(ls -A "$STATE_DIR")" ] || die "The container keeps its own Claude state, but $STATE_DIR is not empty.
   Move one of them away first, so nothing is overwritten."
        TMP_STATE=$(mktemp -d "$HOME/.claude-migrate.XXXXXX")
        if ! CP_ERROR=$(docker cp "$OLD:$CLAUDE_HOME/." "$TMP_STATE/" 2>&1); then
            # Only "the directory does not exist" is safe to skip, any other error stops here
            grep -qiE 'could not find the file|no such file' <<<"$CP_ERROR" \
                || die "Could not copy $CLAUDE_HOME out of the container. Nothing was removed.
   $CP_ERROR"
            echo "   No Claude state in this container, nothing to move."
        fi
        docker cp "$OLD:$CLAUDE_HOME.json" "$TMP_STATE/.claude.json" 2>/dev/null \
            || echo "   No .claude.json found, continuing."
        echo "$OLD_ID" > "$TMP_STATE/.migrated-from"
        chmod 700 "$TMP_STATE"      # docker cp applies the source directory's mode
        rmdir "$STATE_DIR"
        mv "$TMP_STATE" "$STATE_DIR"
        echo "   Saved to $STATE_DIR: $(count_sessions) transcripts."
    fi
fi

SESSIONS=$(count_sessions)
echo "🗄️  3/5 Backing up $SESSIONS transcripts and $(count_memory) memory files..."
BACKUP="$BACKUP_DIR/claude-$(date +%Y%m%d-%H%M%S).tar.gz"
tar -czf "$BACKUP" -C "$STATE_DIR" .
tar -tzf "$BACKUP" >/dev/null || die "Backup is not readable. Nothing was removed."
find "$BACKUP_DIR" -name 'claude-*.tar.gz' | sort -r | tail -n +$((KEEP_BACKUPS + 1)) | xargs -r rm --

if [ -n "$OLD" ]; then
    echo "📸 4/5 Saving the old container as $SNAPSHOT_IMAGE..."
    docker commit "$OLD" "$SNAPSHOT_IMAGE" >/dev/null
else
    echo "📸 4/5 No old container to save."
fi

echo "🚀 5/5 Replacing the container..."
devcontainer up --workspace-folder "$DEVCONTAINER_ROOT" --remove-existing-container

VISIBLE=$(devcontainer exec --workspace-folder "$DEVCONTAINER_ROOT" \
    bash -c 'find "$CLAUDE_CONFIG_DIR/projects" -name "*.jsonl" 2>/dev/null | wc -l' | tr -dc '0-9')
[ "${VISIBLE:-0}" -ge "$SESSIONS" ] \
    || die "New container sees ${VISIBLE:-0} of $SESSIONS transcripts. Backup: $BACKUP"

echo "✅ Rebuilt. $VISIBLE transcripts visible. Backup: $BACKUP"
