# AGENTS.md

[Laravel for Rust](https://laravel.com/rust/docs) application (`laravel-rust` crate, pre-1.0), built with the `rust:__RUST_VERSION__-slim-trixie` image.

## Running things

Everything runs in Docker through [`just`](https://just.systems). Don't use the host's `cargo` or the `laravel` CLI: the host toolchain may differ from the project's.

- `just` lists every recipe
- `just laravel <args>` runs an app command (`cargo run -- <args>`), e.g. `just laravel make:migration create_posts_table`, `just laravel migrate`, `just laravel route:list`, `just laravel list`
- `just cargo <args>`, `just test [filter]`, `just shell`
- `just up` / `just down` serve the app at http://localhost:8000 (`APP_PORT` in `.env`); `just restart` recompiles after code changes

## Framework docs

Never guess Laravel for Rust APIs from Laravel PHP or other Rust frameworks. The crate ships Markdown guides for the exact installed version; read them with `just docs <guide>` (`just docs` alone prints the table of contents). Where the skills under `.agents/skills/` say to locate the docs with `docs-path.sh`, use `just docs` instead: the crate lives in the container's cargo volume, not on the host.

Load the relevant skill under `.agents/skills/` when working in its area: `writing-laravel-rust-apps`, `database-and-models`, `validation-and-input`, `auth-and-authorization`, `queues-and-workflows`, `testing-laravel-rust-apps`.

## Before finishing a task

Run `just check`. It runs `cargo fmt --check`, Clippy and `cargo test`, the same as CI, and it must pass. `just fmt` formats.

## Conventions

- Clippy runs with the `pedantic` group and `-D warnings`; `unsafe_code` is forbidden. Fix the code instead of adding `#[allow(...)]` or relaxing `[lints]` in `Cargo.toml`; ask first if there's truly no way around it.
- Don't hand-format; run `just fmt`.
- The library crate is always `app` (imports start with `app::`).
- Tests are `#[laravel::test]` functions in `tests/`, built on `src/testing.rs`. Test settings live in `.env.testing` (versioned), which tests read instead of `.env`; change test config there. For a single test, use `with_env` (see `just docs testing`).
- `laravel-rust` has no default features: no Inertia and no views, and SQLite is the only database driver. Enable features in `Cargo.toml` only when the task needs them (e.g. `database-postgres`, `redis`, `inertia`).
- There is no frontend (no Vite, npm or Inertia). Don't add one unless asked.
- Sessions use the `cookie` driver, cache the `memory` store and the queue is `sync`. The `database` drivers need their tables first: a migration holding only `laravel::session::table!();`, `laravel::cache::tables!();` or `laravel::queue::tables!();` (see `just docs session`, `cache`, `queues`).
- Migrations are forward-only Rust files in `database/migrations/`, compiled into the binary.
