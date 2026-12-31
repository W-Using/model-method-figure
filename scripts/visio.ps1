#Requires -Version 5.1
# 用途：独立运行 Visio，绘图、导出、修订副页或将已确认的原生页追加到文档副本，不覆盖原件。
[CmdletBinding()]
param(
    [Parameter(Mandatory, Position=0)]
    [ValidateSet('Build','Draw','Review','List','Inspect','Sample','Revise','Append','Export')][string]$Action,
    [string]$Source, [string]$Page, [string]$NewPage, [string]$Spec, [string]$Style,
    [string]$Destination,
    [ValidatePattern('^[0-9a-fA-F]{64}$')][string]$SourceSha256,
    [ValidatePattern('^[0-9a-fA-F]{64}$')][string]$DestinationSha256,
    [ValidateSet('DualBranch','Multimodal','Pretrain','Distillation','MultiScale','AttentionLoss','All')][string]$Template,
    [string]$Output, [string]$Stencil = (Join-Path $PSScriptRoot '..\assets\method.vssx'),
    [ValidateRange(72,1200)][int]$Dpi = 600,
    [ValidateRange(0,72)][double]$MarginPt = 0,
    [ValidateSet('Classic','Sage','Violet')][string]$Palette = 'Classic',
    [switch]$Gallery
)
Set-StrictMode -Version 3
$ErrorActionPreference = 'Stop'

function Get-Indexed($Object, $Name, [object[]]$Arguments) {
    return ,([System.__ComObject].InvokeMember($Name, [Reflection.BindingFlags]::GetProperty, $null, $Object, $Arguments))
}
function Get-Cell($Shape, $Name) { Get-Indexed $Shape 'CellsU' @($Name) }
function Set-Cell($Shape, $Name, $Value) {
    (Get-Cell $Shape $Name).FormulaU = [Convert]::ToString($Value, [Globalization.CultureInfo]::InvariantCulture)
}
function Set-Points($Shape, $Name, [double]$Value) {
    (Get-Cell $Shape $Name).ResultIU = $Value / 72
}
function Assert-English([string]$Text) {
    if ($Text -match '[\u3000-\u30ff\u3400-\u9fff\uf900-\ufaff\uff00-\uffef]') {
        throw 'Use English labels and ASCII punctuation; mathematical symbols are allowed.'
    }
}
function Resolve-Source([string]$Path, [string]$Extension) {
    $f = Get-Item -LiteralPath $Path -ErrorAction Stop
    if ($f -isnot [IO.FileInfo] -or $f.Extension -ne $Extension) { throw "Expected an existing $Extension file: $Path" }
    return $f.FullName
}
function Add-PrintMargin($Path, $Pixels) {
    Add-Type -AssemblyName System.Drawing
    $image=[Drawing.Image]::FromFile($Path)
    try {
        $canvas=[Drawing.Bitmap]::new(($image.Width+2*$Pixels),($image.Height+2*$Pixels))
        try {
            $canvas.SetResolution($Dpi,$Dpi)
            $g=[Drawing.Graphics]::FromImage($canvas)
            try {
                $g.Clear([Drawing.Color]::White)
                $g.DrawImageUnscaled($image,$Pixels,$Pixels)
            } finally { $g.Dispose() }
        } catch { $canvas.Dispose(); throw }
    } finally { $image.Dispose() }
    try { $canvas.Save($Path,[Drawing.Imaging.ImageFormat]::Png) }
    finally { $canvas.Dispose() }
}
function Export-DrawingPage($App, $Doc, $Target, $Path) {
    if ([IO.Path]::GetExtension($Path) -eq '.pdf') {
        $n = $Target.Index
        $Doc.ExportAsFixedFormat(1, $Path, 1, 1, $n, $n, $false, $true, $false)
        return
    }
    # Save and restore application-level export preferences, even on failure.
    $settings = $App.Settings
    [int]$res=0; [double]$rx=0; [double]$ry=0; [int]$ru=0
    [int]$size=0; [double]$sx=0; [double]$sy=0; [int]$su=0
    $settings.GetRasterExportResolution([ref]$res,[ref]$rx,[ref]$ry,[ref]$ru)
    $settings.GetRasterExportSize([ref]$size,[ref]$sx,[ref]$sy,[ref]$su)
    try {
        $settings.SetRasterExportResolution(3, $Dpi, $Dpi, 0)
        $settings.SetRasterExportSize(2, 0, 0, 2)
        $Target.Export($Path)
        if ($MarginPt -gt 0) { Add-PrintMargin $Path ([int][math]::Ceiling($MarginPt*$Dpi/72)) }
    } finally {
        $settings.SetRasterExportResolution($res,$rx,$ry,$ru)
        $settings.SetRasterExportSize($size,$sx,$sy,$su)
    }
}

