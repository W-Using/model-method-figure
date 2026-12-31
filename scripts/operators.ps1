#Requires -Version 5.1
# 用途：用可缩放的原生几何图形展示六种算子的计算机制，文字由外部标签提供。

function New-OperatorArt($Pg, $Kind) {
    # Geometry in points, y up. Both side ports meet the contour at y = 25.
    switch ($Kind) {
        'Depthwise' {
            # Two representative channels, each with a separately editable filter.
            # The outer boundary is the operation, not a cross-channel connection.
            $panel=New-Box $Pg 0 0 78 54 $white $gray 0.65
            $panel.NameU='Boundary'
            for ($i=1; $i -le 2; $i++) {
                $y=if ($i -eq 1) { 39 } else { 15 }
                $color=if ($i -eq 1) { $blue } else { $deep }
                Add-Text $Pg 10 $y 20 19 "*X*_{${i}}" 13
                Add-Text $Pg 68 $y 20 19 "*Y*_{${i}}" 13
                foreach ($x in 20,50) {
                    $null=New-Path $Pg @($x,$y,($x+8),$y) $null $ink 0.8
                    $null=New-Path $Pg @(($x+8),$y,($x+4),($y+2),($x+4),($y-2),($x+8),$y) $ink $null
                }
                $filter=New-Box $Pg 29 ($y-10) 20 20 $color $white 0.5
                $filter.NameU="Kernel$i"
            }
        }
        'LayerNorm' {
            # Illustrative channels: mean 4, population SD sqrt(5). Right scale is
            # 25*sqrt(5)/3 pt per z unit; the SD cancels in the plotted displacement.
            $channels = 5,1,7,3
            for ($i = 0; $i -lt $channels.Count; $i++) {
                $x = 7.5 * $i
                $null = New-Box $Pg $x 0 5 (25 * $channels[$i] / 4) $light $waveColor 0.9
                $dy = 25 * ($channels[$i] - 4) / 3
                $base = 25 + [math]::Min(0.0,$dy)
                if ($dy -gt 0) { $fill = $blue; $edge = $waveColor }
                else { $fill = $gold; $edge = $tokenColor }
                $null = New-Box $Pg (40.5+$x) $base 5 ([math]::Abs($dy)) $fill $edge 0.9
            }
            Add-Wire $Pg @(0,0,27.5,0) -Color $gray -Plain
            Add-Wire $Pg @(0,25,27.5,25) -Color $tokenColor -Weight 1.3 -Dash -Plain
            Add-Wire $Pg @(40.5,25,68,25) -Color $ink -Plain
            $null = New-Path $Pg @(30,24,34,24,34,21.5,38,25,34,28.5,34,26,30,26,30,24) $ink $null
        }
        'Gelu' {
            $oval = $Pg.DrawOval(0,0,(58/72),(50/72))
            Set-Paint $oval $white $waveColor 1.1
            Set-Gradient $oval $white $cream
            Add-Wire $Pg @(5,14,53,14) -Color $gray -Weight 0.8 -Plain
            Add-Wire $Pg @(31,6,31,45) -Color $gray -Weight 0.8 -Plain
            # Phi(x) = 1/2 + phi(x) * (x + x^3/3 + x^5/15 + ...), x in [-2.5,1.75].
            $xy = [double[]]::new(70)
            $densityScale = 1 / [math]::Sqrt(2 * [math]::PI)
            for ($i = 0; $i -le 34; $i++) {
                $x = ($i - 20) / 8; $square = $x * $x
                $term = $x; $sum = $x
                for ($k = 3; $k -le 35; $k += 2) {
                    $term *= $square / $k
                    $sum += $term
                }
                $cdf = 0.5 + $densityScale * [math]::Exp(-$square / 2) * $sum
                $xy[2*$i] = 31 + 10 * $x
                $xy[2*$i+1] = 14 + 15 * $x * $cdf
            }
            $null = New-Path $Pg $xy $null $waveColor 2.1
        }
        'AxisOrder' {
            # One-to-one permutation: first strip moves to last, the others shift up.
            foreach ($y in 5,25) {
                $color = if ($y -eq 5) { $teal } else { $deep }
                Add-Wire $Pg @(18,$y,21,$y,47,($y+20),50,($y+20)) -Color $color -Weight 2.4 -Plain
            }
            # A white clearance at both crossings prevents false junctions.
            Add-Wire $Pg @(18,45,21,45,47,5,50,5) -Color $white -Weight 5 -Plain
            Add-Wire $Pg @(18,45,21,45,47,5,50,5) -Color $focus -Weight 2.6 -Plain
            $fills = $gold,$blue,$teal
            $edges = $tokenColor,$waveColor,$teal
            for ($i = 0; $i -lt 3; $i++) {
                $null = New-Box $Pg 0 (40-20*$i) 18 10 $fills[$i] $edges[$i]
                $null = New-Box $Pg 50 (20*((3-$i)%3)) 18 10 $fills[$i] $edges[$i]
            }
        }
        { $_ -in 'ExpandChannels','ReduceChannels' } {
            # Reflect the same projection and its tiled vectors about x = 34.
            $d = if ($Kind -eq 'ExpandChannels') { 1 } else { -1 }
            $a = 34 - 20*$d; $b = 34 + 17*$d
            $u = $a + 3*$d; $v = $b + 3*$d
            $null = New-Path $Pg @($a,33,$u,36,$v,49,$b,46,$a,33) $cream $tokenColor 0.85
            $null = New-Path $Pg @($b,1,$v,4,$v,49,$b,46,$b,1) $amber $tokenColor 0.85
            $face = New-Path $Pg @($a,14,$b,1,$b,46,$a,33,$a,14) $gold $tokenColor 1
            Set-Gradient $face $cream $gold
            foreach ($rows in 3,7) {
                $x = if ($rows -eq 3) { 29 - 29*$d } else { 29 + 29*$d }
                $h = 50 * $rows / 7; $y = 25 - $h/2
                $strip = New-Box $Pg $x $y 10 $h $blue $waveColor 1
                Set-Gradient $strip $light $rampEnd
                Add-BlockDividers $Pg $x $y 1 $rows 10 (50/7) $white
            }
        }
        default { throw "Unknown operator master: $Kind" }
    }
}
