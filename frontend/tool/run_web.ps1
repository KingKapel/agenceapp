[CmdletBinding()]
param(
  [string]$EnvFile = (Join-Path $PSScriptRoot '..\.env'),
  [string]$Device = 'chrome',
  [switch]$PrintCommand,
  [Parameter(ValueFromRemainingArguments = $true)]
  [string[]]$FlutterArgs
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
    if ($parts.Count -ne 2) {
      continue
    }

    $key = $parts[0].Trim()
    $value = $parts[1].Trim()

    if ($value.Length -ge 2) {
      $first = $value.Substring(0, 1)
      $last = $value.Substring($value.Length - 1, 1)
      if (($first -eq '"' -and $last -eq '"') -or ($first -eq "'" -and $last -eq "'")) {
        $value = $value.Substring(1, $value.Length - 2)
      }
    }

    $values[$key] = $value
  }

  return $values
}

$config = Read-DotEnv -Path $EnvFile
$frontendWebPort = $config['FRONTEND_WEB_PORT']
$apiBaseUrl = $config['API_BASE_URL']

if ([string]::IsNullOrWhiteSpace($frontendWebPort)) {
  throw 'FRONTEND_WEB_PORT est absent de frontend\.env.'
}

$parsedPort = 0
if (-not [int]::TryParse($frontendWebPort, [ref]$parsedPort) -or $parsedPort -lt 1 -or $parsedPort -gt 65535) {
  throw "FRONTEND_WEB_PORT doit etre un port valide entre 1 et 65535. Valeur recue: $frontendWebPort"
}

if ([string]::IsNullOrWhiteSpace($apiBaseUrl)) {
  throw 'API_BASE_URL est absent de frontend\.env.'
}

$apiUri = $null
if (-not [System.Uri]::TryCreate($apiBaseUrl, [System.UriKind]::Absolute, [ref]$apiUri)) {
  throw "API_BASE_URL doit etre une URL absolue. Valeur recue: $apiBaseUrl"
}

$frontendDir = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$commandArgs = @(
  'run',
  '-d',
  $Device,
  "--web-port=$parsedPort",
  "--dart-define=API_BASE_URL=$apiBaseUrl"
)

if ($FlutterArgs) {
  $commandArgs += $FlutterArgs
}

Write-Host "Frontend: http://localhost:$parsedPort"
Write-Host "API: $apiBaseUrl"

if ($PrintCommand) {
  Write-Host ("flutter " + ($commandArgs -join ' '))
  exit 0
}

Push-Location $frontendDir
try {
  & flutter @commandArgs
} finally {
  Pop-Location
}