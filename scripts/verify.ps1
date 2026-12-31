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
"Visio draw, reopen and export passed. Inspect the rendered files in $folder."
