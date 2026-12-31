<#
  Compila e executa a consulta de NF-e com a SEFAZ simulada.

  Cria um banco novo em lib\simulacao, com empresas e certificados ficticios.
  Usa do computador so o usuario e a senha do Firebird (bin\dbuser.dpapi e
  bin\dbpass.dpapi) e as bibliotecas de bin. Nao abre os bancos de bin nem os
  certificados reais, e nao acessa a rede.

    powershell -ExecutionPolicy Bypass -File tests\simulacao.ps1

  -Firebird: pasta do Firebird 5 de 32 bits; testa com ele embutido, sem
  servidor e sem senha. -Secrets: pasta dos dois arquivos .dpapi, se nao for bin.
#>
param([string]$Lazbuild = 'C:\lazarus\lazbuild.exe', [string]$LazbuildArgs = '', [string]$Firebird = '', [string]$Secrets = '')

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$out = Join-Path $root 'lib\simulacao'
if ($Firebird) { $out = "$out-embutido" }
if (-not $Secrets) { $Secrets = "$root\bin" }
$password = 'teste-ficticio'

New-Item -ItemType Directory -Force "$out\certificados" | Out-Null

$build = @('--build-all', "$PSScriptRoot\simulacao.lpi")
if ($LazbuildArgs) { $build = $LazbuildArgs.Split(' ') + $build }
& $Lazbuild @build | Out-File "$out\compilacao.log"
if ($LASTEXITCODE -ne 0) { throw "Falha ao compilar. Veja $out\compilacao.log" }
if ($Firebird) { Copy-Item "$root\lib\simulacao\simulacao.exe" $out -Force }

function New-TestCertificate([string]$Name, [string]$CNPJ) {
  $rsa = New-Object Security.Cryptography.RSACng 2048
  $request = New-Object Security.Cryptography.X509Certificates.CertificateRequest("CN=${Name}:$CNPJ", $rsa,
    [Security.Cryptography.HashAlgorithmName]::SHA256, [Security.Cryptography.RSASignaturePadding]::Pkcs1)
  $certificate = $request.CreateSelfSigned([DateTimeOffset](Get-Date).AddDays(-5), [DateTimeOffset](Get-Date).AddDays(300))
  [IO.File]::WriteAllBytes("$out\certificados\$CNPJ.pfx", $certificate.Export('Pfx', $password))
}

New-TestCertificate 'EMPRESA A' '11222333000181'
New-TestCertificate 'EMPRESA B' '99888777000100'

Remove-Item "$out\simulacao.fdb", "$out\versao2.fdb", "$out\copias", "$out\log", "$out\nfe" -Recurse -Force -ErrorAction SilentlyContinue
if ((Test-Path "$out\simulacao.fdb") -or (Test-Path "$out\versao2.fdb")) { throw 'O banco do teste anterior esta em uso.' }

Copy-Item "$root\bin\*.dll" $out -Force
Copy-Item "$root\bin\Schemas" $out -Recurse -Force
$server = 'localhost'
if ($Firebird) {
  $server = ''
  Copy-Item "$Firebird\*.dll", "$Firebird\firebird.msg", "$Firebird\icudt63l.dat", "$root\instalador\firebird.conf" $out -Force
  foreach ($name in 'plugins\engine13.dll', 'intl\fbintl.dll', 'intl\fbintl.conf') {
    New-Item -ItemType Directory -Force (Split-Path "$out\$name") | Out-Null
    Copy-Item "$Firebird\$name" "$out\$name" -Force
  }
}
[IO.File]::WriteAllText("$out\firebirdconnection.ini", "[Config]`r`nHostName=$server`r`n")

try {
  if (-not $Firebird) { Copy-Item "$Secrets\dbuser.dpapi", "$Secrets\dbpass.dpapi" $out -Force }
  & "$out\simulacao.exe" --all --format=plain
  $code = $LASTEXITCODE
}
finally {
  Remove-Item "$out\*.dpapi" -Force -ErrorAction SilentlyContinue
}

exit $code
