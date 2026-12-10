# Installs the tools and the dependencies, builds every package, then runs one
# check, like a Windows job of .github/workflows/ci.yml or
# integration-tests.yml. The Windows counterpart of setup.sh and the step
# scripts next to it.
#
# Usage: windows.ps1 test | ui | integration <directory under integrations/>
#
# Windows hosted agents have no cache volumes, so Buildkite Cache keeps the
# tools, node_modules and the build (see .buildkite/cache.yml). The unit test
# step saves them.

$ErrorActionPreference = 'Stop'
$task, $suite = $args

function Check-Exit {
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

Write-Output '--- :package: Install Node, pnpm and Rust'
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

Write-Output '--- :pnpm: Install dependencies'
buildkite-agent cache exec --name node_modules -- cmd /c pnpm install --frozen-lockfile; Check-Exit
$env:pnpm_config_verify_deps_before_run = 'false'

Write-Output '--- :hammer: Build'
$env:RUST_INPUTS_KEY = (git ls-files -s -- crates Cargo.toml Cargo.lock rust-toolchain.toml | git hash-object --stdin)
$env:TURBO_CACHE_DIR = ".turbo/cache/rust-$env:RUST_INPUTS_KEY"
buildkite-agent cache restore --name windows_build; Check-Exit
$env:CARGO_PROFILE_RELEASE_LTO = 'off'
$env:CARGO_TARGET_X86_64_PC_WINDOWS_MSVC_LINKER = 'lld-link'
pnpm run build; Check-Exit

switch ($task) {
  'test' {
    Write-Output '+++ :test_tube: Test'
    pnpm run test; Check-Exit
    Write-Output '--- :floppy_disk: Save caches'
    buildkite-agent cache save --name windows_tools --name windows_build; Check-Exit
  }
  'ui' {
    Write-Output '--- :playwright: Install Playwright browsers'
    pnpm exec playwright install --with-deps; Check-Exit
    Write-Output '+++ :playwright: Run Playwright tests'
    # The same two commands as the `test:ui` script, with as many workers as on
    # Linux (see ui-tests.sh).
    pnpm run --filter=tailwindcss test:ui --workers=4; Check-Exit
    pnpm run --filter=@tailwindcss/browser test:ui --workers=4; Check-Exit
  }
  'integration' {
    # The tests commit to Git repositories that they create.
    git config --global user.name 'Buildkite'; Check-Exit
    git config --global user.email 'buildkite@example.com'; Check-Exit
    # On Windows CI, integrations/utils.ts creates the test projects next to
    # the checkout, in the parent directory of GITHUB_WORKSPACE.
    $env:GITHUB_WORKSPACE = $PWD.Path
    Write-Output "+++ :jigsaw: Test $suite"
    pnpm run test:integrations "./integrations/$suite"; Check-Exit
  }
  default { throw "Unknown task: $task" }
}
