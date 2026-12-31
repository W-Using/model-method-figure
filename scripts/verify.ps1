#Requires -Version 5.1
# 用途：离线校验技能资源和图纸；显式指定 -Visio 时在新目录验证原生绘图及导出。
[CmdletBinding(DefaultParameterSetName='Offline')]
param(
    [Parameter(Mandatory, ParameterSetName='Native')][switch]$Visio,
    [Parameter(Mandatory, ParameterSetName='Native')][ValidateNotNullOrEmpty()][string]$OutputDirectory
)
Set-StrictMode -Version 3
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$tool=Join-Path $PSScriptRoot 'visio.ps1'
$entry=Get-Content -LiteralPath (Join-Path $root 'SKILL.md') -Encoding UTF8 -Raw
if ($entry -cnotmatch '(?m)^name: model-method-figure\r?$' -or (Split-Path -Leaf $root) -cne 'model-method-figure') {
    throw 'Keep the complete skill in a folder named model-method-figure.'
}
if ($entry -cnotmatch '(?m)^  version: "(\d+\.\d+\.\d+)"\r?$') { throw 'Missing skill version.' }
$version=$Matches[1]
foreach ($file in Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*.ps1' -File) {
    $tokens=$null; $errors=$null
    [void][Management.Automation.Language.Parser]::ParseFile($file.FullName,[ref]$tokens,[ref]$errors)
    if ($errors.Count) { throw ($errors | Out-String) }
}
foreach ($file in 'SKILL.md','README.md','CHANGELOG.md','references/design.md','references/visio.md') {
    $path=Join-Path $root $file
    $markdown=Get-Content -LiteralPath $path -Encoding UTF8 -Raw
    if ($file -eq 'README.md') {
        $zip="model-method-figure-v$version.zip"
        $url="https://github.com/W-Using/model-method-figure/releases/download/v$version/$zip"
        if ($markdown -cnotmatch '(?m)^\*\*v(\d+\.\d+\.\d+)\*\*' -or $Matches[1] -ne $version -or
            !$markdown.Contains("[v$version 安装包]($url)") -or !$markdown.Contains("($url.sha256)") -or
            !$markdown.Contains("`$zip = '$zip'")) {
            throw "README.md: align the version, download links and install command with v$version in SKILL.md."
        }
    } elseif ($file -eq 'CHANGELOG.md') {
        if ($markdown -cnotmatch '(?m)^## v(\d+\.\d+\.\d+)(?=\s|$)' -or $Matches[1] -ne $version) {
            throw "CHANGELOG.md: the first release must be v$version from SKILL.md."
        }
    }
    foreach ($link in [regex]::Matches($markdown,'\]\(([^)#]+)(?:#[^)]*)?\)')) {
        $target=$link.Groups[1].Value
        if ($target -match '^https?://') { continue }
        $asset=Join-Path (Split-Path -Parent $path) $target
        if (!(Test-Path -LiteralPath $asset -PathType Leaf)) { throw "Missing resource in ${file}: $target" }
    }
}
function Example([string]$Name) { Join-Path $root "examples/$Name.json" }
$sample=Example 'scale-fusion'
& $tool Review -Template All
foreach ($name in 'scale-fusion','shuffle','method','pyramid') { & $tool Review -Spec (Example $name) }
foreach ($style in 'pastel','ink') { & $tool Review -Spec (Example 'upright') -Style (Example $style) }
& $tool Review -Spec $sample -Style (Example 'flat')
"model-method-figure v$version : local resources and recipes loaded. Review any layout warnings above."
if (!$Visio) { return }
if ($PSVersionTable.PSEdition -ne 'Desktop') { throw 'Open Windows PowerShell 5.1 (powershell.exe).' }
if (![Type]::GetTypeFromProgID('Visio.InvisibleApp')) { throw 'Install Microsoft Visio desktop for native drawings.' }
$folder=$ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDirectory)
if (Test-Path -LiteralPath $folder) { throw "Use a new output directory: $folder" }
[void][IO.Directory]::CreateDirectory($folder)
$source=Join-Path $folder 'scale-fusion.vsdx'
& $tool Draw -Spec $sample -Output $source
$pages=@(& $tool List -Source $source)
if ($pages.Count -ne 1 -or $pages[0].NameU -cne 'ScaleFusion') { throw 'Unexpected page in reopened drawing.' }
& $tool Export -Source $source -Page ScaleFusion -Dpi 180 -MarginPt 10 -Output (Join-Path $folder 'scale-fusion.png')
& $tool Export -Source $source -Page ScaleFusion -Output (Join-Path $folder 'scale-fusion.pdf')
$paper=Join-Path $root 'examples/shuffle.vsdx'
$copy=Join-Path $folder 'paper-with-Fig3.vsdx'
$original=(Get-FileHash -LiteralPath $paper).Hash
$approved=(Get-FileHash -LiteralPath $source).Hash
& $tool Append -Source $source -Page ScaleFusion -Destination $paper -NewPage Fig3 `
    -SourceSha256 $approved -DestinationSha256 $original -Output $copy
$pages=@(& $tool List -Source $copy)
if (($pages.NameU -join ',') -cne 'Overview,Downsample,Split,Fig3' -or
    (Get-FileHash -LiteralPath $source).Hash -ne $approved -or (Get-FileHash -LiteralPath $paper).Hash -ne $original) {
    throw 'Unexpected changes to input files or appended page order.'
}
$proof=Join-Path $folder 'Fig3.png'
& $tool Export -Source $copy -Page Fig3 -Dpi 180 -MarginPt 10 -Output $proof
if ((Get-FileHash -LiteralPath $proof).Hash -ne (Get-FileHash -LiteralPath (Join-Path $folder 'scale-fusion.png')).Hash) {
    throw 'The saved Fig3 preview differs from the candidate.'
}
"Visio draw, reopen, export and append passed. Inspect the rendered files in $folder."
