#Requires -Version 5.1
# 用途：将同一路特征的颜色延续到网络块、特征格和连线；只改实例，不改模具和计算图。
$turnPt=$null
$arrowSize=$null
$customRoles=@{}
$branchRoles=@{
    branchA=@{fill='RGB(156,195,229)'; light='RGB(222,237,249)'; side='RGB(102,156,203)'; trace='RGB(43,100,154)'}
    branchB=@{fill='RGB(255,232,159)'; light='RGB(255,245,207)'; side='RGB(228,185,76)'; trace='RGB(159,98,15)'}
    branchC=@{fill='RGB(217,195,237)'; light='RGB(240,230,250)'; side='RGB(174,140,202)'; trace='RGB(113,71,156)'}
}
$branchRoles.apricot=@{fill='RGB(250,216,192)'; light='RGB(252,234,220)'; side='RGB(247,187,142)'; trace='RGB(165,83,41)'}
$branchShapes='Encoder','Fusion','Projection','Feature','Label','Sum','Multiply','Add','Concat','Sigmoid','LayerBlock','Ribbon','FeatureMap','Coefficient','Depthwise'
$sharedHue='RGB(144,170,219)'
$fusionStart='RGB(255,217,101)'
$fusionEnd='RGB(158,94,206)'

function Assert-PaintRole([string]$Kind, $Role) {
    if ($Role -is [string]) {
        if (!$Role.Length) { throw 'Select a nonempty role name.' }
        if ($customRoles.ContainsKey($Role)) {
            if ($Kind -in $arrowNames) {
                if (!$customRoles[$Role].stroke) { throw "Connector role '$Role' needs a stroke." }
                return
            }
            if ($Kind -in 'Label','Frame','Sum','Multiply','Add','Concat','Sigmoid') { return }
            if ($flatBlocks -and $Kind -in 'Encoder','Fusion','Projection','LinearHead','Softmax','Loss') { return }
            throw "Use a flat shape, Label or Frame for role '$Role', not $Kind."
        }
        if ($Role -cin $branchRoles.Keys -and $Kind -in ($branchShapes+$arrowNames)) { return }
        if ($Role -ceq 'fused' -and $Kind -in 'Ribbon','FeatureMap') { return }
        if ($Role -ceq 'junction' -and $Kind -eq 'Concat') { return }
        if ($Role -ceq 'anchor' -and $Kind -eq 'Frame') { return }
        if ($Role -ceq 'neutral' -and $Kind -eq 'Label') { return }
        if ($Role -ceq 'stem' -and $Kind -eq 'Forward') { return }
    }
    throw "Unknown or incompatible role '$Role' on $Kind."
}

# Keep relief vector-only: a short neutral offset, never a bitmap blur.
function Set-SolidRelief($Shape) {
    Set-Cell $Shape 'ShdwPattern' 1
    Set-Cell $Shape 'ShdwForegnd' 'RGB(195,195,195)'
    Set-Cell $Shape 'ShdwForegndTrans' 0
    Set-Cell $Shape 'ShapeShdwType' 1
    Set-Cell $Shape 'ShapeShdwShow' 2
    Set-Points $Shape 'ShapeShdwBlur' 0
    Set-Points $Shape 'ShapeShdwOffsetX' 1.8
    Set-Points $Shape 'ShapeShdwOffsetY' -1.8
}