. (Join-Path $PSScriptRoot 'pages.ps1')
. (Join-Path $PSScriptRoot 'art.ps1')
. (Join-Path $PSScriptRoot 'masters.ps1')
. (Join-Path $PSScriptRoot 'scene.ps1')
if ($Action -in 'Draw','Review') {
    . (Join-Path $PSScriptRoot 'composition.ps1')
    . (Join-Path $PSScriptRoot 'paint.ps1')
    . (Join-Path $PSScriptRoot 'volume-face.ps1')
}
$customStyle=$PSBoundParameters.ContainsKey('Style')
if ($Action -eq 'Build' -or $customStyle) {
    . (Join-Path $PSScriptRoot 'blocks.ps1')
    . (Join-Path $PSScriptRoot 'networks.ps1')
    . (Join-Path $PSScriptRoot 'selection.ps1')
    . (Join-Path $PSScriptRoot 'volumes.ps1')
    . (Join-Path $PSScriptRoot 'operators.ps1')
    Set-MethodPalette $Palette
}

$argumentsByAction = @{
    Build   = 'Output Palette'
    Draw    = 'Spec Template Output Stencil Gallery Style'
    Review  = 'Spec Template Style'
    List    = 'Source'
    Inspect = 'Source Page Output'
    Sample  = 'Source Spec Output'
    Revise  = 'Source Page NewPage Output Spec'
    Append  = 'Source Page Destination NewPage Output SourceSha256 DestinationSha256'
    Export  = 'Source Page Output Dpi MarginPt'
}
$allowed = $argumentsByAction[$Action].Split(' ')
if ($Action -in 'Draw','Review' -and ($PSBoundParameters.ContainsKey('Spec') -eq $PSBoundParameters.ContainsKey('Template'))) {
    throw "$Action requires exactly one of -Spec or -Template."
}
foreach ($arg in 'Output','Source','Page','NewPage','Spec','Template','Dpi','MarginPt','Stencil','Gallery','Palette','Style','Destination','SourceSha256','DestinationSha256') {
    if ($arg -notin $allowed -and $PSBoundParameters.ContainsKey($arg)) { throw "Unexpected -$arg for $Action" }
    if ($arg -in $allowed -and $arg -notin 'Spec','Template','Dpi','MarginPt','Gallery','Style','SourceSha256','DestinationSha256') {
        if ([string]::IsNullOrWhiteSpace((Get-Variable $arg -ValueOnly))) { throw "Missing -$arg for $Action" }
    }
}
if ($Action -eq 'Sample' -and !$Spec) { throw 'Sample requires -Spec mapping shape IDs or image coordinates to roles.' }
$stage = $null
if ($Output) {
    $Output = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Output)
    $extensions = @{Build='.vssx';Draw=@('.vsdx','.vstx');Revise='.vsdx';Append='.vsdx';Inspect='.json';Sample='.json';Export=@('.png','.pdf')}
    $ext = [IO.Path]::GetExtension($Output)
    if ($ext -notin $extensions[$Action]) { throw "Invalid $Action output extension: $ext" }
    if ($ext -ne '.png' -and $PSBoundParameters.ContainsKey('MarginPt')) { throw '-MarginPt is for PNG exports only.' }
    if (Test-Path -LiteralPath $Output) { throw "Refusing to overwrite: $Output" }
    $folder = [IO.Path]::GetDirectoryName($Output)
    if (![IO.Directory]::Exists($folder)) { throw "Create the output directory first: $folder" }
    $stage = Join-Path $folder ('.' + [guid]::NewGuid().ToString('N') + $ext)
}
if ($Source -and $Action -ne 'Sample') { $Source = Resolve-Source $Source '.vsdx' }
if ($Action -eq 'Append') {
    $Destination = Resolve-Source $Destination '.vsdx'
    if ($Source -eq $Destination) { throw 'Use Revise to duplicate a page within one document.' }
    $SourceSha256 = Get-CheckedHash $Source $SourceSha256
    $DestinationSha256 = Get-CheckedHash $Destination $DestinationSha256
}
if ($customStyle -and $PSBoundParameters.ContainsKey('Stencil')) { throw 'Use either -Style or -Stencil, not both.' }
if ($Action -eq 'Draw' -and !$customStyle) { $Stencil = Resolve-Source $Stencil '.vssx' }
function Read-Recipe([string]$Path) {
    $json = [IO.File]::ReadAllText((Resolve-Source $Path '.json'), [Text.UTF8Encoding]::new($false,$true))
    if ($json -notmatch '^\s*\{') { throw 'Expected one JSON object.' }
    ConvertFrom-Json -InputObject $json
}
if ($customStyle -or $Action -eq 'Sample') { . (Join-Path $PSScriptRoot 'style.ps1') }
if ($customStyle) { Set-ReferenceStyle (Read-Recipe $Style) }
$recipe = $null
if ($PSBoundParameters.ContainsKey('Spec')) { $recipe = Read-Recipe $Spec }
if ($Action -eq 'Sample') {
    if ([IO.Path]::GetExtension($Source) -in '.png','.jpg','.jpeg') {
        . (Join-Path $PSScriptRoot 'sample-image.ps1')
        $sampled=Get-ImageStyle (Get-Item -LiteralPath $Source).FullName $recipe
    } else { $sampled=Get-ReferenceStyle (Read-Recipe $Source) $recipe }
    Set-ReferenceStyle $sampled
    try {
        [IO.File]::WriteAllText($stage, ($sampled | ConvertTo-Json), [Text.UTF8Encoding]::new($false))
        [IO.File]::Move($stage,$Output)
        Write-Output $Output
    } finally { if ([IO.File]::Exists($stage)) { [IO.File]::Delete($stage) } }
    return
}
if ($Template) {
    $layouts = [ordered]@{
        DualBranch    = 'templates/dual-branch.json'
        Multimodal    = 'templates/multimodal.json'
        Pretrain      = 'templates/pretrain.json'
        Distillation  = 'examples/transfer.json'
        MultiScale    = 'templates/multiscale.json'
        AttentionLoss = 'templates/attention-loss.json'
    }
    $pages = @(foreach ($key in $layouts.Keys) {
        if ($Template -ne 'All' -and $key -ne $Template) { continue }
        $one = Read-Recipe (Join-Path $PSScriptRoot ('../' + $layouts[$key]))
        if ($one.pages.Count -ne 1 -or $one.pages[0].name -cne $key) { throw "Invalid template page: $key" }
        $one.pages[0]
    })
    $recipe = [pscustomobject]@{pages=$pages}
}
if ($Action -in 'Draw','Review') {
    Assert-Scene $recipe
    $issues=@(Get-CompositionIssue $recipe -Flat:$flatBlocks)
    if ($Action -eq 'Review') {
        if ($issues.Count) { $issues }
        else { 'No structural flags. Still inspect the rendered pages and verify the method.' }
        return
    }
    foreach ($issue in $issues) { Write-Warning $issue }
}
if ($PSVersionTable.PSEdition -ne 'Desktop') { throw 'Run with Windows PowerShell 5.1 (powershell.exe).' }

