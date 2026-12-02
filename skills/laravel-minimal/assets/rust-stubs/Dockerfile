# Official Rust image: https://hub.docker.com/_/rust
FROM rust:__RUST_VERSION__-slim-trixie AS base
RUN rustup component add rustfmt clippy

# Development: a `dev` user with the host UID/GID, so files written through the bind mount
# (target/, Cargo.lock, storage/) belong to the host user. CARGO_HOME is a named volume
# (see compose.yaml) that keeps the crate registry between runs.
FROM base AS development
ARG USER_ID=1000
ARG GROUP_ID=1000
RUN groupadd --gid ${GROUP_ID} dev && \
    useradd --uid ${USER_ID} --gid ${GROUP_ID} --create-home dev && \
    mkdir -p /home/dev/.cargo && chown dev:dev /home/dev/.cargo
ENV CARGO_HOME=/home/dev/.cargo
USER dev
WORKDIR /app

# Release build: a single binary with the migrations compiled in.
FROM base AS build
WORKDIR /app
COPY . .
RUN cargo build --release --locked && cp target/release/__CRATE_NAME__ /usr/local/bin/app

# Production: the binary plus the storage/ it writes to.
FROM debian:trixie-slim AS production
RUN apt-get update && \
    apt-get install -y --no-install-recommends ca-certificates && \
    rm -rf /var/lib/apt/lists/* && \
    useradd --create-home app
WORKDIR /app
COPY --from=build /usr/local/bin/app /usr/local/bin/app
COPY --chown=app:app storage ./storage
USER app
# Override these (and set APP_KEY, APP_URL) in the deploy environment.
ENV APP_ENV=production APP_DEBUG=false SERVER_HOST=0.0.0.0 SERVER_PORT=8000 \
    DB_CONNECTION=sqlite DATABASE_URL="sqlite://storage/app/database.sqlite?mode=rwc"
EXPOSE 8000
CMD ["app"]
