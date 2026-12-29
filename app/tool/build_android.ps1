param(
  [string]$Flutter = ''
)
$ErrorActionPreference = 'Stop'
if (-not $Flutter) {
  $cmd = Get-Command flutter.bat -ErrorAction SilentlyContinue
  if (-not $cmd) { $cmd = Get-Command flutter -ErrorAction SilentlyContinue }
  if ($cmd) {
    $Flutter = $cmd.Source
  } elseif (Test-Path -LiteralPath 'D:\Environment\Flutter\sdk\bin\flutter.bat') {
    $Flutter = 'D:\Environment\Flutter\sdk\bin\flutter.bat'
  } else {
    throw 'Flutter executable not found in PATH.'
  }
}

$sourceRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
foreach ($requiredAsset in @('assets\afp\afp.js', 'assets\afp\afp.wasm.js')) {
  if (-not (Test-Path -LiteralPath (Join-Path $sourceRoot $requiredAsset))) {
    throw "Missing $requiredAsset. Read assets/afp/README.md before building."
  }
}
$pubspec = Get-Content -LiteralPath (Join-Path $sourceRoot 'pubspec.yaml') -Raw
if ($pubspec -match '(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)') {
  $appVersion = $Matches[1]
} else {
  throw 'Could not parse version from pubspec.yaml.'
}

$repoRoot = (Resolve-Path -LiteralPath (Join-Path $sourceRoot '..')).Path
$buildBase = Join-Path $repoRoot '.build'
$cleanupStage = $false
if ($buildBase -match '[^\x00-\x7F]') {
  # Gradle resolves subst drives to canonical paths and Dart's Android AOT snapshotter
  # fails when the canonical path contains non-ASCII characters; stage transiently and clean up.
  $stageRoot = Join-Path ([System.IO.Path]::GetTempPath()) "lysia-$PID"
  $cleanupStage = $true
} else {
  $stageRoot = Join-Path $buildBase 'app'
}
New-Item -ItemType Directory -Path $stageRoot -Force | Out-Null

try {
  $copyOptions = @('/E', '/XD', 'build', '.dart_tool', '.git', 'ephemeral', '.plugin_symlinks', '.gradle', '/NFL', '/NDL', '/NJH', '/NJS', '/NP')
  & robocopy $sourceRoot $stageRoot @copyOptions | Out-Null
  if ($LASTEXITCODE -gt 7) { throw 'Could not prepare build directory.' }

  Push-Location -LiteralPath $stageRoot
  try {
    & $Flutter pub get
    if ($LASTEXITCODE -ne 0) { throw 'Dependency resolution failed.' }
    & $Flutter build apk --release
    if ($LASTEXITCODE -ne 0) { throw 'Android APK build failed.' }
  } finally {
    Pop-Location
  }

  $destination = Join-Path $repoRoot 'outputs'
  New-Item -ItemType Directory -Path $destination -Force | Out-Null
  $apkOut = Join-Path $destination "聆汐-Lysia-v$appVersion-Android.apk"
  Copy-Item -LiteralPath (Join-Path $stageRoot 'build\app\outputs\flutter-apk\app-release.apk') -Destination $apkOut -Force
  Write-Output "APK: $apkOut"
} finally {
  if ($cleanupStage -and (Test-Path -LiteralPath $stageRoot)) {
    $gradlew = Join-Path $stageRoot 'android\gradlew.bat'
    if (Test-Path -LiteralPath $gradlew) {
      try { & $gradlew --stop | Out-Null } catch {}
    }
    cmd /c "rmdir /s /q `"\\?\$stageRoot`"" 2>$null
  }
}
