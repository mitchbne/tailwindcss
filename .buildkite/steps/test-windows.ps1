$ErrorActionPreference = 'Stop'

function Check-Exit {
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

Write-Output '--- Agent tools'
node --version; Check-Exit
rustup --version; Check-Exit
Write-Output '--- Install tools'
$checksums = (Invoke-WebRequest 'https://nodejs.org/dist/latest-v24.x/SHASUMS256.txt' -UseBasicParsing).Content
$archive = (($checksums -split "`n") | Where-Object { $_ -match 'win-x64.zip$' }) -replace '^.*\s+', ''
$tools = Join-Path $env:TEMP "tailwind-tools-$env:BUILDKITE_JOB_ID"
New-Item -ItemType Directory -Path $tools | Out-Null
Invoke-WebRequest "https://nodejs.org/dist/latest-v24.x/$archive" -OutFile "$tools\node.zip" -UseBasicParsing
Expand-Archive "$tools\node.zip" -DestinationPath $tools
$nodeDir = $archive -replace '\.zip$', ''
$env:PATH = "$tools\$nodeDir;$env:PATH"
npm install --prefix "$tools\pnpm" pnpm@11.9.0; Check-Exit
$env:PATH = "$tools\pnpm\node_modules\.bin;$env:PATH"
node --version; Check-Exit
pnpm --version; Check-Exit
rustup target add wasm32-wasip1-threads; Check-Exit
Write-Output '--- Install dependencies'
pnpm install --frozen-lockfile; Check-Exit
Write-Output '--- Build'
$env:CARGO_PROFILE_RELEASE_LTO = 'off'
$env:CARGO_TARGET_X86_64_PC_WINDOWS_MSVC_LINKER = 'lld-link'
pnpm run build; Check-Exit
Write-Output '--- Test'
pnpm run test; Check-Exit
