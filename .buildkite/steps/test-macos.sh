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
# Parts of the `macos_turbo` cache key in .buildkite/cache.yml.
export RUST_KEY="$rust_key"
TREE_KEY=$(git rev-parse 'HEAD^{tree}')
export TREE_KEY
# The cache volume can be empty or old. Buildkite Cache keeps this commit's
# Turborepo entries too: restore them when the volume lacks the native binding,
# falling back to an older commit with the same Rust inputs, or only this
# commit's entry when the volume lacks other packages.
# Packages without a `build` script, such as the platform packages of the
# native binding, never have a cached result, so leave them out.
build_tasks() {
  pnpm exec turbo build --filter='!./playgrounds/*' --dry=json |
    node -p 'JSON.parse(require("fs").readFileSync(0)).tasks.filter((task) => task.command !== "<NONEXISTENT>").map((task) => [task.taskId, task.hash, task.cache.status].join(" ")).join("\n")'
}
tasks=$(build_tasks)
if ! grep -q '^@tailwindcss/oxide#build .* HIT$' <<<"$tasks"; then
  buildkite-agent cache restore --name macos_turbo
elif grep -q ' MISS$' <<<"$tasks"; then
  buildkite-agent cache restore --name macos_turbo_exact
fi
if [[ -d .turbo/export ]]; then
  mkdir -p "$TURBO_CACHE_DIR"
  find .turbo/export -type f -exec mv {} "$TURBO_CACHE_DIR" \;
fi
export CARGO_PROFILE_RELEASE_LTO=off
pnpm run build
# Save this commit's entries, without the other commits' that the volume keeps.
# An entry that exists already is not uploaded again.
rm -rf .turbo/export
mkdir -p .turbo/export
build_tasks | while read -r _ hash _; do
  find "$TURBO_CACHE_DIR" -name "$hash*" -exec cp {} .turbo/export \;
done
du -sh .turbo/export
buildkite-agent cache save --name macos_turbo
echo '--- Test'
pnpm run test
