# __APP_NAME__

[Laravel for Rust](https://laravel.com/rust/docs) application. Runs entirely in Docker (`rust:__RUST_VERSION__-slim-trixie`). The host only needs Docker and [`just`](https://just.systems).

## Setup

```sh
just setup
just up      # http://localhost:8000 (change with APP_PORT in .env)
```

`just up` compiles on start. After changing Rust code, run `just restart`.

## Commands

Run `just` to list everything. The main ones:

| Command             | What it does                                  |
| ------------------- | --------------------------------------------- |
| `just test`         | `cargo test`                                  |
| `just fmt`          | `cargo fmt`                                   |
| `just lint`         | Clippy (pedantic, warnings are errors)        |
| `just check`        | Format check + lint + test (CI)               |
| `just laravel ...`  | Run an app command, e.g. `migrate`            |
| `just cargo ...`    | Run a cargo command, e.g. `add serde`         |
| `just docs <guide>` | Framework guide for the installed version     |
| `just shell`        | Shell inside the container                    |

## Production

`docker build --target production -t __CRATE_NAME__ .` builds a slim image with the release binary. It defaults to SQLite in `storage/app/`; set at least `APP_KEY` (`just laravel key:generate --show`) and `APP_URL`, plus `DB_CONNECTION`/`DATABASE_URL` for another database, and run `app migrate --force` on each deploy. See `just docs deployment`.
