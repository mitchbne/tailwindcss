$ErrorActionPreference = 'Stop'

function Invoke-Checked {
  & $args[0] $args[1..($args.Length - 1)]
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

Write-Output '--- Agent tools'
Invoke-Checked node --version
Invoke-Checked rustup --version
Write-Output '--- Install tools'
$env:COREPACK_ENABLE_DOWNLOAD_PROMPT = '0'
Invoke-Checked corepack enable
Invoke-Checked rustup target add wasm32-wasip1-threads
Write-Output '--- Install dependencies'
Invoke-Checked pnpm install --frozen-lockfile
Write-Output '--- Build'
$env:CARGO_PROFILE_RELEASE_LTO = 'off'
$env:CARGO_TARGET_X86_64_PC_WINDOWS_MSVC_LINKER = 'lld-link'
Invoke-Checked pnpm run build
Write-Output '--- Test'
Invoke-Checked pnpm run test