# Never attach to the interactive instance. RO + no MRU, macros, workspace or data refresh.
$readFlags = 2 + 8 + 128 + 256 + 1024
function Close-DrawingSession($Instance) {
    try {
        for ($i=$Instance.Documents.Count; $i -gt 0; $i--) {
            $openDoc = Get-Indexed $Instance.Documents 'Item' @($i)
            $openDoc.Saved = $true
            $openDoc.Close()
        }
    } finally { $Instance.Quit() }
}
function New-DrawingSession {
    $instance = New-Object -ComObject Visio.InvisibleApp
    try {
        $instance.AlertResponse = 2
        $instance.EventsEnabled = 0
        $instance.ScreenUpdating = 0
        return ,$instance
    } catch { $instance.Quit(); throw }
}
try {
    $app = New-DrawingSession
    try {
        switch ($Action) {
            'Build' {
                $library = New-MethodStencil $app
                $library.RemovePersonalInformation = $true
                $library.SaveAsEx($stage, 0)
            }
            'Draw' {
                if ($customStyle) {
                    $usedBy=if (!$Gallery) { $recipe }
                    $library=New-MethodStencil $app $usedBy
                } else { $library = $app.Documents.OpenEx($Stencil, $readFlags) }
                $drawing = $app.Documents.Add('')
                New-MethodDrawing $drawing $library $recipe -IncludeGallery:$Gallery
                $drawing.RemovePersonalInformation = $true
                $drawing.SaveAsEx($stage, 0)
            }
            'Append' {
                $preview = $app.Documents.OpenEx($Source, $readFlags)
                $approved = Get-DrawingPage $preview $Page
                $drawing = $app.Documents.OpenEx($Destination, $readFlags)
                $before = @(Get-PageRoster $drawing)
                Add-ApprovedPage $drawing $approved $NewPage
                $drawing.SaveAsEx($stage, 0)
            }
            'Revise' {
                # Work only in memory on a read-only document. Never acquire a writer lock on the source.
                $drawing = $app.Documents.OpenEx($Source, $readFlags)
                $old = Get-DrawingPage $drawing $Page
                $null = New-PageRevision $drawing $old $NewPage $recipe
                $drawing.SaveAsEx($stage, 0)
            }
            default {
                $drawing = $app.Documents.OpenEx($Source, $readFlags)
                if ($Action -eq 'List') {
                    foreach ($p in $drawing.Pages) {
                        [pscustomobject]@{Index=$p.Index; Name=$p.Name; NameU=$p.NameU; Shapes=$p.Shapes.Count}
                    }
                } else {
                    $target = Get-DrawingPage $drawing $Page
                    if ($Action -eq 'Inspect') {
                        $inventory = Get-PageInventory $target
                        [IO.File]::WriteAllText($stage, ($inventory | ConvertTo-Json -Depth 12), [Text.UTF8Encoding]::new($false))
                    } else {
                        $app.ScreenUpdating = -1
                        Export-DrawingPage $app $drawing $target $stage
                    }
                }
            }
        }
    } finally { Close-DrawingSession $app }
    if ($stage) {
        if ((Get-Item -LiteralPath $stage -Force).Length -eq 0) { throw "Empty $Action output" }
        if ($Action -eq 'Append') {
            # Reopening a just-closed SaveAsEx document in the writer can block OpenEx.
            # Validate from disk in an independent session, never against live writer objects.
            $reader = New-DrawingSession
            try {
                $preview = $reader.Documents.OpenEx($Source, $readFlags)
                $approved = Get-DrawingPage $preview $Page
                $saved = $reader.Documents.OpenEx([string]$stage, $readFlags)
                Assert-AppendedPage $reader $saved $approved $NewPage $before $stage
            } finally { Close-DrawingSession $reader }
            $null = Get-CheckedHash $Source $SourceSha256
            $null = Get-CheckedHash $Destination $DestinationSha256
        }
        [IO.File]::Move($stage, $Output)
        Write-Output $Output
    }
} finally {
    if ($stage -and [IO.File]::Exists($stage)) { [IO.File]::Delete($stage) }
}
