[CmdletBinding()]
param(
  [string]$EnvFile = (Join-Path $PSScriptRoot '..\.env'),
  [string]$WebDevice = 'chrome',
  [Parameter(Mandatory = $true)]
  [string]$MobileDevice,
  [string]$MobileApiBaseUrl,
  [switch]$PrintCommand
)

$ErrorActionPreference = 'Stop'

function Read-DotEnv {
  param([string]$Path)

  if (-not (Test-Path -LiteralPath $Path)) {
    throw "Fichier env introuvable: $Path. Copiez frontend\.env.example vers frontend\.env."
  }

  $values = @{}
  foreach ($line in Get-Content -LiteralPath $Path) {
    $trimmed = $line.Trim()
    if ($trimmed.Length -eq 0 -or $trimmed.StartsWith('#')) {
      continue
    }

    $parts = $trimmed -split '=', 2
    if ($parts.Count -eq 2) {
      $values[$parts[0].Trim()] = $parts[1].Trim().Trim('"').Trim("'")
    }
  }

  return $values
}

function ConvertTo-PowerShellLiteral {
  param([string]$Value)

  return "'" + $Value.Replace("'", "''") + "'"
}

function Get-HostLanApiBaseUrl {
  $defaultRoute = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction Stop |
    Sort-Object RouteMetric |
    Select-Object -First 1
  $address = Get-NetIPAddress -AddressFamily IPv4 -InterfaceIndex $defaultRoute.InterfaceIndex -ErrorAction Stop |
    Where-Object {
      $_.AddressState -eq 'Preferred' -and
      -not $_.SkipAsSource -and
      $_.IPAddress -notlike '169.254.*'
    } |
    Select-Object -First 1 -ExpandProperty IPAddress

  if ([string]::IsNullOrWhiteSpace($address)) {
    throw 'Adresse IPv4 LAN introuvable. Indiquez -MobileApiBaseUrl manuellement.'
  }

  return "http://${address}:4000/api"
}

$config = Read-DotEnv -Path $EnvFile
$webPort = $config['FRONTEND_WEB_PORT']
$webApiBaseUrl = $config['API_BASE_URL']

if ([string]::IsNullOrWhiteSpace($webPort) -or [string]::IsNullOrWhiteSpace($webApiBaseUrl)) {
  throw 'FRONTEND_WEB_PORT et API_BASE_URL doivent etre definis dans frontend\.env.'
}

if ([string]::IsNullOrWhiteSpace($MobileApiBaseUrl)) {
  $MobileApiBaseUrl = if ($config['MOBILE_API_BASE_URL']) {
    $config['MOBILE_API_BASE_URL']
  } else {
    Get-HostLanApiBaseUrl
  }
}

foreach ($apiBaseUrl in @($webApiBaseUrl, $MobileApiBaseUrl)) {
  $uri = $null
  if (-not [System.Uri]::TryCreate($apiBaseUrl, [System.UriKind]::Absolute, [ref]$uri)) {
    throw "URL API invalide: $apiBaseUrl"
  }
}

$frontendDir = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$devices = (& flutter devices --machine | ConvertFrom-Json)
if (-not ($devices | Where-Object { $_.id -eq $MobileDevice })) {
  throw "Appareil mobile introuvable: $MobileDevice. Reconnectez-le, activez le debogage USB, puis consultez 'flutter devices'."
}

$webArguments = @('run', '-d', $WebDevice, "--web-port=$webPort", "--dart-define=API_BASE_URL=$webApiBaseUrl")
$mobileArguments = @('run', '-d', $MobileDevice, "--dart-define=API_BASE_URL=$MobileApiBaseUrl")

Write-Host "Web    ($WebDevice): http://localhost:$webPort -> $webApiBaseUrl"
Write-Host "Mobile ($MobileDevice): $MobileApiBaseUrl"

if ($PrintCommand) {
  Write-Host ('flutter ' + ($webArguments -join ' '))
  Write-Host ('flutter ' + ($mobileArguments -join ' '))
  exit 0
}

foreach ($arguments in @($webArguments, $mobileArguments)) {
  $command = "Set-Location $(ConvertTo-PowerShellLiteral $frontendDir); flutter " + (($arguments | ForEach-Object { ConvertTo-PowerShellLiteral $_ }) -join ' ')
  Start-Process powershell.exe -ArgumentList '-NoExit', '-Command', $command | Out-Null
}