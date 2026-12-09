# shellcheck shell=bash

# Sourced by the step scripts in this directory. Installs pnpm, the Rust
# toolchain and the dependencies, then builds every package, like the steps up
# to Build in .github/workflows/ci.yml. Runs in the node image that
# .buildkite/pipeline.yml names, which has no pnpm or Rust toolchain.
#
# The cache volume in .buildkite/pipeline.yml keeps the Rust toolchain, Cargo's
# target directory and Turborepo's cache between builds. Buildkite Cache keeps
# node_modules, keyed on the lockfile (see .buildkite/cache.yml).

set -euo pipefail

echo "--- :package: Install pnpm and Rust"
export COREPACK_ENABLE_DOWNLOAD_PROMPT=0
corepack enable
# Outside the repository, Corepack would run the latest pnpm. The integration
# tests run pnpm in temporary directories, so make the repository's version the
# global one.
corepack install --global "$(node -p 'require("./package.json").packageManager')"
if [[ ! -x "$HOME/.cargo/bin/rustup" ]]; then
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --default-toolchain none
fi
# shellcheck source=/dev/null
. "$HOME/.cargo/env"
# Installs the toolchain that rust-toolchain.toml pins, then the WASM target.
rustup target add wasm32-wasip1-threads

echo "--- :pnpm: Install dependencies"
export NODE_MODULES_IMAGE="${NODE_MODULES_IMAGE:-node24-bookworm}"
buildkite-agent cache exec --name node_modules -- pnpm install --frozen-lockfile

# `pnpm run` reinstalls when the checkout path differs from the one recorded in
# node_modules, and each hosted agent has a different checkout path. The cache
# key in .buildkite/cache.yml already covers every input of `pnpm install`.
export pnpm_config_verify_deps_before_run=false

echo "--- :hammer: Build"
# Turborepo's hash of the native binding's build task leaves out some of the
# files that the binding is compiled from, so a change to one of them would
# restore a stale binary. Keep a separate Turborepo cache for each state of
# those files.
rust_inputs=(crates Cargo.toml Cargo.lock rust-toolchain.toml)
rust_key=$(git ls-files -s "${rust_inputs[@]}" | git hash-object --stdin)
export TURBO_CACHE_DIR=".turbo/cache/rust-$rust_key"
CARGO_PROFILE_RELEASE_LTO=off pnpm run build
