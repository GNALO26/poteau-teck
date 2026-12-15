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

& (Join-Path $PSScriptRoot 'dev-mongo.ps1') start

$env:PATH = (Join-Path $Root 'tools\php84') + ';' + $env:PATH
Set-Location $Backend

$arguments = @('poteau:setup', '--no-interaction')
if ($Fresh) { $arguments += '--fresh' }
if ($NoSeed) { $arguments += '--no-seed' }

& $Php artisan @arguments

& $Php artisan serve --host=127.0.0.1 --port=8000
