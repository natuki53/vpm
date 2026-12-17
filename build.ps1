[CmdletBinding()]
param(
    [string] $Catalog = (Join-Path $PSScriptRoot 'packages.json'),
    [string] $OutputDir = (Join-Path $PSScriptRoot 'dist'),
    [string] $LocalPackages
)
$ErrorActionPreference = 'Stop'
$site = 'https://natuki53.github.io/vpm/'
$sources = Get-Content -LiteralPath $Catalog -Raw | ConvertFrom-Json -AsHashtable
$packages = [ordered]@{}
$stable = '(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)'
$headers = @{Accept = 'application/vnd.github+json'}
if ($env:GH_TOKEN) { $headers.Authorization = "Bearer $env:GH_TOKEN" }

function Add-Version([string] $Archive, [string] $Version, [string] $Digest) {
    $sha = (Get-FileHash -LiteralPath $Archive -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($Digest -and $Digest -cne "sha256:$sha") { throw "Invalid digest for $id $Version" }
    $zip = [System.IO.Compression.ZipFile]::OpenRead($Archive)
    try {
        $files = @($zip.Entries | Where-Object Name -eq 'package.json')
        if ($files.Count -ne 1 -or $files[0].FullName -cne 'package.json' -or $files[0].Length -gt 1MB) {
            throw "Expected one package.json in the ZIP root for $id"
        }
        $reader = [System.IO.StreamReader]::new($files[0].Open())
        try { $m = $reader.ReadToEnd() | ConvertFrom-Json -AsHashtable } finally { $reader.Dispose() }
    } finally { $zip.Dispose() }
    if ($m.name -cne $id -or $m.version -cne $Version -or !$m.displayName -or $versions.Contains($Version)) {
        throw "Unexpected package ID, version or duplicate for $id $Version"
    }
    $item = [ordered]@{}
    foreach ($key in 'name','version','displayName','description','unity','unityRelease','author','license','keywords','dependencies','vpmDependencies','legacyPackages','legacyFolders','legacyFiles','hideInEditor','samples','changelogUrl','documentationUrl','licensesUrl','vrc-get') {
        if ($m.Contains($key)) { $item[$key] = $m[$key] }
    }
    $item.url = "$repoUrl/releases/download/v$Version/$id-$Version.zip"
    $item.zipSHA256 = $sha
    if (!$item.documentationUrl) { $item.documentationUrl = "$repoUrl/tree/v$Version#readme" }
    if (!$item.changelogUrl) { $item.changelogUrl = "$repoUrl/releases/tag/v$Version" }
    $versions[$Version] = $item
}

function Read-Releases {
    $page = 1
    do {
        $releases = Invoke-RestMethod "https://api.github.com/repos/natuki53/$source/releases?per_page=100&page=$page" -Headers $headers -MaximumRetryCount 2
        foreach ($release in $releases) {
            if ($release.draft -or $release.prerelease -or $release.tag_name -cnotmatch "^v$stable$") { continue }
            $version = $release.tag_name.Substring(1)
            $name = "$id-$version.zip"
            $assets = @($release.assets | Where-Object name -CEQ $name)
            if ($assets.Count -ne 1) { throw "Missing $name in $source v$version" }
            $file = Join-Path $temp.FullName $name
            # Always use the public release URL, without GitHub credentials.
            Invoke-WebRequest "$repoUrl/releases/download/v$version/$name" -OutFile $file -MaximumRetryCount 2
            Add-Version $file $version $assets[0].digest
        }
        $page++
    } while ($releases.Count -eq 100)
}

if ($sources -isnot [System.Collections.IDictionary] -or !$sources.Count) { throw 'Empty package catalog' }
$temp = [System.IO.Directory]::CreateTempSubdirectory('natuki53-vpm-')
try {
    foreach ($id in $sources.Keys) {
        $source = $sources[$id]
        if ($id -cnotmatch '^[a-z0-9][a-z0-9_-]*(\.[a-z0-9_-]+)+$' -or $source -isnot [string] -or
            $source -cnotmatch '^[A-Za-z0-9][A-Za-z0-9_.-]*$') { throw 'Invalid package catalog entry' }
        $repoUrl = "https://github.com/natuki53/$source"
        $versions = [ordered]@{}
        if ($LocalPackages) {
            foreach ($file in Get-ChildItem -LiteralPath $LocalPackages -File -Filter "$id-*.zip" | Sort-Object Name) {
                if ($file.Name -cmatch "^$([regex]::Escape($id))-($stable)\.zip$") { Add-Version $file.FullName $Matches[1] '' }
            }
        } else {
            Read-Releases
        }
        if (!$versions.Count) { throw "No stable releases for $id" }
        $packages[$id] = @{ versions = $versions }
    }
} finally { $temp.Delete($true) }

$listing = [ordered]@{ name = 'natuki53'; id = 'io.github.natuki53.vpm'; url = "$($site)index.json"; author = 'natuki53'; packages = $packages }
New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
$listing | ConvertTo-Json -Depth 32 | Set-Content (Join-Path $OutputDir 'index.json') -Encoding utf8
Copy-Item -LiteralPath "$PSScriptRoot/index.html" -Destination $OutputDir
