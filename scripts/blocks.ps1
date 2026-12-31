#Requires -Version 5.1
# 用途：在空白 Visio 页面上绘制张量、向量、通道、图像分块、卷积和池化机制图元。

function Add-BlockDividers($Pg, $X, $Y, $Cols, $Rows, $CellW, $CellH, $Color) {
    $right = $X + $Cols * $CellW
    $top = $Y + $Rows * $CellH
    for ($i = 1; $i -lt $Cols; $i++) {
        $u = $X + $i * $CellW
        Add-Wire $Pg @($u,$Y,$u,$top) -Color $Color -Weight 0.9 -Plain
    }
    for ($j = 1; $j -lt $Rows; $j++) {
        $v = $Y + $j * $CellH
        Add-Wire $Pg @($X,$v,$right,$v) -Color $Color -Weight 0.9 -Plain
    }
}

function Add-BlockPool($Pg, $Kind) {
    # Row-major order, starting at the upper left. Both operations use the same window.
    $values = 2,6,8,4
    if ($Kind -eq 'MaxPool') {
        $op = 'max'
        $result = ($values | Measure-Object -Maximum).Maximum
    } else {
        $op = 'mean'
        $result = ($values | Measure-Object -Average).Average
    }
    for ($i = 0; $i -lt 4; $i++) {
        $fill = if ($Kind -eq 'AvgPool' -or $values[$i] -eq $result) { $gold } else { $light }
        $cell = New-Box $Pg (32 * ($i % 2)) (32 * (1 - ($i -shr 1))) 32 32 $fill $gray
        Set-Label $cell $values[$i] 16
    }
    Add-Text $Pg 94 45 54 18 $op 14
    Add-Wire $Pg @(67,32,121,32)
    $outCell = New-Box $Pg 124 14 36 36 $gold $amber 1.2
    Set-Label $outCell $result 16
}

function New-BlockArt($Pg, $Kind) {
    switch ($Kind) {
        'Tensor' {
            for ($layer = 2; $layer -ge 0; $layer--) {
                $x = 14 * $layer; $y = 10 * $layer
                Add-Slab $Pg $x $y 84 56 4 -Warm:($layer -eq 1)
                Add-BlockDividers $Pg $x $y 6 4 14 14 $white
            }
        }
        'Vector' {
            $strip = New-Box $Pg 0 20 140 28 $blue $gray
            Set-Gradient $strip $light $deep
            Add-BlockDividers $Pg 0 20 7 1 20 28 $white
            for ($i = 1; $i -le 7; $i++) {
                Add-Text $Pg (20 * $i - 10) 9 20 18 "*v*_{${i}}" 14
            }
        }
        'ChannelStack' {
            $tones = $light,$blue,$deep,$gold
            $bands = '012110','120021','103210','021012','211320'
            for ($i = 0; $i -lt $bands.Count; $i++) {
                $x = 24 * $i
                for ($j = 0; $j -lt 6; $j++) {
                    $tone = $tones[[int]::Parse($bands[$i][$j])]
                    $null = New-Box $Pg $x (20 + 10 * $j) 18 10 $tone $white 0.6
                }
                Add-Text $Pg ($x + 9) 9 18 18 ('*c*_{' + ($i + 1) + '}') 14
            }
        }
        'PatchGrid' {
            $null = New-Box $Pg 0 0 96 72 $light $gray
            $null = New-Path $Pg @(0,14,31,58,68,17,84,32,96,17,96,0,0,0,0,14) $blue $null
            $null = New-Path $Pg @(0,27,32,11,60,37,96,8,96,0,0,0,0,27) $teal $null
            Add-BlockDividers $Pg 0 0 4 3 24 24 $white
            Add-Wire $Pg @(96,72,116,72) -Color $gray -Plain -Dash
            Add-Wire $Pg @(96,48,116,24) -Color $gray -Plain -Dash
            # Draw the selected tile and its exact 2x enlargement.
            foreach ($scale in 1,2) {
                $size = 24 * $scale
                $x = if ($scale -eq 1) { 72 } else { 116 }
                $null = New-Box $Pg $x (72 - $size) $size $size $light $amber 1.5
                Add-Disc $Pg ($x + $size/2) (72 - $size/2) (13 * $scale) $gold $amber
            }
        }
        'MultiScaleConv' {
            # Three parallel 1-D filters, aligned on the same central tap.
            Add-Wire $Pg @(0,36,17,36) -Plain
            Add-Wire $Pg @(17,9,17,63) -Plain
            Add-Wire $Pg @(149,9,149,63) -Plain
            Add-Wire $Pg @(149,36,166,36)
            foreach ($taps in 3,5,7) {
                $y = 63 - 27 * (($taps - 3) / 2)
                $x = 83 - 6 * $taps
                Add-Wire $Pg @(17,$y,$x,$y)
                Add-Wire $Pg @((166 - $x),$y,149,$y) -Plain
                $null = New-Box $Pg $x ($y - 9) (12 * $taps) 18 $blue $gray
                $null = New-Box $Pg 77 ($y - 9) 12 18 $gold $gray
                Add-BlockDividers $Pg $x ($y - 9) $taps 1 12 18 $white
            }
            Add-Disc $Pg 17 36 4 $ink
            Add-Disc $Pg 149 36 4 $ink
        }
        'DilatedConv' {
            # A 3 x 3 kernel with spacing 2 covers a 5 x 5 receptive field.
            $null = New-Box $Pg 0 0 70 70 $light $gray
            foreach ($x in 0,28,56) {
                foreach ($y in 0,28,56) {
                    $null = New-Box $Pg $x $y 14 14 $gold $amber
                }
            }
            Add-BlockDividers $Pg 0 0 5 5 14 14 $gray
            Add-Text $Pg 97 48 48 18 '*d* = 2' 14
            Add-Wire $Pg @(73,35,121,35)
            $null = New-Box $Pg 124 24 22 22 $gold $amber 1.2
        }
        { $_ -in 'MaxPool','AvgPool' } { Add-BlockPool $Pg $Kind }
        default { throw "Unknown block master: $Kind" }
    }
}
