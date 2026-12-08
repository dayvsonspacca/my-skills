# Throwaway image that runs the official Laravel CLI (`laravel new --rust`) without installing
# anything on the host. `laravel new` downloads the starter app, installs its npm dependencies
# and compiles it, so it needs Rust, Node.js (LTS: Debian's npm is too old for the starter's
# package.json) and git.
ARG RUST_VERSION
FROM node:lts-trixie-slim AS node

FROM rust:${RUST_VERSION}-slim-trixie
COPY --from=node /usr/local/bin/node /usr/local/bin/node
COPY --from=node /usr/local/lib/node_modules /usr/local/lib/node_modules
RUN ln -s ../lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm && \
    ln -s ../lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx && \
    apt-get update && \
    apt-get install -y --no-install-recommends ca-certificates curl git xz-utils && \
    rm -rf /var/lib/apt/lists/*

# Pinned by the caller (the latest release), so a new CLI version rebuilds this layer.
ARG LARAVEL_CLI_VERSION
RUN curl -fsSL https://laravel.com/install.sh | \
    LARAVEL_CLI_DOWNLOAD_URL="https://github.com/laravel/cli-releases/releases/download/v${LARAVEL_CLI_VERSION}" \
    LARAVEL_CLI_UNMANAGED_INSTALL=/usr/local/bin sh && \
    laravel --version

# Same user layout as the project's development image, so the shared `laravel-rust-cargo`
# volume (mounted at CARGO_HOME) stays owned by the host user.
ARG USER_ID=1000
ARG GROUP_ID=1000
RUN groupadd --gid ${GROUP_ID} dev && \
    useradd --uid ${USER_ID} --gid ${GROUP_ID} --create-home dev && \
    mkdir -p /home/dev/.cargo /work && chown dev:dev /home/dev/.cargo /work
ENV CARGO_HOME=/home/dev/.cargo
USER dev
WORKDIR /work
