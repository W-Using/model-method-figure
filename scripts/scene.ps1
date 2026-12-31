#Requires -Version 5.1
# 用途：校验英文图纸配置，拖入可编辑母版并将直线或折线的两端粘到实际图元。
function Assert-Fields($Item, [string[]]$Allowed) {
    foreach ($key in $Item.PSObject.Properties.Name) {
        if ($key -cnotin $Allowed) { throw "Unknown drawing field: $key" }
    }
}
function Assert-Number($Value, [string]$Field, [double]$Min, [double]$Max) {
    if (($Value -isnot [int] -and $Value -isnot [long] -and $Value -isnot [double] -and $Value -isnot [decimal]) -or
        [double]::IsNaN($Value) -or $Value -lt $Min -or $Value -gt $Max) {
        throw "Expected $Field in [$Min, $Max]."
    }
}
function Assert-Scene($Recipe) {
    Assert-Fields $Recipe @('pages')
    if ($Recipe.pages -isnot [array] -or !$Recipe.pages.Count) { throw 'Provide a nonempty pages array.' }
    $names = @{}
    foreach ($sheet in $Recipe.pages) {
        Assert-Fields $sheet @('name','width','height','nodes','edges')
        Assert-English $sheet.name
        if ([string]::IsNullOrWhiteSpace($sheet.name) -or $names.ContainsKey($sheet.name)) { throw "Invalid or duplicate page: $($sheet.name)" }
        $names[$sheet.name] = $true
        Assert-Number $sheet.width 'page width' 72 7200
        Assert-Number $sheet.height 'page height' 72 7200
        if ($sheet.nodes -isnot [array] -or !$sheet.nodes.Count -or $sheet.edges -isnot [array]) { throw 'Provide a nodes array and an edges array.' }
        $nodes = @{}
        foreach ($node in $sheet.nodes) {
            Assert-Fields $node @('id','master','x','y','width','height','text','fontPt','values','level','bold','role','faceRatio','kernelSize','channels')
            if ($node.id -notmatch '^[a-z][a-z0-9_-]*$' -or $nodes.ContainsKey($node.id)) { throw "Invalid or duplicate node: $($node.id)" }
            if ($node.master -cnotin $masterNames -or $node.master -in $arrowNames) { throw "Invalid node master: $($node.master)" }
            $nodes[$node.id] = $node
            $keys = $node.PSObject.Properties
            if (($node.master -in $extraMasters -or $node.master -in $mechanismMasters -or $node.master -in 'Ribbon','FeatureMap') -and ($keys['text'] -or $keys['fontPt'])) {
                throw "Composite $($node.master): use a Label or revise the individual child shape."
            }
            Assert-Number $node.x 'x' 0 $sheet.width
            Assert-Number $node.y 'y' 0 $sheet.height
            if ($keys['width']) { Assert-Number $node.width 'width' 1 $sheet.width }
            if ($keys['height']) { Assert-Number $node.height 'height' 1 $sheet.height }
            if ($keys['fontPt']) { Assert-Number $node.fontPt 'fontPt' 1 200 }
            if ($keys['role']) {
                Assert-PaintRole $node.master $node.role
                if ($keys['values']) { throw 'Use role for a schematic feature or values for explicit cells, not both.' }
                if ($node.role -in 'junction','anchor' -and ($keys['text'] -or $keys['fontPt'])) { throw 'Junctions and anchors cannot contain labels.' }
            }
            if ($node.master -eq 'ChannelBand') {
                if ($keys['text'] -or $keys['role'] -or $keys['values'] -or !$keys['channels'] -or
                    $node.channels -isnot [array] -or $node.channels.Count -ne 8) {
                    throw 'ChannelBand requires eight channels, not group text, role or values.'
                }
                foreach ($entry in $node.channels) {
                    if ($entry -isnot [pscustomobject]) { throw 'Expected a channel object.' }
                    Assert-Fields $entry @('text','role')
                    if (!$entry.PSObject.Properties['role'] -or $entry.role -isnot [string] -or $entry.role -cnotin $branchRoles.Keys -or
                        !$entry.PSObject.Properties['text'] -or $entry.text -isnot [string] -or [string]::IsNullOrWhiteSpace($entry.text)) {
                        throw 'Each channel requires a branch role and a nonempty label.'
                    }
                    Assert-English $entry.text
                }
            } elseif ($keys['channels']) { throw 'Only ChannelBand accepts channels.' }
            if ($keys['kernelSize']) {
                if ($node.master -ne 'Depthwise' -or $node.kernelSize -isnot [int]) { throw 'kernelSize requires a Depthwise node and an integer.' }
                Assert-Number $node.kernelSize 'kernelSize' 1 11
            }
            if ($keys['faceRatio']) {
                if ($node.master -notin 'SlimVolume','WideVolume' -or !$keys['width'] -or !$keys['height']) { throw 'faceRatio requires a volume with explicit width and height.' }
                Assert-Number $node.faceRatio 'faceRatio' 0.01 100
                if ($node.faceRatio*$node.height*48/58 -ge $node.width) { throw 'faceRatio leaves no space for channel depth.' }
            }
            if ($keys['bold'] -and (!$keys['text'] -or $node.bold -isnot [bool])) { throw 'bold requires text and a boolean value.' }
            if ($keys['text']) {
                if ($node.text -isnot [string]) { throw 'Node text must be a string.' }
                Assert-English $node.text
            }
            if ($keys['level']) {
                if ($node.master -notin 'Weight','Probability') { throw 'Only Weight and Probability accept level.' }
                Assert-Number $node.level 'level' 0 1
            }
            if ($keys['values']) {
                $count = @{Mask=3;Feature=4;BlueProfile=6;GoldProfile=6}[$node.master]
                if (!$count -or $node.values -isnot [array] -or $node.values.Count -ne $count) { throw "Invalid values for $($node.id)" }
                foreach ($v in $node.values) {
                    if ($node.master -in 'BlueProfile','GoldProfile') { Assert-Number $v 'profile value' 0 1; continue }
                    if ($node.master -eq 'Mask' -and [string]$v -notin '0','1') { throw 'Mask values must be 0 or 1.' }
                    Assert-English ([string]$v)
                }
            }
        }
        foreach ($edge in $sheet.edges) {
            Assert-Fields $edge @('from','to','style','viaY','viaX','role')
            foreach ($end in $edge.from,$edge.to) {
                if ($end -cnotmatch '^([A-Za-z][A-Za-z0-9_-]*):([LRTB])(?::(0(?:\.\d+)?|1(?:\.0+)?))?$' -or !$nodes.ContainsKey($Matches[1])) {
                    throw "Invalid port or missing node: $end"
                }
            }
            if ($edge.PSObject.Properties['style'] -and $edge.style -cnotin $arrowNames) { throw "Invalid arrow style: $($edge.style)" }
            if ($edge.PSObject.Properties['role']) {
                $lineKind=if ($edge.PSObject.Properties['style']) { $edge.style } else { 'Forward' }
                Assert-PaintRole $lineKind $edge.role
                if ($edge.role -eq 'stem') {
                    $target=$nodes[$edge.to.Split(':')[0]]
                    if (!$target.PSObject.Properties['role'] -or $target.role -ne 'junction') { throw 'An arrowless stem must end at a junction.' }
                }
            }
            if ($edge.PSObject.Properties['viaY']) { Assert-Number $edge.viaY 'viaY' 0 $sheet.height }
            if ($edge.PSObject.Properties['viaX']) {
                if ($edge.PSObject.Properties['viaY']) { throw 'Specify only one routing rail per edge.' }
                Assert-Number $edge.viaX 'viaX' 0 $sheet.width
            }
        }
    }
}
function Set-PageLayout($Pg, [string]$Title, $W, $H) {
    $Pg.Name = $Title
    $Pg.NameU = $Title
    $Pg.AutoSize = $false
    Set-Points $Pg.PageSheet 'PageWidth' $W
    Set-Points $Pg.PageSheet 'PageHeight' $H
    $orientation=if ($H -gt $W) { 1 } else { 2 }
    Set-Cell $Pg.PageSheet 'PrintPageOrientation' $orientation
    Set-Cell $Pg.PageSheet 'OnPage' 1
    Set-Cell $Pg.PageSheet 'PagesX' 1
    Set-Cell $Pg.PageSheet 'PagesY' 1
}
function Set-FeatureValues($Shape, $Node) {
    # Sample the actual dropped stencil, not the default Build palette.
    $cells = @{}
    foreach ($child in $Shape.Shapes) {
        if ($child.NameU -match '^Cell([1-4])(?:\.\d+)?$') { $cells[[int]$Matches[1]] = $child }
    }
    $pale = (Get-Cell $cells[1] 'FillForegnd').FormulaU
    if ($Node.master -eq 'Feature') { $primary = (Get-Cell $cells[4] 'FillForegnd').FormulaU }
    for ($i=1; $i -le $Node.values.Count; $i++) {
        $value = [string]$Node.values[$i-1]
        $fill = if ($Node.master -eq 'Mask') {
            if ($value -eq '0') { $muted } else { $pale }
        } elseif ($value -eq '0') { 'RGB(242,247,251)' }
        elseif ($value -eq '1') { $pale } else { $primary }
        Set-Cell $cells[$i] 'FillForegnd' $fill
        Set-Label $cells[$i] $value 14
    }
}
function Set-ProfileValues($Shape, $Values) {
    # Use the scaled group's local height, never a page coordinate or another theme's fill.
    $parentHeight="Sheet.$($Shape.ID)!Height"
    $count=0
    foreach ($s in $Shape.Shapes) {
        if ($s.NameU -notmatch '^Bar([1-6])(?:\.\d+)?$') { continue }
        $count++
        $value=[double]$Values[([int]$Matches[1]-1)]
        if ($value -eq 0) { Set-Cell $s 'FillPattern' 0 }
        else {
            $fraction=$value.ToString('R',[Globalization.CultureInfo]::InvariantCulture)
            Set-Cell $s 'Height' "$parentHeight*$fraction"
            Set-Cell $s 'PinY' 'Height*0.5'
        }
    }
    if ($count -ne 6) { throw 'Expected six editable bars in the profile master.' }
}
function Set-BarLevel($Shape, [double]$Level) {
    $span = (Get-Cell $Shape 'Width').ResultIU * $Level
    foreach ($s in $Shape.Shapes) {
        if ($s.NameU -match '^Level(?:\.\d+)?$') {
            if ($Level -eq 0) { Set-Cell $s 'FillPattern' 0 }
            else {
                (Get-Cell $s 'Width').ResultIU = $span
                (Get-Cell $s 'PinX').ResultIU = $span / 2
            }
        } elseif ($s.NameU -match '^Tick(?:\.\d+)?$') {
            (Get-Cell $s 'PinX').ResultIU = $span
        }
    }
}
function Set-KernelGrid($Shape, [int]$Size) {
    $windows=@($Shape.Shapes | Where-Object { $_.NameU -match '^Kernel[12](?:\.\d+)?$' })
    if ($windows.Count -ne 2) { throw 'Use the current Depthwise stencil for kernelSize.' }
    if ($Size -eq 1) { return }
    foreach ($tile in $windows) { Set-FilterGrid $tile $Size }
}
function Set-FilterGrid($tile, [int]$Size) {
    # Size each grid against its own face, not the whole channel panel.
    [void]$tile.AddSection(11) # Geometry2
    [void]$tile.AddRow(11,0,137) # Component header; X1/Y1 must be the first MoveTo.
    Set-Cell $tile 'Geometry2.NoFill' 1
    for ($i=1; $i -lt $Size; $i++) {
        $row=4*($i-1)+1
        for ($j=0; $j -lt 4; $j++) { [void]$tile.AddRow(11,($row+$j),(138+$j%2)) }
        Set-Cell $tile "Geometry2.X$row" "Width*$i/$Size"
        Set-Cell $tile "Geometry2.Y$row" 0
        Set-Cell $tile "Geometry2.X$($row+1)" "Width*$i/$Size"
        Set-Cell $tile "Geometry2.Y$($row+1)" 'Height'
        Set-Cell $tile "Geometry2.X$($row+2)" 0
        Set-Cell $tile "Geometry2.Y$($row+2)" "Height*$i/$Size"
        Set-Cell $tile "Geometry2.X$($row+3)" 'Width'
        Set-Cell $tile "Geometry2.Y$($row+3)" "Height*$i/$Size"
    }
}
function Add-SceneNode($Pg, $Master, $Node, $SheetHeight) {
    $shape = $Pg.Drop($Master, ($Node.x/72), (($SheetHeight-$Node.y)/72))
    $shape.NameU = $Node.id
    $keys=$Node.PSObject.Properties
    if ($keys['width']) { Set-Points $shape 'Width' $Node.width }
    if ($keys['height']) { Set-Points $shape 'Height' $Node.height }
    Set-Points $shape 'PinX' $Node.x
    Set-Points $shape 'PinY' ($SheetHeight-$Node.y)
    if ($Node.master -eq 'ChannelBand') {
        $size=if ($keys['fontPt']) { $Node.fontPt } else { 10 }
        Set-ChannelBand $shape $Node.channels $size
    } elseif ($keys['text']) {
        $size=if ($keys['fontPt']) { $Node.fontPt } else { 16 }
        Set-Label $shape $Node.text $size ([bool]($keys['bold'] -and $Node.bold))
    } elseif ($keys['fontPt']) { Set-RevisionFontSize $shape $Node.fontPt }
    if ($keys['values']) {
        if ($Node.master -in 'BlueProfile','GoldProfile') { Set-ProfileValues $shape $Node.values }
        else { Set-FeatureValues $shape $Node }
    }
    if ($keys['level']) { Set-BarLevel $shape $Node.level }
    if ($keys['faceRatio']) { Set-VolumeFace $shape $Node.master $Node.faceRatio }
    if ($keys['kernelSize']) { Set-KernelGrid $shape $Node.kernelSize }
    if ($keys['role']) { Set-NodePaint $shape $Node }
    if (!$customStyle) {
        if ($Node.master -in 'SlimVolume','WideVolume','Ribbon' -or ($keys['role'] -and $Node.master -eq 'Feature')) {
            Set-SolidRelief $shape
        } elseif ($Node.master -eq 'LayerBlock' -or ($keys['role'] -and $blockSizes.ContainsKey($Node.master))) {
            Add-BlockRelief $shape $Node.master
        }
    }
    return ,$shape
}
function Connect-Port($Cell, $Nodes, [string]$Port) {
    $id, $side, $at = $Port.Split(':')
    $f = if ($null -eq $at) { 0.5 } else { [double]$at }
    $shape = $Nodes[$id]
    $x,$y = switch ($side) {
        L { 0; 1-$f }
        R { 1; 1-$f }
        T { $f; 1 }
        B { $f; 0 }
    }
    $kind = $shape.Master.NameU
    if (!$flatBlocks -and $blockSizes.ContainsKey($kind)) {
        $w,$h,$d,$cut = $blockSizes[$kind]
        $offset = $x*($w+$d)
        $rise = $y*($h+$d)
        switch ($side) {
            B { $y = ($cut*[math]::Min(1.0,($offset/$w)) + [math]::Max(0.0,($offset-$w)))/($h+$d) }
            T { $y = 1-([math]::Max(0.0,($d-$offset)) + $cut*[math]::Max(0.0,(($offset-$d)/$w)))/($h+$d) }
            L { $x = [math]::Max(0.0,($rise-$h))/($w+$d) }
            R {
                $right = if ($rise -lt $cut) { $w*$rise/$cut }
                    elseif ($rise -lt ($cut+$d)) { $w+$rise-$cut }
                    elseif ($rise -gt ($h+$d-$cut)) { $d + ($h+$d-$rise)*$w/$cut }
                    else { $w+$d }
                $x = $right/($w+$d)
            }
        }
    } elseif ($kind -in 'Sum','Multiply','Add','Concat','Sigmoid' -and $f -ne 0.5) {
        # Preserve the requested ordinate, but glue to the ellipse rather than a box corner.
        $halfChord=[math]::Sqrt($f*(1-$f))
        switch ($side) {
            L { $x=0.5-$halfChord }
            R { $x=0.5+$halfChord }
            T { $y=0.5+$halfChord }
            B { $y=0.5-$halfChord }
        }
    } elseif (!$flatBlocks -and $kind -in 'FeatureMap','Ribbon','LayerBlock','ChannelBand') {
        # Ports follow the two beveled corners, not the rectangular selection box.
        if ($kind -eq 'LayerBlock') { $dx=9/66; $dy=9/48 }
        elseif ($kind -eq 'ChannelBand') { $dx=6/134; $dy=7/24 }
        else { $dx=7/97; $dy=if ($kind -eq 'Ribbon') { 14/32 } else { 14/48 } }
        switch ($side) {
            L { $x=$dx*[math]::Max(0.0,1-$f/$dy) }
            R { $x=1-$dx*[math]::Max(0.0,1-(1-$f)/$dy) }
            T { $y=1-$dy*[math]::Max(0.0,1-$f/$dx) }
            B { $y=$dy*[math]::Max(0.0,1-(1-$f)/$dx) }
        }
    } elseif (!$flatBlocks -and $kind -in 'LinearHead','Softmax','Loss') {
        if ($side -eq 'L' -and $f -lt 0.15) { $x=0.06 }
        if ($side -eq 'R' -and $f -gt 0.85) { $x=0.94 }
    } elseif ($kind -in 'SpatialPool','SpatialNorm' -and $side -in 'T','B' -and $f -ge (65/77)) {
        $y=if ($side -eq 'T') { 47/50 } else { 3/50 }
    } elseif ($kind -eq 'Probability' -and $side -in 'T','B') {
        $y = if ($side -eq 'T') { 0.875 } else { 0.125 }
    }
    $Cell.GlueToPos($shape,$x,$y)
}
function Add-SceneEdge($Pg, $Masters, $Nodes, $Edge, $SheetHeight) {
    $style = if ($Edge.PSObject.Properties['style']) { $Edge.style } else { 'Forward' }
    $line = $Pg.Drop($Masters[$style],1,1)
    Connect-Port (Get-Cell $line 'BeginX') $Nodes $Edge.from
    Connect-Port (Get-Cell $line 'EndX') $Nodes $Edge.to
    if ($line.Connects.Count -ne 2) { throw "Missing glue on $($Edge.from) -> $($Edge.to)" }
    if ($null -ne $turnPt) { Set-Points $line 'Rounding' $turnPt }
    if ($null -ne $arrowSize) { Set-Cell $line 'EndArrowSize' $arrowSize }
    if ($Edge.PSObject.Properties['role']) { Set-EdgePaint $line $Edge.role }
    # Project page offsets onto the rotated frame of the glued 1-D line.
    if ($Edge.PSObject.Properties['viaX']) {
        $axis='X'; $position=[double]$Edge.viaX; $dx='COS(Angle)'; $dy='(-SIN(Angle))'
    } elseif ($Edge.PSObject.Properties['viaY']) {
        $axis='Y'; $position=[double]($SheetHeight-$Edge.viaY); $dx='SIN(Angle)'; $dy='COS(Angle)'
    } else { return }
    $rail = $position.ToString('R',[Globalization.CultureInfo]::InvariantCulture) + ' pt'
    [void]$line.AddRow(10,2,139)
    [void]$line.AddRow(10,3,139)
    Set-Cell $line 'Geometry1.X2' "($rail-Begin$axis)*$dx"
    Set-Cell $line 'Geometry1.Y2' "($rail-Begin$axis)*$dy"
    Set-Cell $line 'Geometry1.X3' "Width+($rail-End$axis)*$dx"
    Set-Cell $line 'Geometry1.Y3' "($rail-End$axis)*$dy"
}
function New-MethodDrawing($Doc, $Library, $Recipe, [switch]$IncludeGallery) {
    $masters = @{}
    foreach ($m in $Library.Masters) { $masters[$m.NameU] = $m }
    # A previous 24-master stencil remains valid for drawings using just the original shapes.
    foreach ($sheet in $Recipe.pages) {
        foreach ($node in $sheet.nodes) {
            if (!$masters.ContainsKey($node.master)) { throw "Missing stencil master: $($node.master)" }
        }
        foreach ($edge in $sheet.edges) {
            $key = if ($edge.PSObject.Properties['style']) { $edge.style } else { 'Forward' }
            if (!$masters.ContainsKey($key)) { throw "Missing stencil master: $key" }
        }
    }
    $first = $true
    foreach ($sheet in $Recipe.pages) {
        if ($first) { $pg=Get-Indexed $Doc.Pages 'Item' @(1); $first=$false }
        else { $pg=$Doc.Pages.Add() }
        Set-PageLayout $pg $sheet.name $sheet.width $sheet.height
        $nodes = @{}
        foreach ($node in $sheet.nodes) {
            Write-Verbose "Dropping $($sheet.name)/$($node.id)"
            $nodes[$node.id] = Add-SceneNode $pg $masters[$node.master] $node $sheet.height
        }
        foreach ($edge in $sheet.edges) { Add-SceneEdge $pg $masters $nodes $edge $sheet.height }
    }
    if ($IncludeGallery) {
        foreach ($title in 'Gallery','GalleryPlus','GalleryOps') {
            $set = switch ($title) {
                'Gallery' { $baseMasters }
                'GalleryPlus' { $extraMasters }
                'GalleryOps' { $mechanismMasters + $detailMasters }
            }
            $keys = @($set | Where-Object { $masters.ContainsKey($_) })
            if (!$keys.Count) { continue }
            if ($title -in $Recipe.pages.name) { throw "$title page already exists." }
            $pg=$Doc.Pages.Add()
            $pitch = if ($title -eq 'Gallery') { 132 } else { 144 }
            $captionOffset = if ($title -eq 'Gallery') { 54 } else { 61 }
            $height = $pitch * [math]::Ceiling($keys.Count/4)
            Set-PageLayout $pg $title 864 $height
            for ($i=0; $i -lt $keys.Count; $i++) {
                $key=$keys[$i]; $x=108+216*($i%4); $y=$height-56-$pitch*[math]::Floor($i/4)
                $null=$pg.Drop($masters[$key],($x/72),($y/72))
                Add-Text $pg $x ($y-$captionOffset) 180 22 $key 15
            }
        }
    }
}
