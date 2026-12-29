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
$stageRoot = Join-Path $buildBase 'app'
New-Item -ItemType Directory -Path $stageRoot -Force | Out-Null

# Keep all build intermediates inside the project directory while presenting an ASCII path if needed.
$copyOptions = @('/E', '/XD', 'build', '.dart_tool', '.git', 'ephemeral', '.plugin_symlinks', '.gradle', '/NFL', '/NDL', '/NJH', '/NJS', '/NP')
& robocopy $sourceRoot $stageRoot @copyOptions | Out-Null
if ($LASTEXITCODE -gt 7) { throw 'Could not prepare build directory.' }

$mappedDrive = $null
$workDir = $stageRoot
if ($buildBase -match '[^\x00-\x7F]') {
  $used = (Get-PSDrive -PSProvider FileSystem).Name
  $letter = @('Z','Y','X','W','V','U','T','S','R','Q','P','O','N','M') | Where-Object { $_ -notin $used } | Select-Object -First 1
  if (-not $letter) { throw 'No free drive letter available for ASCII build mapping.' }
  & subst "$($letter):" $buildBase
  if ($LASTEXITCODE -ne 0) { throw "Could not map temporary ASCII drive for $buildBase." }
  $mappedDrive = "$($letter):"
  $workDir = "$mappedDrive\app"
}

Push-Location $workDir
try {
  $cmakeCache = Join-Path $workDir 'build\windows\x64\CMakeCache.txt'
  if (Test-Path -LiteralPath $cmakeCache) {
    $cacheHome = Select-String -LiteralPath $cmakeCache -Pattern '^CMAKE_HOME_DIRECTORY:INTERNAL=(.+)$' | Select-Object -First 1
    $expectedHome = (Join-Path $workDir 'windows') -replace '\\', '/'
    if ($cacheHome -and ($cacheHome.Matches[0].Groups[1].Value -ine $expectedHome)) {
      Remove-Item -LiteralPath (Join-Path $workDir 'build\windows') -Recurse -Force -ErrorAction SilentlyContinue
    }
  }
  & $Flutter pub get
  if ($LASTEXITCODE -ne 0) { throw 'Dependency resolution failed.' }
  # On Windows without Developer Mode, Flutter cannot create symbolic links;
  # NTFS directory junctions work without elevation and satisfy Flutter's link check.
  $depsFile = Join-Path $workDir '.flutter-plugins-dependencies'
  if (Test-Path -LiteralPath $depsFile) {
    $symlinkDir = Join-Path $workDir 'windows\flutter\ephemeral\.plugin_symlinks'
    New-Item -ItemType Directory -Path $symlinkDir -Force | Out-Null
    $deps = Get-Content -LiteralPath $depsFile -Raw | ConvertFrom-Json
    foreach ($plugin in $deps.plugins.windows) {
      $linkPath = Join-Path $symlinkDir $plugin.name
      $target = $plugin.path.TrimEnd('\')
      $item = Get-Item -LiteralPath $linkPath -Force -ErrorAction SilentlyContinue
      if ($item -and $item.LinkType -ne 'Junction' -and $item.LinkType -ne 'SymbolicLink') {
        Remove-Item -LiteralPath $linkPath -Recurse -Force
        $item = $null
      }
      if (-not $item) {
        New-Item -ItemType Junction -Path $linkPath -Target $target | Out-Null
      }
    }
  }
  & $Flutter build windows --release --no-pub
  if ($LASTEXITCODE -ne 0) { throw 'Windows build failed.' }
} finally {
  Pop-Location
  if ($mappedDrive) {
    & subst $mappedDrive /D | Out-Null
  }
}

$destination = Join-Path $repoRoot "outputs\聆汐-Lysia-v$appVersion-Windows-x64"
New-Item -ItemType Directory -Path $destination -Force | Out-Null
& robocopy (Join-Path $stageRoot 'build\windows\x64\runner\Release') $destination /E /XF tingjian.exe /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -gt 7) { throw 'Could not copy application bundle.' }
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
if (Test-Path -LiteralPath $vswhere) {
  $installation = & $vswhere -latest -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
  $redistVersion = Get-ChildItem -LiteralPath (Join-Path $installation 'VC\Redist\MSVC') -Directory |
    Where-Object { $_.Name -match '^\d' } | Sort-Object Name -Descending | Select-Object -First 1
  if ($redistVersion) {
    $runtime = Get-ChildItem -LiteralPath (Join-Path $redistVersion.FullName 'x64') -Directory |
      Where-Object { $_.Name -like 'Microsoft.VC*.CRT' } | Select-Object -First 1
    if ($runtime) { Get-ChildItem -LiteralPath $runtime.FullName -Filter '*.dll' | Copy-Item -Destination $destination -Force }
  }
}
Copy-Item -LiteralPath (Join-Path $repoRoot 'README.md') -Destination $destination -Force
Copy-Item -LiteralPath (Join-Path $sourceRoot 'CHANGELOG.md') -Destination $destination -Force
Copy-Item -LiteralPath (Join-Path $sourceRoot 'THIRD_PARTY.md') -Destination $destination -Force
Copy-Item -LiteralPath (Join-Path $sourceRoot 'LICENSE') -Destination $destination -Force
Copy-Item -LiteralPath (Join-Path $sourceRoot 'licenses') -Destination $destination -Recurse -Force
Copy-Item -LiteralPath (Join-Path $sourceRoot '使用说明.txt') -Destination (Join-Path $destination '使用说明.txt') -Force
Write-Output "Application: $destination\lysia.exe"
