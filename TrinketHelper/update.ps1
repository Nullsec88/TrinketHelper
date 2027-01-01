# Trinket Helper updater. Started by "Update Trinket Helper.cmd".
# It asks GitHub for the newest release, checks the download, and replaces the
# files in this folder. Settings live elsewhere (in WTF) and are never touched.
param(
    [Parameter(Mandatory = $true)][string]$Folder,
    [string]$Api = 'https://api.github.com/repos/Nullsec88/TrinketHelper/releases/latest'
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

function Get-TocVersion([string]$dir) {
    $toc = Join-Path $dir 'TrinketHelper.toc'
    if (-not (Test-Path -LiteralPath $toc)) { return $null }
    foreach ($line in Get-Content -LiteralPath $toc) {
        if ($line -match '^##\s*Version:\s*(\d+\.\d+\.\d+)\s*$') { return [version]$Matches[1] }
    }
    return $null
}

$work = $null
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $Folder = (Resolve-Path -LiteralPath $Folder).ProviderPath.TrimEnd('\', '/')
    $have = Get-TocVersion $Folder
    if (-not $have) { throw "This isn't the Trinket Helper folder: $Folder" }
    if (Test-Path -LiteralPath (Join-Path $Folder '.git')) { throw 'This folder is a git checkout. Use git pull instead.' }
    Write-Host "You have Trinket Helper $have. Looking for a newer one..."

    $headers = @{ 'User-Agent' = 'TrinketHelper-Updater'; 'Accept' = 'application/vnd.github+json' }
    $release = Invoke-RestMethod -Uri $Api -Headers $headers -UseBasicParsing
    if ("$($release.tag_name)" -notmatch '^v?(\d+\.\d+\.\d+)$') { throw "GitHub's answer had no version in it." }
    $new = [version]$Matches[1]
    if ($new -le $have) {
        Write-Host "You already have the newest version." -ForegroundColor Green
        exit 0
    }
    $asset = $release.assets | Where-Object { $_.name -eq "TrinketHelper-$new.zip" } | Select-Object -First 1
    if (-not $asset) { throw "Version $new has no download yet. Try again in a few minutes." }

    Write-Host "Downloading $new..."
    $work = Join-Path ([IO.Path]::GetTempPath()) ('TrinketHelper-' + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $work | Out-Null
    $zip = Join-Path $work 'new.zip'
    Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $zip -Headers @{ 'User-Agent' = 'TrinketHelper-Updater' } -UseBasicParsing
    if ($asset.size -and (Get-Item -LiteralPath $zip).Length -ne $asset.size) { throw 'The download was cut short. Nothing was changed.' }
    if ("$($asset.digest)" -match '^sha256:([0-9a-fA-F]{64})$') {
        $want = $Matches[1]
        if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $want) { throw "The download doesn't match what GitHub has. Nothing was changed." }
    }
    Expand-Archive -LiteralPath $zip -DestinationPath (Join-Path $work 'new')
    $from = Join-Path (Join-Path $work 'new') 'TrinketHelper'
    if ((Get-TocVersion $from) -ne $new) { throw "The download isn't Trinket Helper $new. Nothing was changed." }

    Write-Host 'Installing...'
    $names = @{}
    foreach ($file in Get-ChildItem -LiteralPath $from -Recurse -File) {
        $name = $file.FullName.Substring($from.Length + 1)
        $names[$name] = $true
        if ($name -eq 'TrinketHelper.toc') { continue } # last, so a stopped update can simply be run again
        $to = Join-Path $Folder $name
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $to) | Out-Null
        Copy-Item -LiteralPath $file.FullName -Destination $to -Force
    }
    # Pictures and fonts the new version no longer uses.
    $art = Join-Path $Folder 'art'
    foreach ($file in Get-ChildItem -LiteralPath $art -File) {
        if (-not $names.ContainsKey((Join-Path 'art' $file.Name))) { Remove-Item -LiteralPath $file.FullName -Force }
    }
    Copy-Item -LiteralPath (Join-Path $from 'TrinketHelper.toc') -Destination (Join-Path $Folder 'TrinketHelper.toc') -Force

    Write-Host "Done. You now have Trinket Helper $new." -ForegroundColor Green
    if (Get-Process -Name 'Wow*' -ErrorAction SilentlyContinue) {
        Write-Host 'World of Warcraft is running. Exit it fully and start it again to see the new version.' -ForegroundColor Yellow
    }
    Write-Host "What's new: https://github.com/Nullsec88/TrinketHelper/releases/latest"
}
catch {
    Write-Host "The update didn't work: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host 'You can always download it by hand: https://github.com/Nullsec88/TrinketHelper/releases/latest'
    exit 1
}
finally {
    if ($work -and (Test-Path -LiteralPath $work)) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
}
