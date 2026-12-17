$ErrorActionPreference = 'Stop'
$dir = [IO.Directory]::CreateTempSubdirectory('vpm-test-')
try {
    $catalog = Join-Path $dir.FullName 'packages.json'
    $output = Join-Path $dir.FullName 'site'
    $manifest = Join-Path $dir.FullName 'package.json'
    '{"com.example.one":"One","com.example.two":"Two"}' | Set-Content $catalog
    function Write-TestZip([string]$Id, [string]$Version, [string]$ManifestId = $Id) {
        $file = Join-Path $dir.FullName "$Id-$Version.zip"
        @{name=$ManifestId; version=$Version; displayName=$Id; vpmDependencies=@{'com.example.base'='>=1.0.0'}} |
            ConvertTo-Json | Set-Content -LiteralPath $manifest
        Compress-Archive -LiteralPath $manifest -DestinationPath $file -Force
    }
    function Build-TestList {
        & "$PSScriptRoot/build.ps1" -Catalog $catalog -LocalPackages $dir.FullName -OutputDir $output
    }
    Write-TestZip com.example.one 0.1.0
    Write-TestZip com.example.one 0.2.0
    Write-TestZip com.example.one 0.3.0-beta.1
    Write-TestZip com.example.two 1.0.0
    Write-TestZip com.example.other 1.0.0
    Build-TestList
    $list = Get-Content "$output/index.json" -Raw | ConvertFrom-Json -AsHashtable
    $v = $list.packages['com.example.one'].versions
    $entry = $list.packages['com.example.two'].versions['1.0.0']
    if ($list.name -cne 'natuki53' -or $list.packages.Count -ne 2 -or $v.Count -ne 2 -or
        !$v['0.1.0'] -or !$v['0.2.0'] -or $entry.vpmDependencies['com.example.base'] -ne '>=1.0.0' -or
        $entry.url -cne 'https://github.com/natuki53/Two/releases/download/v1.0.0/com.example.two-1.0.0.zip' -or
        $entry.zipSHA256 -ne (Get-FileHash "$($dir.FullName)/com.example.two-1.0.0.zip").Hash) {
        throw 'Unexpected package, URL, dependencies or digest'
    }
    Write-TestZip com.example.two 1.0.0 com.example.fake
    $rejected = $false
    try { Build-TestList } catch { if ($_.Exception.Message -notlike 'Unexpected package ID*') { throw }; $rejected = $true }
    if (!$rejected) { throw 'Package ID mismatch accepted' }
    'VPM catalog tests passed'
} finally { $dir.Delete($true) }
