#Requires -Version 5.1
# 用途：按指定宽高比调整特征正面及纹理，独立缩放每层的顶面和侧面，避免叠层拉宽正面。

function Set-VolumeFace($Shape, [string]$Kind, [double]$Ratio) {
    switch ($Kind) {
        'SlimVolume' { $last=2; $depth=10 }
        'WideVolume' { $last=5; $depth=40 }
        default { throw "Unknown volume master: $Kind" }
    }
    if ($Shape.Type -ne 2 -or $null -eq $Shape.ContainingPage) {
        throw "Expected a $Kind group on a drawing page."
    }
    $width=(Get-Cell $Shape 'Width').ResultIU
    $height=(Get-Cell $Shape 'Height').ResultIU
    $target=$height*48/58*$Ratio
    if (!($target -gt 0 -and $width-$target -gt 1e-12*$width)) {
        throw "$Kind requires a positive front width strictly smaller than the stack width."
    }

    # The face follows group height; every cap and flank splits the remaining depth.
    if ($Shape.Shapes.Count -ne (14+2*$last)) { throw "Unexpected $Kind child count." }
    $sx=(54+$depth)/$width
    $group="Sheet.$($Shape.ID)"
    $culture=[Globalization.CultureInfo]::InvariantCulture
    $face="$group!Height*48/58*"+$Ratio.ToString('R',$culture)
    $step="($group!Width-$face)/$last"
    foreach ($part in $Shape.Shapes) {
        if ($part.NameU -match '^(Cap|Flank)(\d+)(?:\.\d+)?$') {
            $idx=[int]$Matches[2]-1
            if ($Matches[1] -eq 'Cap') {
                Set-Cell $part 'Width' "$face+$step"
                Set-Cell $part 'PinX' "Width/2+$step*$idx"
                Set-Cell $part 'Geometry1.X2' $face
                Set-Cell $part 'Geometry1.X4' $step
            } else {
                Set-Cell $part 'Width' $step
                Set-Cell $part 'PinX' "$face+Width*($idx+0.5)"
            }
            continue
        }
        $x=(Get-Cell $part 'PinX').ResultIU*$sx
        $w=(Get-Cell $part 'Width').ResultIU*$sx
        if ($x-$w/2 -lt -0.001 -or $x+$w/2 -gt 54.001) {
            throw "Invalid $Kind native face geometry. Use the matching stencil."
        }
        if ($w -gt 0) { Set-Cell $part 'Width' ($face+'*'+($w/54).ToString('G12',$culture)) }
        Set-Cell $part 'PinX' ($face+'*'+($x/54).ToString('G12',$culture))
    }
}
