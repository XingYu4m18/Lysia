param(
  [string]$Flutter = "$env:USERPROFILE\.local\share\flutter\bin\flutter.bat",
  [switch]$PublicRelease
)
$ErrorActionPreference = 'Stop'
$sourceRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
foreach ($requiredAsset in @('assets\afp\afp.js', 'assets\afp\afp.wasm.js')) {
  if ($PublicRelease) { continue }
  if (-not (Test-Path -LiteralPath (Join-Path $sourceRoot $requiredAsset))) {
    throw "Missing $requiredAsset. Read assets/afp/README.md before building."
  }
}
$repoRoot = (Resolve-Path -LiteralPath (Join-Path $sourceRoot '..')).Path
$workspaceRoot = Split-Path -Parent $repoRoot
$buildBase = if ($workspaceRoot -and ($workspaceRoot -notmatch '[^\x00-\x7F]')) {
  Join-Path $workspaceRoot '.build'
} else {
  Join-Path $repoRoot '.build'
}
$stageRoot = Join-Path $buildBase 'app'
if ($PublicRelease) { $stageRoot = Join-Path $buildBase 'public-app' }
New-Item -ItemType Directory -Path $stageRoot -Force | Out-Null
$copyOptions = @('/E', '/XD', 'build', '.dart_tool', '.git', 'ephemeral', '.plugin_symlinks', '.gradle', '/NFL', '/NDL', '/NJH', '/NJS', '/NP')
if ($PublicRelease) { $copyOptions += @('/XF', 'afp.js', 'afp.wasm.js') }
& robocopy $sourceRoot $stageRoot @copyOptions | Out-Null
if ($LASTEXITCODE -gt 7) { throw 'Could not prepare build directory.' }
if ($PublicRelease) {
  foreach ($excludedAsset in @('assets\afp\afp.js', 'assets\afp\afp.wasm.js')) {
    if (Test-Path -LiteralPath (Join-Path $stageRoot $excludedAsset)) {
      throw 'Public build directory contains excluded AFP files. Use a clean staging directory.'
    }
  }
}
Push-Location $stageRoot
try {
  & $Flutter pub get
  if ($LASTEXITCODE -ne 0) { throw 'Dependency resolution failed.' }
  & $Flutter build apk --release
  if ($LASTEXITCODE -ne 0) { throw 'Android APK build failed.' }
} finally { Pop-Location }
$destination = Join-Path $sourceRoot '..\outputs'
New-Item -ItemType Directory -Path $destination -Force | Out-Null
$apkName = if ($PublicRelease) { 'Lysia-v0.3.0-Android-public.apk' } else { '聆汐-Lysia-v0.3.0-Android.apk' }
$apkOut = Join-Path $destination $apkName
Copy-Item -LiteralPath (Join-Path $stageRoot 'build\app\outputs\flutter-apk\app-release.apk') -Destination $apkOut -Force
Write-Output "APK: $apkOut"
