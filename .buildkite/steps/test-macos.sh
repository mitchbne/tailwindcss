#!/bin/bash
set -euo pipefail

echo '--- Install tools'
tools="$PWD/.native-cache"
export CARGO_HOME="$tools/cargo"
export RUSTUP_HOME="$tools/rustup"
if [[ ! -x "$tools/node/bin/node" ]]; then
  mkdir -p "$tools/node"
  curl -fsSL https://nodejs.org/dist/v24.24.0/node-v24.24.0-darwin-arm64.tar.gz | tar -xz -C "$tools/node" --strip-components=1
fi
export PATH="$tools/node/bin:$PATH"
if [[ ! -x "$tools/pnpm/node_modules/.bin/pnpm" ]]; then
  npm install --prefix "$tools/pnpm" pnpm@11.9.0
fi
export PATH="$tools/pnpm/node_modules/.bin:$PATH"
node --version
pnpm --version
rustup target add wasm32-wasip1-threads
echo '--- Install dependencies'
buildkite-agent cache exec --name native_node_modules -- pnpm install --frozen-lockfile
export pnpm_config_verify_deps_before_run=false
echo '--- Build'
rust_inputs=(crates Cargo.toml Cargo.lock rust-toolchain.toml)
rust_key=$(git ls-files -s "${rust_inputs[@]}" | git hash-object --stdin)
export TURBO_CACHE_DIR=".turbo/cache/rust-$rust_key"
export CARGO_PROFILE_RELEASE_LTO=off
pnpm run build
echo '--- Test'
pnpm run test
