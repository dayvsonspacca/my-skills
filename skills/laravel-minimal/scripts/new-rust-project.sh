#!/usr/bin/env bash
# Creates a minimal Laravel for Rust project that runs entirely in Docker (official rust image),
# with rustfmt, Clippy (pedantic) and cargo test configured.
#
# Usage: new-rust-project.sh <target-dir> [--rust X.Y] [--name crate-name]
#
#   <target-dir>  Must not exist, or be empty.
#   --rust        Rust version (image tag). Default: newest stable published as rust:1-slim-trixie.
#   --name        Cargo package name (also the release binary's name). Default: <dir-basename> slug.
#
# Host requirements: docker (with compose), just and git. Rust/Cargo on the host are not used.
# Does not touch git history; the caller decides about `git init` and the first commit.
set -euo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STUBS="$SKILL_DIR/assets/rust-stubs"
SKELETON_REPO="https://github.com/laravel/rust"

TARGET=""
RUST_VERSION=""
CRATE_NAME=""

usage() {
    echo "Usage: $0 <target-dir> [--rust X.Y] [--name crate-name]" >&2
    exit 2
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --rust) RUST_VERSION="$2"; shift 2 ;;
        --name) CRATE_NAME="$2"; shift 2 ;;
        -*) echo "Unknown option: $1" >&2; usage ;;
        *) TARGET="$1"; shift ;;
    esac
done

[[ -n "$TARGET" ]] || usage

if [[ -e "$TARGET" && -n "$(ls -A "$TARGET" 2>/dev/null)" ]]; then
    echo "Target '$TARGET' exists and is not empty. Refusing to overwrite." >&2
    exit 1
fi

for bin in docker just git; do
    command -v "$bin" >/dev/null || { echo "'$bin' not found in PATH." >&2; exit 1; }
done
docker compose version >/dev/null 2>&1 || { echo "'docker compose' is not available." >&2; exit 1; }

step() { printf '\n==> %s\n' "$*"; }

mkdir -p "$TARGET"
PROJECT="$(cd "$TARGET" && pwd)"
DIR_NAME="$(basename "$PROJECT")"
SLUG="$(echo "$DIR_NAME" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-+|-+$//g')"
CRATE_NAME="${CRATE_NAME:-$SLUG}"
if [[ ! "$CRATE_NAME" =~ ^[a-z][a-z0-9_-]*$ ]]; then
    echo "Invalid crate name '$CRATE_NAME': start with a letter, then lowercase letters, digits, '-' or '_'. Pass --name." >&2
    exit 2
fi

step "Downloading the Laravel for Rust skeleton ($SKELETON_REPO)"
git clone --quiet --depth 1 "$SKELETON_REPO" "$PROJECT"
rm -rf "$PROJECT/.git"
cd "$PROJECT"

# The framework requirement and the minimum Rust version come from the skeleton, so they
# follow upstream releases instead of being pinned in the stubs.
LARAVEL_REQ="$(sed -nE 's/^laravel-rust = \{ *version = "([^"]+)".*/\1/p' Cargo.toml)"
RUST_MIN="$(sed -nE 's/^rust-version = "([^"]+)"/\1/p' Cargo.toml)"
[[ -n "$LARAVEL_REQ" && -n "$RUST_MIN" ]] || {
    echo "Could not read the laravel-rust version or rust-version from the skeleton's Cargo.toml." >&2
    exit 1
}

if [[ -z "$RUST_VERSION" ]]; then
    step "Resolving the newest stable Rust published by the official image"
    RUST_VERSION="$(docker run --rm --pull always rust:1-slim-trixie rustc --version | sed -E 's/^rustc ([0-9]+\.[0-9]+).*/\1/')"
fi
if [[ "$(printf '%s\n%s\n' "$RUST_MIN" "$RUST_VERSION" | sort -V | head -1)" != "$RUST_MIN" ]]; then
    echo "Rust $RUST_VERSION is older than the $RUST_MIN the framework requires." >&2
    exit 1
fi
IMAGE="rust:$RUST_VERSION-slim-trixie"
docker manifest inspect "$IMAGE" >/dev/null 2>&1 || { echo "Image '$IMAGE' does not exist." >&2; exit 1; }
echo "Rust $RUST_VERSION ($IMAGE), laravel-rust $LARAVEL_REQ, crate '$CRATE_NAME'"

step "Removing boilerplate"
rm -rf \
    resources public package.json package-lock.json vite.config.ts tsconfig.json \
    src/app.rs src/lib.rs src/testing.rs src/config src/console src/events src/listeners src/http src/models src/routes \
    database/seeders tests \
    .agents/skills/inertia-frontend .cargo .github \
    Cargo.toml LICENSE.md README.md AGENTS.md CLAUDE.md .gitignore .env.example .env
rm -f database/migrations/*.rs
mkdir -p database/migrations database/schema
touch database/migrations/.gitkeep database/schema/.gitkeep

step "Copying stubs"
cp -R "$STUBS/." .
# Test-only key, committed in .env.testing; the real one is generated into .env by `just setup`.
TEST_APP_KEY="base64:$(head -c 32 /dev/urandom | base64)"
find . -type f \
    \( -name '*.md' -o -name '*.toml' -o -name '*.yaml' -o -name '*.yml' -o -name 'Dockerfile' -o -name '.env.example' -o -name '.env.testing' \) \
    -not -path './.agents/*' -print0 \
    | xargs -0 sed -i "s|__RUST_VERSION__|$RUST_VERSION|g; s|__RUST_MIN__|$RUST_MIN|g; s|__LARAVEL_REQ__|$LARAVEL_REQ|g; s|__CRATE_NAME__|$CRATE_NAME|g; s|__APP_NAME__|$DIR_NAME|g; s|__TEST_APP_KEY__|$TEST_APP_KEY|g"

step "Building the dev image and compiling (just setup)"
just setup

step "Formatting"
just fmt

step "just check"
just check

step "Done: $PROJECT"
