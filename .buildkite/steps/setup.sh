# shellcheck shell=bash

# Sourced by the step scripts in this directory. Installs pnpm, the Rust
# toolchain and the dependencies, then builds every package, like the steps up
# to Build in .github/workflows/ci.yml. On Linux, runs in the node image that
# .buildkite/pipeline.yml names, which has no pnpm or Rust toolchain. On macOS,
# runs on the host. Windows has its own script, windows.ps1.
#
# The cache volume in .buildkite/pipeline.yml keeps the Rust toolchain, Cargo's
# target directory and Turborepo's cache between builds. Buildkite Cache keeps
# node_modules, keyed on the lockfile (see .buildkite/cache.yml).
#
# A job can get an empty volume, or an old version of the volume, and the jobs
# of one build can each get a different version. Buildkite Cache also keeps the
# Rust toolchain and Turborepo's cache entries for one commit, and this script
# restores them when the volume lacks them. The lint step saves them, and the
# unit test step on macOS (see save-caches.sh).

set -euo pipefail

if [[ "$(uname)" == Darwin ]]; then
  echo "--- :package: Install Node, pnpm and Rust"
  # macOS agents run steps on the host, which has no Corepack and another Node
  # version. Install the tools into the cache volume instead.
  tools="$PWD/.native-cache"
  export CARGO_HOME="$tools/cargo"
  export RUSTUP_HOME="$tools/rustup"
  export PLAYWRIGHT_BROWSERS_PATH="$tools/ms-playwright"
  if [[ ! -x "$tools/node/bin/node" ]]; then
    mkdir -p "$tools/node"
    curl -fsSL https://nodejs.org/dist/v24.24.0/node-v24.24.0-darwin-arm64.tar.gz |
      tar -xz -C "$tools/node" --strip-components=1
  fi
  export PATH="$tools/node/bin:$PATH"
  pnpm_version=$(node -p 'require("./package.json").packageManager.split("@")[1]')
  if [[ "$("$tools/pnpm/node_modules/.bin/pnpm" --version 2>/dev/null)" != "$pnpm_version" ]]; then
    npm install --prefix "$tools/pnpm" "pnpm@$pnpm_version"
  fi
  export PATH="$tools/pnpm/node_modules/.bin:$PATH"
  rustup target add wasm32-wasip1-threads
else
  echo "--- :package: Install pnpm and Rust"
  export COREPACK_ENABLE_DOWNLOAD_PROMPT=0
  corepack enable
  # Outside the repository, Corepack would run the latest pnpm. The integration
  # tests run pnpm in temporary directories, so make the repository's version the
  # global one.
  corepack install --global "$(node -p 'require("./package.json").packageManager')"
  if [[ ! -x "$HOME/.cargo/bin/rustup" ]]; then
    # The volume is empty. Restore the toolchain, then install rustup itself,
    # which is a small download.
    buildkite-agent cache restore --name rust
    curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --default-toolchain none
  fi
  # shellcheck source=/dev/null
  . "$HOME/.cargo/env"
  # Installs the toolchain that rust-toolchain.toml pins, unless the volume or
  # the restore provided it, then the WASM target.
  rustup target add wasm32-wasip1-threads
  # The profile in rust-toolchain.toml includes the documentation, which no step
  # reads. Removing it keeps the `rust` cache entry small.
  if grep -q '^rust-docs' < <(rustup component list --installed); then
    rustup component remove rust-docs
  fi
fi

echo "--- :pnpm: Install dependencies"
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
# Parts of the `turbo` cache key in .buildkite/cache.yml. A commit with other
# files restores the newest entry that has the same Rust inputs, which still
# holds the build of every package that the commit did not change.
export RUST_KEY="$rust_key"
TREE_KEY=$(git rev-parse 'HEAD^{tree}')
export TREE_KEY
# Restore when the volume lacks the build of the native binding, which takes
# about a minute to compile. Checking for an empty directory is not enough: an
# old version of the volume has entries, but not this commit's.
#
# An old version can also have the binding but not this commit's other
# packages, which take about 20s to build. Then only this commit's own entry
# helps, and it exists only when a build of the same files has saved it, such
# as a rebuild, or `main` after merging a branch that was built. An older entry
# would have the packages that the volume already has.
build_tasks=$("$(dirname "$0")/turbo-build-tasks.sh")
if ! grep -q '^@tailwindcss/oxide#build .* HIT$' <<<"$build_tasks"; then
  buildkite-agent cache restore --name turbo
elif grep -q ' MISS$' <<<"$build_tasks"; then
  buildkite-agent cache restore --name turbo_exact
fi
if [[ -d .turbo/export ]]; then
  mkdir -p "$TURBO_CACHE_DIR"
  find .turbo/export -type f -exec mv {} "$TURBO_CACHE_DIR" \;
fi
CARGO_PROFILE_RELEASE_LTO=off pnpm run build
