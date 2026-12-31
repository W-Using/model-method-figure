#Requires -Version 5.1
# 用途：把用户选定的字体、色样与线宽应用到本次绘图，不载入参考文档中的文本、公式或外部资源。
function Convert-ColorChannels($Hex, $Key) {
    if ($Hex -isnot [string] -or $Hex -cnotmatch '^#[0-9a-fA-F]{6}$') { throw "Expected #RRGGBB for $Key." }
    foreach ($i in 1,3,5) { [Convert]::ToInt32($Hex.Substring($i,2),16) }
}
function Set-ReferenceStyle($Style) {
    Assert-Fields $Style @('primary','accent','ink','auxiliary','font','bodyPt','linePt','flat','turnPt','arrowSize','roles')
    $keys=$Style.PSObject.Properties
    if (!$keys['primary'] -or !$keys['accent']) { throw 'A style requires primary and accent colors.' }
    $colors=@{}
    foreach ($key in 'primary','accent','ink','auxiliary') {
        if (!$keys[$key]) { continue }
        $colors[$key]=@(Convert-ColorChannels $Style.$key $key)
    }
    if ($keys['font']) {
        if ($Style.font -isnot [string] -or $Style.font -notmatch '^[\p{L}\p{N} ._-]{1,90}$') { throw 'Use a plain installed font family name.' }
        Add-Type -AssemblyName System.Drawing
        $installed=[Drawing.Text.InstalledFontCollection]::new()
        try {
            if ($Style.font -notin $installed.Families.Name) { throw "Install or select another font: $($Style.font)" }
        } finally { $installed.Dispose() }
        $script:methodFont=$Style.font
    }
    if ($keys['bodyPt']) { Assert-Number $Style.bodyPt 'bodyPt' 1 200; $script:typeScale=$Style.bodyPt/16 }
    if ($keys['linePt']) { Assert-Number $Style.linePt 'linePt' 0.1 10; $script:wirePt=$Style.linePt }
    if ($keys['flat']) {
        if ($Style.flat -isnot [bool]) { throw 'flat must be true or false.' }
        $script:flatBlocks=$Style.flat
    }
    # Intermediate hues belong to the new sample, not the built-in blue/yellow palette.
    function Tone($rgb, $amount=0) {
        $channels=foreach ($v in $rgb) { [int]($v*(1-[math]::Abs([double]$amount)) + 255*[math]::Max(0.0,[double]$amount)) }
        'RGB('+($channels -join ',')+')'
    }
    $p=$colors.primary; $a=$colors.accent
    $script:blue=Tone $p; $script:gold=Tone $a
    $script:light=Tone $p 0.62; $script:deep=Tone $p -0.22
    $script:cream=Tone $a 0.60; $script:amber=Tone $a -0.19
    $script:waveColor=Tone $p -0.50; $script:tokenColor=Tone $a -0.54
    $script:blockSide=$deep; $script:mapSide=$deep
    $script:rampStart=Tone $p 0.81; $script:rampEnd=$deep
    $script:focus=$amber; $script:barStart=$cream; $script:barEnd=$amber
    $script:lavender=Tone $p 0.74; $script:lossFill=Tone $a 0.52
    $script:gray=Tone $p -0.38
    $script:teal=if ($colors['auxiliary']) { Tone $colors.auxiliary } else { $waveColor }
    if ($colors['ink']) { $script:ink=Tone $colors.ink }
    if ($keys['turnPt']) { Assert-Number $Style.turnPt 'turnPt' 0 72; $script:turnPt=$Style.turnPt }
    if ($keys['arrowSize']) {
        if ($Style.arrowSize -isnot [int]) { throw 'arrowSize requires an integer.' }
        Assert-Number $Style.arrowSize 'arrowSize' 0 6
        $script:arrowSize=$Style.arrowSize
    }
    if ($Action -in 'Draw','Review') {
        $branchRoles.branchA=@{fill=$blue;light=$light;side=$deep;trace=$waveColor}
        $branchRoles.branchB=@{fill=$gold;light=$cream;side=$amber;trace=$tokenColor}
        $mid=foreach ($i in 0..2) { [int](($p[$i]+$a[$i])/2) }
        $branchRoles.apricot=@{fill=(Tone $mid);light=(Tone $mid 0.55);side=(Tone $mid -0.15);trace=(Tone $mid -0.5)}
        $script:sharedHue=$blue
        $script:fusionStart=$gold
        $script:fusionEnd=if ($colors['auxiliary']) { $teal } else { $blue }
        # Without a third sample, retain Classic C rather than reuse A's arrow color.
        if ($colors['auxiliary']) {
            $c=$colors.auxiliary
            $branchRoles.branchC=@{fill=(Tone $c 0.55);light=(Tone $c 0.82);side=(Tone $c 0.25);trace=$teal}
        }
    }
    if (!$keys['roles']) { return }
    if ($Style.roles -isnot [pscustomobject] -or !@($Style.roles.PSObject.Properties).Count) { throw 'Expected a nonempty roles object.' }
    $script:customRoles=@{}
    foreach ($property in $Style.roles.PSObject.Properties) {
        $name=$property.Name; $r=$property.Value
        if ($name -notmatch '^[a-z][a-z0-9_-]{0,47}$' -or $name -in 'branchA','branchB','branchC','stem','anchor','neutral','junction') { throw "Invalid or reserved role '$name'." }
        if ($r -isnot [pscustomobject]) { throw "Expected an object for role '$name'." }
        Assert-Fields $r @('fill','stroke','ink','linePt','radiusPt')
        $props=$r.PSObject.Properties
        if (!$props['fill'] -and !$props['stroke'] -and !$props['ink']) { throw "Role '$name' needs a color." }
        if ($props['linePt'] -and !$props['stroke']) { throw "Role '$name' needs a stroke for linePt." }
        $paint=@{fill=$null;stroke=$null;ink=$null;linePt=$wirePt;radiusPt=0}
        foreach ($key in 'fill','stroke','ink') {
            if ($props[$key]) { $paint[$key]=Tone @(Convert-ColorChannels $r.$key "$name.$key") }
        }
        if ($props['linePt']) { Assert-Number $r.linePt "$name.linePt" 0.1 10; $paint.linePt=$r.linePt }
        if ($props['radiusPt']) { Assert-Number $r.radiusPt "$name.radiusPt" 0 144; $paint.radiusPt=$r.radiusPt }
        $customRoles[$name]=$paint
    }
}