# Native blur rasterizes in PDF. Visio may repaint instance children above
# inherited faces on reopen, so draw only outside the bottom/right outline.
function Add-BlockRelief($Shape, $Kind) {
    if ($Kind -eq 'LayerBlock') { $w=57; $h=39; $d=9; $cut=0 }
    else { $w,$h,$d,$cut=$blockSizes[$Kind] }
    $right=$w+$d; $top=$h+$d
    Set-Cell $Shape 'TxtPinX' "Width*$w/(2*$right)"
    Set-Cell $Shape 'TxtPinY' "Height*$h/(2*$top)"
    Set-Cell $Shape 'ShdwPattern' 0
    Set-Cell $Shape 'ShapeShdwShow' 2
    $parent="Sheet.$($Shape.ID)!"
    $width=72*(Get-Cell $Shape 'Width').ResultIU
    $height=72*(Get-Cell $Shape 'Height').ResultIU
    $x=$width*$w/$right; $y=$height*$cut/$top
    $bevel=$height*($cut+$d)/$top; $rim=$height-$y
    $culture=[Globalization.CultureInfo]::InvariantCulture
    $stripWidth=(1+0.8/$width).ToString('R',$culture)
    $stripHeight=(($rim+0.8)/$height).ToString('R',$culture)
    $step=0
    foreach ($shade in 148,170,195,220,242) {
        $a=$step*0.8; $step++; $b=$step*0.8
        $outline=[double[]]@($a,(-$a),($x+$a),($y-$a),($width+$a),($bevel-$a),($width+$a),($rim-$a),
            ($width+$b),($rim-$b),($width+$b),($bevel-$b),($x+$b),($y-$b),$b,(-$b),$a,(-$a))
        $layer=$Shape.DrawPolyline($outline,0)
        $layer.NameU="Relief$step"
        Set-Paint $layer "RGB($shade,$shade,$shade)" $null
        # Pin the strip's left and bottom edges as fractions of the parent.
        $sx=($a/$width).ToString('R',$culture); $sy=($b/$height).ToString('R',$culture)
        Set-Cell $layer 'Width' "${parent}Width*$stripWidth"
        Set-Cell $layer 'Height' "${parent}Height*$stripHeight"
        Set-Cell $layer 'PinX' "Width/2+${parent}Width*$sx"
        Set-Cell $layer 'PinY' "Height/2-${parent}Height*$sy"
    }
}

function Set-ChannelBand($Shape, $Channels, $Size) {
    $count=0
    foreach ($part in $Shape.Shapes) {
        if ($part.NameU -match '^(Cell|Cap)([1-8])(?:\.\d+)?$') {
            $entry=$Channels[([int]$Matches[2]-1)]
            $tone=$branchRoles[$entry.role]
            if ($Matches[1] -eq 'Cap') { Set-Cell $part 'FillForegnd' $tone.light; continue }
            # Keep a channel's tones when it moves. The front is deeper than the cap.
            if (!$customStyle) { Set-ContinuousFill $part $tone.light $tone.side }
            else { Set-ContinuousFill $part $tone.light $tone.fill }
            Set-Label $part $entry.text $Size
            $count++
        } elseif ($part.NameU -match '^Side(?:\.\d+)?$') {
            Set-Cell $part 'FillForegnd' $branchRoles[$Channels[-1].role].side
        }
    }
    if ($count -ne 8) { throw 'Expected eight editable cells in the ChannelBand stencil.' }
}

