#!/usr/bin/env bash
# Creates a Laravel for Rust project with the official CLI (`laravel new --rust`, run in Docker),
# removes the boilerplate files and adds Docker, just, CI and env files. It stops before
# compiling: the agent then adjusts the framework code that referenced the removed files
# (see SKILL.md) and runs `just setup && just fmt && just check`.
#
# Usage: new-rust-project.sh <target-dir> [--rust X.Y] [--name crate-name]
#
#   <target-dir>  Must not exist, or be empty.
#   --rust        Rust version (image tag). Default: newest stable published as rust:1-slim-trixie.
#   --name        Cargo package name (also the release binary's name). Default: <dir-basename> slug.
#
# Host requirements: docker (with compose), just, git and curl. Rust/Cargo on the host are not used.
# Does not touch git history; the caller decides about `git init` and the first commit.
set -euo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STUBS="$SKILL_DIR/assets/rust-stubs"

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

for bin in docker just git curl; do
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

if [[ -z "$RUST_VERSION" ]]; then
    step "Resolving the newest stable Rust published by the official image"
    RUST_VERSION="$(docker run --rm --pull always rust:1-slim-trixie rustc --version | sed -E 's/^rustc ([0-9]+\.[0-9]+).*/\1/')"
fi
IMAGE="rust:$RUST_VERSION-slim-trixie"
docker manifest inspect "$IMAGE" >/dev/null 2>&1 || { echo "Image '$IMAGE' does not exist." >&2; exit 1; }

step "Building the Laravel CLI image (Rust $RUST_VERSION, Node.js LTS)"
CLI_VERSION="$(curl -fsSL https://laravel.com/install.sh | sed -nE 's/^APP_VERSION="([^"]+)"/\1/p')"
[[ -n "$CLI_VERSION" ]] || { echo "Could not read the Laravel CLI version from laravel.com/install.sh." >&2; exit 1; }
CLI_IMAGE="laravel-rust-cli:$RUST_VERSION"
docker build --quiet \
    --build-arg RUST_VERSION="$RUST_VERSION" \
    --build-arg LARAVEL_CLI_VERSION="$CLI_VERSION" \
    --build-arg USER_ID="$(id -u)" --build-arg GROUP_ID="$(id -g)" \
    -t "$CLI_IMAGE" -f "$SKILL_DIR/assets/laravel-cli.Dockerfile" "$SKILL_DIR/assets" >/dev/null

step "Creating the application with the official CLI (laravel new --rust, CLI $CLI_VERSION)"
# Generated in a staging directory under the crate name, so the package is named right,
# then moved into the target directory (which may already exist, empty).
STAGING="$(mktemp -d)"
trap 'rm -rf "$STAGING"' EXIT
docker run --rm \
    -v "$STAGING":/work \
    -v laravel-rust-cargo:/home/dev/.cargo \
    "$CLI_IMAGE" laravel new --rust "$CRATE_NAME" </dev/null
# Install and build artifacts of the starter app are not part of the project.
rm -rf "$STAGING/$CRATE_NAME/node_modules" "$STAGING/$CRATE_NAME/target"
shopt -s dotglob
mv "$STAGING/$CRATE_NAME"/* "$PROJECT"/
shopt -u dotglob
cd "$PROJECT"

RUST_MIN="$(sed -nE 's/^rust-version = "([^"]+)"/\1/p' Cargo.toml)"
[[ -n "$RUST_MIN" ]] || { echo "Could not read rust-version from the generated Cargo.toml." >&2; exit 1; }
if [[ "$(printf '%s\n%s\n' "$RUST_MIN" "$RUST_VERSION" | sort -V | head -1)" != "$RUST_MIN" ]]; then
    echo "Rust $RUST_VERSION is older than the $RUST_MIN the framework requires." >&2
    exit 1
fi
echo "Rust $RUST_VERSION ($IMAGE), rust-version $RUST_MIN, crate '$CRATE_NAME'"

step "Removing boilerplate files"
# Whole files only: frontend, docs, example code and the default migrations. The code that
# references them (src/app.rs, src/lib.rs, src/routes/, src/testing.rs, Cargo.toml) is adjusted
# afterwards by reading it (see SKILL.md), so nothing here depends on its exact contents.
rm -rf \
    resources public package.json package-lock.json vite.config.ts tsconfig.json \
    src/config src/console src/events src/listeners src/http src/models src/routes/channels.rs \
    database/seeders tests \
    .agents/skills/inertia-frontend .cargo .github \
    LICENSE.md README.md AGENTS.md CLAUDE.md .gitignore .env.example .env
rm -f database/migrations/*.rs
mkdir -p database/migrations database/schema tests
touch database/migrations/.gitkeep database/schema/.gitkeep

step "Copying Docker, just, CI and env files"
cp -R "$STUBS/." .
# Test-only key, committed in .env.testing; the real one is generated into .env by `just setup`.
TEST_APP_KEY="base64:$(head -c 32 /dev/urandom | base64)"
find . -type f \
    \( -name '*.md' -o -name '*.yaml' -o -name '*.yml' -o -name 'Dockerfile' -o -name '.env.example' -o -name '.env.testing' \) \
    -not -path './.agents/*' -print0 \
    | xargs -0 sed -i "s|__RUST_VERSION__|$RUST_VERSION|g; s|__CRATE_NAME__|$CRATE_NAME|g; s|__APP_NAME__|$DIR_NAME|g; s|__TEST_APP_KEY__|$TEST_APP_KEY|g"

step "Files ready: $PROJECT"
cat <<'NEXT'
The code still references what was removed, so it does not compile yet. Next (SKILL.md, step 2.1):
adjust Cargo.toml, src/app.rs, src/lib.rs, src/routes/, src/testing.rs and add tests/health.rs,
then run: just setup && just fmt && just check
NEXT
