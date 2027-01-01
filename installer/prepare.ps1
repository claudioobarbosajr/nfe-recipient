param(
  [Parameter(Mandatory = $true)][string]$Firebird,
  [string]$Lazbuild = 'C:\lazarus\lazbuild.exe',
  [string]$Strip = 'C:\lazarus\fpc\3.2.2\bin\i386-win32\strip.exe',
  [string]$LazbuildArgs = ''
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$out = Join-Path $root 'lib\installer'
$build = "$out\source"
$package = "$out\package"

foreach ($folder in $build, $package) {
  if (Test-Path $folder) { Remove-Item $folder -Recurse -Force }
  New-Item -ItemType Directory -Force $folder | Out-Null
}

# Builds a copy: the project writes to bin, which may be an installation in use.
Copy-Item "$root\src", "$root\sql" $build -Recurse
$arguments = @('--build-all', "$build\src\nferecipient.lpi")
if ($LazbuildArgs) { $arguments = $LazbuildArgs.Split(' ') + $arguments }
& $Lazbuild @arguments | Out-File "$out\build.log"
if ($LASTEXITCODE -ne 0) { throw "Build failed. See $out\build.log" }

$expected = @('NFeRecipient.exe')
Copy-Item "$build\bin\NFeRecipient.exe" $package
& $Strip "$package\NFeRecipient.exe"
if ($LASTEXITCODE -ne 0) { throw 'Failed to strip the debug information.' }

$program = [Text.Encoding]::GetEncoding(28591).GetString([IO.File]::ReadAllBytes("$package\NFeRecipient.exe"))
foreach ($text in 'CREATE TABLE NFE_CANCELLATION (', 'ALTER TABLE NFE_MANIFEST ADD ORIGINAL_XML', 'ALTER COLUMN CIENCIA_REASON TO ACKNOWLEDGMENT_REASON') {
  if (-not $program.Contains($text)) { throw 'The executable does not have the database scripts.' }
}

function Test-X86([string]$FileName) {
  $bytes = [IO.File]::ReadAllBytes($FileName)
  [BitConverter]::ToUInt16($bytes, [BitConverter]::ToInt32($bytes, 60) + 4) -eq 0x14c
}

$client = Join-Path $Firebird 'fbclient.dll'
if (-not (Test-Path $client)) { throw "There is no fbclient.dll in $Firebird" }
if (-not (Test-X86 $client)) { throw 'Firebird must be the 32-bit one.' }
$version = (Get-Item $client).VersionInfo
if ($version.FileMajorPart -ne 5) { throw 'Use Firebird 5.' }

foreach ($name in 'fbclient.dll', 'firebird.msg', 'ib_util.dll', 'icudt63.dll', 'icudt63l.dat', 'icuin63.dll', 'icuuc63.dll',
  'msvcp140.dll', 'vcruntime140.dll', 'zlib1.dll', 'plugins\engine13.dll', 'intl\fbintl.dll', 'intl\fbintl.conf',
  'tzdata\ids.dat', 'tzdata\metaZones.res', 'tzdata\timezoneTypes.res', 'tzdata\windowsZones.res', 'tzdata\zoneinfo64.res',
  'IPLicense.txt', 'IDPLicense.txt') {
  $target = Join-Path $package $name
  New-Item -ItemType Directory -Force (Split-Path $target) | Out-Null
  Copy-Item "$Firebird\$name" $target
  $expected += $name
}
Copy-Item "$PSScriptRoot\firebird.conf" $package
$expected += 'firebird.conf'

New-Item -ItemType Directory -Force "$package\licenses" | Out-Null
foreach ($name in 'README.txt', 'NFeRecipient-Apache-2.0.txt', 'LGPL-2.0.txt', 'LGPL-2.1.txt', 'Lazarus-modifiedLGPL.txt',
  'ICU-63.1.txt', 'OpenSSL-1.0.2q.txt', 'OpenSSL-1.1.1j.txt', 'libxml2.txt', 'libxslt-libexslt.txt', 'zlib.txt') {
  Copy-Item "$PSScriptRoot\licenses\$name" "$package\licenses\$name"
  $expected += "licenses\$name"
}

foreach ($line in Get-Content "$PSScriptRoot\files.txt") {
  if (-not $line.Trim() -or $line.StartsWith('#')) { continue }
  if (-not $line.StartsWith('bin/')) { throw "Unexpected line in files.txt: $line" }
  $relative = $line.Substring(4).Replace('/', '\')
  $target = Join-Path $package $relative
  New-Item -ItemType Directory -Force (Split-Path $target) | Out-Null
  Copy-Item (Join-Path "$root\bin" $relative) $target
  $expected += $relative
}

$found = @(Get-ChildItem $package -Recurse -File | ForEach-Object { $_.FullName.Substring($package.Length + 1) })
$difference = @(Compare-Object ($expected | Sort-Object) ($found | Sort-Object))
if ($difference.Count -gt 0) { throw "Files different from the list: $($difference.InputObject -join ', ')" }

$allowed = '^(NFeRecipient\.exe|firebird\.(msg|conf)|icudt63l\.dat|I(D)?PLicense\.txt|licenses\\[\w.-]+\.txt|[^\\]+\.dll|plugins\\engine13\.dll|intl\\fbintl\.(dll|conf)|tzdata\\\w+\.(dat|res)|Schemas\\([^\\]+\\)*[^\\]+\.xsd)$'
$forbidden = @($found | Where-Object { $_ -notmatch $allowed })
if ($forbidden.Count -gt 0) { throw "File type not allowed in the installer: $($forbidden -join ', ')" }

$found | Sort-Object | ForEach-Object { "$((Get-FileHash "$package\$_").Hash)  $_" } | Set-Content "$out\contents.txt" -Encoding ASCII
"Package checked: $($found.Count) files. List with hashes in $out\contents.txt"
"Embedded Firebird: $($version.FileVersion)"

$iscc = @("${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe", "$env:ProgramFiles\Inno Setup 6\ISCC.exe",
  "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) {
  Write-Warning 'Inno Setup 6 is not installed: the installer was not built.'
  exit 0
}
& $iscc "$PSScriptRoot\nferecipient.iss"
exit $LASTEXITCODE
