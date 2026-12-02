---
name: laravel-minimal
description: Scaffolds a new, lean Laravel project that runs entirely in Docker, in PHP (classic Laravel) or Rust (Laravel for Rust, the `laravel-rust` crate), stripped of skeleton boilerplate (frontend, User/auth, default migrations, example code) and preconfigured with strict checks, a justfile, GitHub Actions and an initial commit. PHP uses serversideup/php on the latest PHP with PHPStan (Larastan, level max), Mago and PHPUnit; Rust uses the official rust image with rustfmt, Clippy (pedantic) and cargo test. Use it whenever the user wants to start, create, scaffold or bootstrap a Laravel project, app or API (PHP or Rust), even if they don't name any of these tools, and whenever they ask for a "clean", "minimal" or "no-boilerplate" Laravel, or one dockerized or with its checks set up from day one. Do not use it to add tooling to an existing Laravel project.
metadata:
  version: "1.2.0"
---

# Laravel minimal

Scaffold a minimal Laravel project in PHP (`scripts/new-project.sh`) or Rust (`scripts/new-rust-project.sh`).

## 1. Gather parameters

**Stack: always ask the user first**, with your question tool, whether the application runs on PHP or Rust:

| Stack  | What it is |
| ------ | ---------- |
| `PHP`  | Classic Laravel (`laravel/laravel`). Mature, the full ecosystem of packages. |
| `Rust` | Laravel for Rust (`laravel-rust` crate, on Axum/Tokio), released as a beta in December 2026. Same concepts and naming, compiled to one binary and much faster, but pre-1.0: APIs may break between releases and there are far fewer packages. |

Ask it on its own, before the stack-specific questions below, since those depend on the answer. If the user already said which one ("Laravel Rust", "in PHP", "with FrankenPHP", "with Octane"), use that and skip the question. Then follow the parameters for that stack.

### PHP

**Image variation: always ask the user.** The right choice depends on the project, so don't assume. Use your question tool and offer these options, with the trade-offs:

| Variation    | When it fits |
| ------------ | ------------ |
| `fpm-nginx`  | Default choice for a Laravel web app or API: PHP-FPM behind NGINX, the most common setup and the one serversideup recommends for Laravel. |
| `frankenphp` | Performance-sensitive apps, Laravel Octane (worker mode), HTTP/3. Single Caddy-based process. |
| `fpm-apache` | Needs Apache features such as `.htaccess` rules or Apache modules. |
| `cli`        | No HTTP at all: queue workers, scheduled jobs, CLI tools. No ports, no `just up`. |

If the user already said what they want (e.g. "with FrankenPHP", "it's just a worker"), use that and skip the question.

