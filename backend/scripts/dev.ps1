param(
    [switch]$Fresh,
    [switch]$NoSeed
)

$ErrorActionPreference = 'Stop'

$Root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$Php = Join-Path $Root 'tools\php84\php.exe'
$Backend = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path

if (-not (Test-Path $Php)) {
    throw "PHP 8.4 introuvable dans $Php."
}

& (Join-Path $PSScriptRoot 'dev-postgres.ps1') start

$env:PATH = (Join-Path $Root 'tools\php84') + ';' + $env:PATH
Set-Location $Backend

if ($Fresh) {
    if ($NoSeed) {
        & $Php artisan migrate:fresh --no-interaction
    } else {
        & $Php artisan migrate:fresh --seed --no-interaction
    }
} else {
    & $Php artisan migrate --no-interaction
    if (-not $NoSeed) {
        & $Php artisan db:seed --no-interaction
    }
}

& $Php artisan serve --host=127.0.0.1 --port=8000
