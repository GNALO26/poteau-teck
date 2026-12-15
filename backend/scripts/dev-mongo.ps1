param(
    [ValidateSet('init', 'start', 'stop', 'restart', 'status')]
    [string]$Action = 'start'
)

$ErrorActionPreference = 'Stop'

$Root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$Php = Join-Path $Root 'tools\php84\php.exe'
$Mongod = 'C:\Program Files\MongoDB\Server\8.0\bin\mongod.exe'
$Data = Join-Path $Root 'data\mongo'
$Log = Join-Path $Root 'data\mongo.log'
$Port = 27018

function Test-MongoPort {
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $async = $client.BeginConnect('127.0.0.1', $Port, $null, $null)
        if (-not $async.AsyncWaitHandle.WaitOne(500)) { return $false }
        $client.EndConnect($async)
        return $true
    } catch {
        return $false
    } finally {
        $client.Close()
    }
}

function Start-Mongo {
    if (-not (Test-Path $Mongod)) {
        throw "MongoDB 8.0 introuvable dans $Mongod."
    }

    if (-not (Test-Path $Php)) {
        throw "PHP 8.4 introuvable dans $Php."
    }

    New-Item -ItemType Directory -Force $Data | Out-Null
    New-Item -ItemType Directory -Force (Split-Path $Log) | Out-Null

    if (-not (Test-MongoPort)) {
        Start-Process -FilePath $Mongod -WindowStyle Hidden -ArgumentList @(
            '--dbpath', $Data,
            '--port', "$Port",
            '--bind_ip', '127.0.0.1',
            '--replSet', 'rs0',
            '--logpath', $Log,
            '--logappend'
        )

        $ready = $false
        for ($i = 0; $i -lt 40; $i++) {
            if (Test-MongoPort) { $ready = $true; break }
            Start-Sleep -Milliseconds 500
        }
        if (-not $ready) {
            throw "MongoDB n'a pas démarré sur 127.0.0.1:$Port. Voir $Log."
        }
    }

    & $Php (Join-Path $PSScriptRoot 'mongo-init-replica.php')
    if ($LASTEXITCODE -ne 0) {
        throw "Initialisation du replica set MongoDB échouée."
    }

    Write-Output "MongoDB écoute sur 127.0.0.1:$Port (replica set rs0, base poteau_teck)."
}

function Stop-Mongo {
    $processes = Get-CimInstance Win32_Process -Filter "Name = 'mongod.exe'" |
        Where-Object { $_.CommandLine -and ($_.CommandLine -like "*$Data*" -or $_.CommandLine -like "*--port $Port*") }

    foreach ($process in $processes) {
        Stop-Process -Id $process.ProcessId -Force
    }

    if ($processes) {
        Write-Output 'MongoDB arrêté.'
    } else {
        Write-Output 'Aucun MongoDB local en cours.'
    }
}

switch ($Action) {
    'init' { Start-Mongo }
    'start' { Start-Mongo }
    'stop' { Stop-Mongo }
    'restart' { Stop-Mongo; Start-Sleep -Seconds 1; Start-Mongo }
    'status' {
        if (Test-MongoPort) {
            Write-Output "MongoDB répond sur 127.0.0.1:$Port."
        } else {
            Write-Output "MongoDB ne répond pas sur 127.0.0.1:$Port."
        }
    }
}
