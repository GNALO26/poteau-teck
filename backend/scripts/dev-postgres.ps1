param(
    [ValidateSet('init', 'start', 'stop', 'restart', 'status')]
    [string]$Action = 'start'
)

$ErrorActionPreference = 'Stop'

$Root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$Pg = Join-Path $Root 'tools\pgsql'
$Data = Join-Path $Root 'data\pg'
$Log = Join-Path $Root 'data\pg.log'
$Port = 5433

function Start-Pg {
    if (-not (Test-Path (Join-Path $Pg 'bin\pg_ctl.exe'))) {
        throw "PostgreSQL portable introuvable dans $Pg. Installez les binaires dans tools\pgsql."
    }

    if (-not (Test-Path (Join-Path $Data 'PG_VERSION'))) {
        New-Item -ItemType Directory -Force (Join-Path $Root 'data') | Out-Null
        & (Join-Path $Pg 'bin\initdb.exe') -D $Data -U postgres -A trust -E UTF8 --locale=C
    }

    $status = & (Join-Path $Pg 'bin\pg_ctl.exe') -D $Data status 2>&1
    if ($LASTEXITCODE -ne 0) {
        & (Join-Path $Pg 'bin\pg_ctl.exe') -D $Data -o "-p $Port" -l $Log start
        Start-Sleep -Seconds 2
    }

    if (-not ((& (Join-Path $Pg 'bin\psql.exe') -p $Port -U postgres -d postgres -tAc "SELECT 1 FROM pg_database WHERE datname = 'poteau_teck'") -match '1')) {
        & (Join-Path $Pg 'bin\createdb.exe') -p $Port -U postgres poteau_teck
    }

    if (-not ((& (Join-Path $Pg 'bin\psql.exe') -p $Port -U postgres -d postgres -tAc "SELECT 1 FROM pg_database WHERE datname = 'poteau_teck_test'") -match '1')) {
        & (Join-Path $Pg 'bin\createdb.exe') -p $Port -U postgres poteau_teck_test
    }

    Write-Output "PostgreSQL écoute sur 127.0.0.1:$Port (base poteau_teck)."
}

function Stop-Pg {
    if (Test-Path (Join-Path $Data 'PG_VERSION')) {
        & (Join-Path $Pg 'bin\pg_ctl.exe') -D $Data stop -m fast
    }
}

switch ($Action) {
    'init' { Start-Pg }
    'start' { Start-Pg }
    'stop' { Stop-Pg }
    'restart' { Stop-Pg; Start-Pg }
    'status' { & (Join-Path $Pg 'bin\pg_ctl.exe') -D $Data status }
}