**Root namespace: always ask the user**, in the same round as the variation. Suggest `App` (Laravel's default). Any StudlyCase namespace works, including nested ones like `Acme\Billing`. Only `app/` uses it; `Tests\`, `Database\Factories\` and `Database\Seeders\` keep Laravel's names. Skip the question if the user already gave one.

Other PHP parameters:

- **PHP version** (`--php X.Y`): omit it unless the user asks for a specific version.
- **Package name** (`--name vendor/package`): defaults to `app/<dir-name>`. Pass it if the user mentions a vendor (GitHub user, company).

### Rust

No extra questions: there is no image variation (the app is one binary that serves HTTP and also runs `queue:work` and `schedule:run`), and the library crate is always named `app`, so there's no namespace.

- **Rust version** (`--rust X.Y`): omit it unless the user asks for a specific version. It must be at least the `rust-version` the skeleton declares.
- **Crate name** (`--name crate-name`): defaults to the directory name as a lowercase slug. It is also the release binary's name. Pass it if the directory name doesn't start with a letter.

### Both stacks

- **Directory**: the name the user gave. If none was given, ask. If they say "here" and the current directory is empty, use `.`. The scripts refuse non-empty directories so they can never clobber work. If the directory holds only a `.git` or a README, ask before touching it.

## 2. Run the script

Script paths are relative to this skill's directory. Run them from the user's working directory (where `<dir>` is created), not from inside the skill.

PHP:

```bash
bash scripts/new-project.sh <dir> --variation <variation> --namespace '<Namespace>' [--php X.Y] [--name vendor/package]
```

Rust:

```bash
bash scripts/new-rust-project.sh <dir> [--rust X.Y] [--name crate-name]
```

Each takes 1 to 3 minutes (Rust compiles the framework on first run; the crate registry is cached in the `laravel-rust-cargo` Docker volume for later projects).

What the Rust script does, so you can follow it by hand when needed: clones the official skeleton (`github.com/laravel/rust`, default branch), drops the Inertia/React frontend, User model, seeders, example code, `src/config/` and the default migrations, and copies `assets/rust-stubs/` over it. Those stubs set `laravel-rust` with `default-features = false` and only `database-sqlite`, sessions on `cookie`, cache on `memory`, queue on `sync`, Clippy `pedantic` with `-D warnings`, and a `/up` health test. It keeps the skeleton's `.agents/skills/` (version-matched framework guidance) except `inertia-frontend`.

Both stacks ship a versioned `.env.testing` with the test settings (in-memory/array drivers, SQLite, a test-only `APP_KEY` the script generates per project). Tests load it instead of `.env`: in PHP because `phpunit.xml` sets `APP_ENV=testing`, in Rust because `src/testing.rs` calls `for_testing`. So tests and CI don't depend on anyone's `.env`.

## 3. When something fails

The scripts stop at the first error (`set -euo pipefail`). The usual cause is a new release that changed something: Laravel, Larastan, Mago or the serversideup images for PHP; the `laravel-rust` crate, its skeleton or the rust image for Rust. Laravel for Rust is pre-1.0, so expect its skeleton and APIs to move. Read the output and fix it in the spirit of the skill: the project stays minimal, and the check stays green.

- **New files in the skeleton** that the removal list doesn't cover: decide whether they are boilerplate by the same criteria (examples, frontend, unused code) and remove them.
- **Static analysis or lint errors in generated code** (PHPStan, Mago, Clippy): fix the code. Don't lower the level, disable rules or add `#[allow(...)]`. If there's no way around it, explain to the user before relaxing anything.
- **Rust stubs that no longer compile against a new `laravel-rust`** (e.g. `src/app.rs`, `src/testing.rs`): compare with the skeleton's version of the same file and read the crate's guides (`just docs <guide>` inside the project) before changing them.
- **Docker isn't running, the user can't access the daemon, or `just` or `git` is missing**: stop and tell the user. Don't install or start anything yourself.

After fixing, re-run `just check` until it's green.

### When the user wants to keep something

If the request deviates from the default ("but keep Vite", "I want the User model", "keep Inertia", "use Postgres"), don't run the script blindly. Use it as a recipe: read the stack's script and run its steps by hand, skipping or adapting whatever the user wants to keep. For example, in PHP to keep User, keep `app/Models/User.php`, its factory and the users migration, and leave the session driver alone; in Rust to use Postgres, swap `database-sqlite` for `database-postgres` in `Cargo.toml` and set `DB_CONNECTION`/`DATABASE_URL` in `.env.example`. `just check` still has to pass at the end.

## 4. Git

With the check green, inside the project directory:

```bash
git init -b main
git add -A
git status --short   # verify: .env must NOT be listed (it is git-ignored); .env.testing is, on purpose
git commit -m "chore: bootstrap minimal Laravel project"
```

If the directory is already a git repository, skip `git init`. Commit only if no unrelated user changes would be mixed in; otherwise ask first.

## 5. Report to the user

Report the project path, the stack, how to start (`just up`, except for the PHP `cli` variation, and `just check`), and anything that deviated from the default flow. For PHP, also the PHP version and image used and the root namespace. For Rust, also the Rust version, the `laravel-rust` version (from `Cargo.lock`), and a reminder that the framework is a pre-1.0 beta.
