#!/bin/bash
set -euo pipefail

echo '--- Agent tools'
node --version
rustup --version
echo '--- Install tools'
node_archive=$(curl -fsSL https://nodejs.org/dist/latest-v24.x/SHASUMS256.txt | awk '/darwin-arm64.tar.gz$/ {print $2}')
tools=$(mktemp -d)
mkdir -p "$tools/node"
curl -fsSL "https://nodejs.org/dist/latest-v24.x/$node_archive" | tar -xz -C "$tools/node" --strip-components=1
export PATH="$tools/node/bin:$PATH"
npm install --prefix "$tools/pnpm" pnpm@11.9.0
export PATH="$tools/pnpm/node_modules/.bin:$PATH"
node --version
pnpm --version
rustup target add wasm32-wasip1-threads
echo '--- Install dependencies'
pnpm install --frozen-lockfile
echo '--- Build'
export CARGO_PROFILE_RELEASE_LTO=off
pnpm run build
echo '--- Test'
pnpm run test
