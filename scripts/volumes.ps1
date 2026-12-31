#Requires -Version 5.1
# 用途：用可编辑的图像、通道叠层、采样窗口和响应条表达数据怎样变化，而非只写层名。

# Each slice shares an edge with the next. The end faces are on the outer contour,
# so the same left and right data ports still meet the stack at mid-height.
function Add-ChannelSolid($Pg, $W, $H, $Depth, $Rise, $Slices) {
    $dx=$Depth/$Slices; $dy=$Rise/$Slices
    for ($i=0; $i -lt $Slices; $i++) {
        $x=$dx*$i; $y=$dy*$i
        $cap=New-Box $Pg $x ($H+$y) ($W+$dx) $dy $light $white 0.65
        $cap.NameU='Cap'+($i+1)
        Set-Cell $cap 'Geometry1.X2' "Width*$W/($W+$dx)"
        Set-Cell $cap 'Geometry1.X4' 'Width-Geometry1.X2'
        $side=New-Path $Pg @(($x+$W),$y,($x+$W+$dx),($y+$dy),($x+$W+$dx),($y+$dy+$H),($x+$W),($y+$H),($x+$W),$y) $mapSide $white 0.65
        $side.NameU='Flank'+($i+1)
    }
    $front=New-Box $Pg 0 0 $W $H $blue $white 0.8
    $front.NameU='Front'
}

function New-VolumeArt($Pg, $Kind) {
    switch ($Kind) {
        'ImagePlane' {
            # A synthetic landscape, not a medical sample or a patch-token grid.
            $null=New-Box $Pg 8 8 80 58 $gold $tokenColor 0.8
            $null=New-Box $Pg 4 4 80 58 $blue $waveColor 0.8
            $sky=New-Box $Pg 0 0 80 58 $rampStart $waveColor
            Set-Gradient $sky $white $light
            Add-Disc $Pg 59 41 14 $gold $tokenColor
            $null=New-Path $Pg @(0,6,26,46,42,27,49,34,80,6,0,6) $deep $null
            $null=New-Path $Pg @(16,31,26,46,36,34,28,37,24,33,21,36,16,31) $white $null
            $null=New-Path $Pg @(0,0,0,12,13,19,36,9,64,25,80,18,80,0,0,0) $teal $null
        }
        { $_ -in 'SlimVolume','WideVolume' } {
            # Same front face and height. Only the represented channel depth changes.
            if ($Kind -eq 'SlimVolume') { Add-ChannelSolid $Pg 54 48 10 10 2 }
            else { Add-ChannelSolid $Pg 54 48 40 10 5 }
            foreach ($tile in @(@(0,12),@(9,24),@(18,12),@(36,36),@(45,24))) {
                $null=New-Box $Pg $tile[0] $tile[1] 9 12 $deep
            }
            Add-BlockDividers $Pg 0 0 6 4 9 12 $white
        }
        'LayerPlate' {
            Add-Slab $Pg 0 0 11 20 3 -Warm
        }
        { $_ -in 'PatchConv','StrideConv' } {
            # Highlight one non-overlapping sampling window on the input grid.
            $k = if ($Kind -eq 'PatchConv') { 4 } else { 2 }
            $n=2*$k; $step=48/$n
            $null=New-Box $Pg 0 0 48 48 $light $waveColor
            $null=New-Box $Pg 0 24 24 24 $gold
            Add-BlockDividers $Pg 0 0 $n $n $step $step $white
            $null=New-Box $Pg 0 24 24 24 $null $tokenColor 1.3
            Add-Wire $Pg @(24,48,66,33) -Color $tokenColor -Weight 0.85 -Dash -Plain
            Add-Wire $Pg @(24,24,66,15) -Color $tokenColor -Weight 0.85 -Dash -Plain
            Add-Slab $Pg 66 15 15 15 3 -Warm
        }
        { $_ -in 'SpatialPool','SpatialNorm' } {
            # Spatial reduction leaves a single response per channel.
            for ($i=2; $i -ge 0; $i--) {
                $x=$i*5; $y=$i*5
                $null=New-Box $Pg $x $y 36 40 $light $waveColor 0.95
            }
            Add-BlockDividers $Pg 0 0 4 4 9 10 $white
            $sym=if ($Kind -eq 'SpatialPool') { 'Avg' } else { 'L_{2}' }
            Add-Disc $Pg 32 23 31 $cream $tokenColor $sym 14
            Add-Wire $Pg @(48,25,63,25) -Weight 0.9
            $strip=New-Box $Pg 65 3 12 44 $blue $waveColor
            Set-Gradient $strip $rampStart $deep
            Add-BlockDividers $Pg 65 3 1 4 12 11 $white
        }
        { $_ -in 'BlueProfile','GoldProfile' } {
            $pale,$base,$edge=if ($Kind -eq 'BlueProfile') { $light,$deep,$waveColor } else { $cream,$amber,$tokenColor }
            $levels=0.25,0.8,0.45,1.0,0.65,0.35
            for ($i=0; $i -lt 6; $i++) {
                $x=16*$i
                $null=New-Box $Pg $x 0 16 38 $pale $white 0.8
                $bar=New-Box $Pg ($x+1) 0 14 (38*$levels[$i]) $base
                $bar.NameU='Bar'+($i+1)
            }
            $null=New-Box $Pg 0 0 96 38 $null $edge 0.8
        }
        default { throw "Unknown data master: $Kind" }
    }
}
