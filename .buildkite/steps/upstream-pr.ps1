# Runs one integration suite of an upstream pull request on Windows, like a
# Windows job of .github/workflows/integration-tests.yml.
#
# Usage: upstream-pr.ps1 <directory under integrations/>
#
# Checks out UPSTREAM_SHA, which must be the head of pull request UPSTREAM_PR,
# next to this checkout. Before any of its code runs, removes the agent's tokens
# from the environment, so the pull request's scripts cannot use the agent API.
# Builds from scratch: it restores and saves no Buildkite Cache entries.

$ErrorActionPreference = 'Stop'
$suite = $args[0]

function Check-Exit {
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

Write-Output "--- :github: Fetch $env:UPSTREAM_REPO#$env:UPSTREAM_PR"
$dir = Join-Path (Split-Path $PWD.Path) 'upstream-pr'
if (Test-Path $dir) { Remove-Item -Recurse -Force $dir }
git init -q $dir; Check-Exit
git -C $dir fetch -q --depth 1 $env:UPSTREAM_REPO "refs/pull/$env:UPSTREAM_PR/head"; Check-Exit
$head = (git -C $dir rev-parse FETCH_HEAD).Trim()
if ($head -ne $env:UPSTREAM_SHA) {
  throw "The pull request's head is $head, not the reviewed $env:UPSTREAM_SHA"
}
git -C $dir checkout -q --detach $head; Check-Exit
git -C $dir log -1 --format='%H %s'

Get-ChildItem Env: |
  Where-Object { $_.Name -like 'BUILDKITE_AGENT_*TOKEN*' -or $_.Name -like 'BUILDKITE_AGENT_JOB_API*' } |
  ForEach-Object { Write-Output "Removing $($_.Name)"; Remove-Item "Env:$($_.Name)" }

Write-Output '--- :package: Install Node and pnpm'
$tools = Join-Path (Split-Path $PWD.Path) 'upstream-tools'
$nodeDir = "$tools\node-v24.24.0-win-x64"
if (-not (Test-Path "$nodeDir\node.exe")) {
  New-Item -ItemType Directory -Path $tools -Force | Out-Null
  Invoke-WebRequest 'https://nodejs.org/dist/v24.24.0/node-v24.24.0-win-x64.zip' -OutFile "$env:TEMP\node.zip" -UseBasicParsing
  Expand-Archive "$env:TEMP\node.zip" -DestinationPath $tools
}
$env:PATH = "$nodeDir;$env:PATH"
npm install --prefix "$tools\pnpm" pnpm@11.9.0; Check-Exit
$env:PATH = "$tools\pnpm\node_modules\.bin;$env:PATH"
node --version; Check-Exit
pnpm --version; Check-Exit

Set-Location $dir
rustup target add wasm32-wasip1-threads; Check-Exit

Write-Output '--- :pnpm: Install dependencies'
pnpm install --frozen-lockfile; Check-Exit

Write-Output '--- :hammer: Build'
$env:CARGO_PROFILE_RELEASE_LTO = 'off'
$env:CARGO_TARGET_X86_64_PC_WINDOWS_MSVC_LINKER = 'lld-link'
pnpm run build; Check-Exit

# The tests commit to Git repositories that they create.
git config --global user.name 'Buildkite'; Check-Exit
git config --global user.email 'buildkite@example.com'; Check-Exit
# On Windows CI, integrations/utils.ts creates the test projects next to the
# checkout, in the parent directory of GITHUB_WORKSPACE.
$env:GITHUB_WORKSPACE = $dir
Write-Output "+++ :jigsaw: Test $suite"
pnpm run test:integrations "./integrations/$suite"; Check-Exit
