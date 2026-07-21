[CmdletBinding()]
param(
  [string]$BackendEnvFile = (Join-Path $PSScriptRoot 'backend\.env'),
  [string]$FrontendEnvFile = (Join-Path $PSScriptRoot 'frontend\.env')
)

$ErrorActionPreference = 'Stop'

function Read-DotEnv {
  param([string]$Path)

  if (-not (Test-Path -LiteralPath $Path)) {
    throw "Fichier env introuvable: $Path."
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
    $value = $parts[1].Trim().Trim('"').Trim("'")
    $values[$key] = $value
  }

  return $values
}

# 1. Lecture des configurations
$backendConfig = Read-DotEnv -Path $BackendEnvFile
$backendPort = $backendConfig['PORT']
if ([string]::IsNullOrWhiteSpace($backendPort)) {
  $backendPort = "4000"
}

$frontendConfig = Read-DotEnv -Path $FrontendEnvFile
$frontendPort = $frontendConfig['FRONTEND_WEB_PORT']
if ([string]::IsNullOrWhiteSpace($frontendPort)) {
  $frontendPort = "3000"
}

$apiBaseUrl = $frontendConfig['API_BASE_URL']
if ([string]::IsNullOrWhiteSpace($apiBaseUrl)) {
  $apiBaseUrl = "http://localhost:$backendPort/api"
}

Write-Host "==========================================================" -ForegroundColor Green
Write-Host "    DEMARRAGE SIMULTANE DU COMPLET DU SYSTEME RESOLVA     " -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor Green
Write-Host "Backend  : Port $backendPort (API: $apiBaseUrl)" -ForegroundColor Cyan
Write-Host "Frontend : Port $frontendPort (Web: http://localhost:$frontendPort)" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Green

# 2. Lancement du Backend dans une nouvelle fenêtre
Write-Host "Lancement du Backend..." -ForegroundColor Yellow
$backendCommand = "Set-Location '$PSScriptRoot\backend'; npm run dev"
Start-Process powershell.exe -ArgumentList '-NoExit', '-Command', $backendCommand | Out-Null

# 3. Lancement du Frontend dans une nouvelle fenêtre
Write-Host "Lancement du Frontend..." -ForegroundColor Yellow
$frontendCommand = "Set-Location '$PSScriptRoot\frontend'; .\tool\run_web.ps1"
Start-Process powershell.exe -ArgumentList '-NoExit', '-Command', $frontendCommand | Out-Null

Write-Host "Les deux services ont ete lances dans des fenetres separees !" -ForegroundColor Green
Write-Host "Vous pouvez suivre les logs directement dans ces fenetres." -ForegroundColor Green