# The user identifies roles, not merely the most frequent color on the page.
function Get-ReferenceStyle($Inventory, $Roles) {
    Assert-Fields $Roles @('primary','accent','label','wire','auxiliary','flat','roles','turn')
    if ($Inventory.Shapes -isnot [array]) { throw 'Use a page inventory from Inspect.' }
    $byId=@{}
    foreach ($s in $Inventory.Shapes) {
        $id=[int]$s.Id
        if ($byId.ContainsKey($id)) { throw "Duplicate shape ID: $id" }
        $byId[$id]=$s
    }
    function Read-Rgb($Formula) {
        if ($Formula -match '^#[0-9A-Fa-f]{6}$') { return $Formula.ToUpperInvariant() }
        if ($Formula -notmatch '^RGB\(\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})\s*\)$') {
            throw 'Choose a shape with explicit RGB, or sample the rendered page manually.'
        }
        '#{0:X2}{1:X2}{2:X2}' -f [byte]$Matches[1],[byte]$Matches[2],[byte]$Matches[3]
    }
    $result=[ordered]@{}
    foreach ($role in 'primary','accent','label','wire','auxiliary') {
        if (!$Roles.PSObject.Properties[$role]) {
            if ($role -in 'primary','accent') { throw "Missing color role: $role" }
            continue
        }
        $id=$Roles.$role
        if ($id -isnot [int] -or !$byId.ContainsKey($id)) { throw "Unknown shape ID for $role." }
        $s=$byId[$id]; $sample=$s.Style
        if ($s.Type -eq 4) { throw "Foreign object $id is not an editable style sample." }
        switch ($role) {
            'label' {
                if (!$s.Text -or $sample.'Char.Font' -notmatch '^FONT\("([^"]+)"\)$') { throw 'Select a native text sample with an explicit font family.' }
                $result.font=$Matches[1]
                $result.bodyPt=[math]::Round([double]$sample.FontPt,3)
                $result.ink=Read-Rgb $sample.'Char.Color'
            }
            { $_ -in 'wire','auxiliary' } {
                if (!$s.OneD -or $sample.LinePattern -eq '0') { throw 'Select a visible connector for line sampling.' }
                if ($role -eq 'wire') { $result.linePt=[math]::Round([double]$sample.LineWeightPt,3) }
                else { $result.auxiliary=Read-Rgb $sample.LineColor }
            }
            default {
                if ($s.OneD -or $sample.FillPattern -eq '0') { throw "Select a filled 2-D shape for $role." }
                $result[$role]=Read-Rgb $sample.FillForegnd
            }
        }
    }
    if ($Roles.PSObject.Properties['turn']) {
        $id=$Roles.turn
        if ($id -isnot [int] -or !$byId.ContainsKey($id)) { throw 'Unknown shape ID for turn.' }
        $s=$byId[$id]; $sample=$s.Style
        if ($s.Type -ne 3 -or !$s.OneD -or $sample.LinePattern -eq '0') { throw 'Select a visible native connector for turn.' }
        $result.turnPt=[math]::Round($sample.RoundingPt,3)
        $result.arrowSize=[int]$sample.EndArrowSize
    }
    if ($Roles.PSObject.Properties['roles']) {
        if ($Roles.roles -isnot [pscustomobject]) { throw 'Expected role names mapped to native shape IDs.' }
        $result.roles=[ordered]@{}
        foreach ($entry in $Roles.roles.PSObject.Properties) {
            $id=$entry.Value
            if ($id -isnot [int] -or !$byId.ContainsKey($id)) { throw "Unknown role shape: $id" }
            $s=$byId[$id]; $sample=$s.Style
            if ($s.Type -ne 3) { throw 'Pick a single native leaf shape for each role.' }
            $paint=[ordered]@{}
            if (!$s.OneD -and $sample.FillPattern -ne '0') { $paint.fill=Read-Rgb $sample.FillForegnd }
            if ($sample.LinePattern -ne '0') {
                $paint.stroke=Read-Rgb $sample.LineColor
                $paint.linePt=[math]::Round($sample.LineWeightPt,3)
            }
            if (!$s.OneD) { $paint.radiusPt=[math]::Round($sample.RoundingPt,3) }
            if ($s.Text) { $paint.ink=Read-Rgb $sample.'Char.Color' }
            $result.roles[$entry.Name]=[pscustomobject]$paint
        }
        $result.roles=[pscustomobject]$result.roles
    }
    if ($Roles.PSObject.Properties['flat']) { $result.flat=$Roles.flat }
    return [pscustomobject]$result
}
