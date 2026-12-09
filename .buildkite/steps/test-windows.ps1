$ErrorActionPreference = 'Stop'

function Check-Exit {
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

Write-Output '--- Install tools'
buildkite-agent cache restore --name windows_tools; Check-Exit
$tools = Join-Path $PWD '.native-cache'
$env:CARGO_HOME = "$tools\cargo"
$env:RUSTUP_HOME = "$tools\rustup"
$nodeDir = "$tools\node-v24.24.0-win-x64"
if (-not (Test-Path "$nodeDir\node.exe")) {
  New-Item -ItemType Directory -Path $tools -Force | Out-Null
  Invoke-WebRequest 'https://nodejs.org/dist/v24.24.0/node-v24.24.0-win-x64.zip' -OutFile "$env:TEMP\node.zip" -UseBasicParsing
  Expand-Archive "$env:TEMP\node.zip" -DestinationPath $tools
}
$env:PATH = "$nodeDir;$env:PATH"
if (-not (Test-Path "$tools\pnpm\node_modules\.bin\pnpm.cmd")) {
  npm install --prefix "$tools\pnpm" pnpm@11.9.0; Check-Exit
}
$env:PATH = "$tools\pnpm\node_modules\.bin;$env:PATH"
node --version; Check-Exit
pnpm --version; Check-Exit
rustup target add wasm32-wasip1-threads; Check-Exit
Write-Output '--- Install dependencies'
buildkite-agent cache exec --name native_node_modules -- cmd /c pnpm install --frozen-lockfile; Check-Exit
$env:pnpm_config_verify_deps_before_run = 'false'
Write-Output '--- Build'
$env:RUST_INPUTS_KEY = (git ls-files -s -- crates Cargo.toml Cargo.lock rust-toolchain.toml | git hash-object --stdin)
$env:TURBO_CACHE_DIR = ".turbo/cache/rust-$env:RUST_INPUTS_KEY"
buildkite-agent cache restore --name windows_build; Check-Exit
$env:CARGO_PROFILE_RELEASE_LTO = 'off'
$env:CARGO_TARGET_X86_64_PC_WINDOWS_MSVC_LINKER = 'lld-link'
pnpm run build; Check-Exit
Write-Output '--- Test'
pnpm run test; Check-Exit
Write-Output '--- Save caches'
buildkite-agent cache save --name windows_tools --name windows_build; Check-Exit