function Set-NodePaint($Shape, $Node) {
    $paint=$customRoles[$Node.role]
    if ($paint) {
        Set-Paint $Shape $paint.fill $paint.stroke $paint.linePt
        Set-Points $Shape 'Rounding' $paint.radiusPt
        if ($paint.ink) { Set-Cell $Shape 'Char.Color' $paint.ink }
        return
    }
    switch ($Node.role) {
        'anchor' { Set-Cell $Shape 'LinePattern' 0; return }
        'neutral' { Set-Paint $Shape 'RGB(241,244,247)' $white 0.7; return }
        'junction' {
            $Shape.Text=''
            Set-Paint $Shape $ink $null
            return
        }
    }
    $t=$branchRoles[$Node.role]
    $kind=$Node.master
    if ($kind -in 'Ribbon','FeatureMap') {
        if ($Node.role -eq 'fused') { Set-StripFill $Shape $fusionStart $fusionEnd }
        elseif ($kind -eq 'Ribbon' -and $Node.role -ne 'branchA') { Set-StripFill $Shape $sharedHue $t.fill }
        else { Set-StripFill $Shape $t.light $t.fill }
        return
    }
    if ($kind -eq 'Depthwise') {
        # Preserve the branch across the channel stack; contrast the raised kernel.
        $window=if ($Node.role -eq 'branchB') { $branchRoles.branchA } else { $branchRoles.branchB }
        $faces=$Shape.Shapes
        foreach ($face in $faces) {
            $color=switch -Regex ($face.NameU) {
                '^Cap\d+' { $t.light }
                '^Flank\d+' { $t.side }
                '^Front(?:\.\d+)?$' { $t.fill }
                '^Kernel(?:\.\d+)?$' { $window.fill }
            }
            if ($color) { Set-Cell $face 'FillForegnd' $color }
        }
        # The two unnamed window faces immediately precede the gridded front.
        Set-Cell (Get-Indexed $faces 'Item' @(($faces.Count-2))) 'FillForegnd' $window.light
        Set-Cell (Get-Indexed $faces 'Item' @(($faces.Count-1))) 'FillForegnd' $window.side
        return
    }
    if ($kind -eq 'Coefficient') {
        if ($flatBlocks) { Set-Cell $Shape 'FillForegnd' $t.fill }
        else { Set-ContinuousFill $Shape $t.fill $sharedHue }
        return
    }
    if ($kind -eq 'Label') { Set-Paint $Shape $t.fill $white 0.7; return }
    if ($kind -eq 'Feature') {
        # A continuous tonal progression, not a binary on/off pattern.
        foreach ($part in $Shape.Shapes) {
            if ($part.NameU -match '^Cell([1-4])(?:\.\d+)?$') {
                switch ($Matches[1]) {
                    '1' { Set-Cell $part 'FillForegnd' $t.light }
                    '2' { Set-Gradient $part $t.fill $t.light }
                    '3' { Set-Cell $part 'FillForegnd' $t.fill }
                    '4' { Set-Gradient $part $t.side $t.fill }
                }
            } elseif ((Get-Cell $part 'Height').ResultIU -gt (Get-Cell $Shape 'Height').ResultIU/2) {
                Set-Cell $part 'FillForegnd' $t.side
            } else { Set-Cell $part 'FillForegnd' $t.light }
        }
    } elseif ($blockSizes.ContainsKey($kind) -or $kind -eq 'LayerBlock') {
        if ($flatBlocks) { Set-Paint $Shape $t.fill $t.trace; return }
        # Both wedge and rectangular blocks have top, side, front order.
        if ($Shape.Shapes.Count -ne 3) { throw "Expected a three-face $kind master." }
        $faces=$Shape.Shapes
        if ($customStyle) {
            Set-Cell (Get-Indexed $faces 'Item' @(1)) 'FillForegnd' $t.light
            Set-Cell (Get-Indexed $faces 'Item' @(2)) 'FillForegnd' $t.side
        } else {
            Set-ContinuousFill (Get-Indexed $faces 'Item' @(1)) $t.light $t.fill
            Set-ContinuousFill (Get-Indexed $faces 'Item' @(2)) $t.fill $t.side
        }
        $front=Get-Indexed $faces 'Item' @(3)
        Set-Cell $front 'FillPattern' 1
        Set-Cell $front 'FillForegnd' $t.fill
    }
    # Circular operators retain their white master face even on a named branch.
}

function Set-EdgePaint($Line, [string]$Role) {
    $paint=$customRoles[$Role]
    if ($paint) {
        Set-Cell $Line 'LineColor' $paint.stroke
        Set-Points $Line 'LineWeight' $paint.linePt
        return
    }
    if ($Role -eq 'stem') { Set-Cell $Line 'EndArrow' 0; return }
    Set-Cell $Line 'LineColor' $branchRoles[$Role].trace
    Set-Points $Line 'LineWeight' 1.55
    if ($null -eq $arrowSize) { Set-Cell $Line 'EndArrowSize' 1 }
}
