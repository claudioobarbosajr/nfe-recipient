<#
  Builds and runs the NF-e query against a simulated SEFAZ.

  Creates a new database in lib\simulation, with fictitious enterprises and
  certificates. From the computer it uses only the Firebird user and password
  (bin\dbuser.dpapi and bin\dbpass.dpapi) and the libraries in bin. It does not
  open the databases in bin or the real certificates, and does not use the network.

    powershell -ExecutionPolicy Bypass -File tests\simulation.ps1

  -Firebird: folder of the 32-bit Firebird 5; tests with it embedded, without a
  server or a password. -Secrets: folder of the two .dpapi files, if it is not bin.
#>
param([string]$Lazbuild = 'C:\lazarus\lazbuild.exe', [string]$LazbuildArgs = '', [string]$Firebird = '', [string]$Secrets = '')

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$out = Join-Path $root 'lib\simulation'
if ($Firebird) { $out = "$out-embedded" }
if (-not $Secrets) { $Secrets = "$root\bin" }
$password = 'fictitious-test'

New-Item -ItemType Directory -Force "$out\certificates" | Out-Null

$build = @('--build-all', "$PSScriptRoot\simulation.lpi")
if ($LazbuildArgs) { $build = $LazbuildArgs.Split(' ') + $build }
& $Lazbuild @build | Out-File "$out\build.log"
if ($LASTEXITCODE -ne 0) { throw "Build failed. See $out\build.log" }
if ($Firebird) { Copy-Item "$root\lib\simulation\simulation.exe" $out -Force }

function New-TestCertificate([string]$Name, [string]$CNPJ) {
  $rsa = New-Object Security.Cryptography.RSACng 2048
  $request = New-Object Security.Cryptography.X509Certificates.CertificateRequest("CN=${Name}:$CNPJ", $rsa,
    [Security.Cryptography.HashAlgorithmName]::SHA256, [Security.Cryptography.RSASignaturePadding]::Pkcs1)
  $certificate = $request.CreateSelfSigned([DateTimeOffset](Get-Date).AddDays(-5), [DateTimeOffset](Get-Date).AddDays(300))
  [IO.File]::WriteAllBytes("$out\certificates\$CNPJ.pfx", $certificate.Export('Pfx', $password))
}

New-TestCertificate 'EMPRESA A' '11222333000181'
New-TestCertificate 'EMPRESA B' '99888777000100'

Remove-Item "$out\simulation.fdb", "$out\version*.fdb", "$out\version*.fbk", "$out\backups", "$out\log", "$out\nfe" -Recurse -Force -ErrorAction SilentlyContinue
if ((Test-Path "$out\simulation.fdb") -or (Test-Path "$out\version*.fdb")) { throw 'The database of the previous test is in use.' }

Copy-Item "$root\bin\*.dll" $out -Force
Copy-Item "$root\bin\Schemas" $out -Recurse -Force
$server = 'localhost'
if ($Firebird) {
  $server = ''
  Copy-Item "$Firebird\*.dll", "$Firebird\firebird.msg", "$Firebird\icudt63l.dat", "$root\installer\firebird.conf" $out -Force
  foreach ($name in 'plugins\engine13.dll', 'intl\fbintl.dll', 'intl\fbintl.conf') {
    New-Item -ItemType Directory -Force (Split-Path "$out\$name") | Out-Null
    Copy-Item "$Firebird\$name" "$out\$name" -Force
  }
}
[IO.File]::WriteAllText("$out\firebirdconnection.ini", "[Config]`r`nHostName=$server`r`n")

try {
  if (-not $Firebird) { Copy-Item "$Secrets\dbuser.dpapi", "$Secrets\dbpass.dpapi" $out -Force }
  & "$out\simulation.exe" --all --format=plain
  $code = $LASTEXITCODE
}
finally {
  Remove-Item "$out\*.dpapi" -Force -ErrorAction SilentlyContinue
}

exit $code
