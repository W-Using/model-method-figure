#Requires -Version 5.1
# 用途：用可编辑的原生图形绘制网络计算路径、蒸馏关系、训练状态和梯度阻断标记。

function Add-NetworkBox($Pg, $X, $Y, $W, $H, $Text, $Fill, $Pt=13) {
    $box = New-Box $Pg $X $Y $W $H $Fill $ink
    Set-Label $box $Text $Pt
}

function New-NetworkArt($Pg, $Kind) {
    switch ($Kind) {
        'Transformer' {
            # Each skip starts at the input of its own sublayer.
            Add-Wire $Pg @(0,28,18,28)
            Add-Wire $Pg @(7,28,7,56,90,56,90,37)
            Add-Disc $Pg 7 28 3 $ink
            Add-NetworkBox $Pg 18 16 52 24 'Self-attn' $light
            Add-Wire $Pg @(70,28,81,28)
            Add-Disc $Pg 90 28 18 $gold $ink '+' 16
            Add-Wire $Pg @(99,28,117,28)
            Add-Wire $Pg @(106,28,106,0,166,0,166,19)
            Add-Disc $Pg 106 28 3 $ink
            Add-NetworkBox $Pg 117 16 31 24 'FFN' $light
            Add-Wire $Pg @(148,28,157,28)
            Add-Disc $Pg 166 28 18 $gold $ink '+' 16
        }
        'MultiHead' {
            Add-Wire $Pg @(0,36,11,36) -Plain
            Add-Wire $Pg @(11,10,11,62) -Plain
            Add-Disc $Pg 11 36 3 $ink
            $fills = $light,$blue,$lavender
            for ($i=0; $i -lt 3; $i++) {
                $y = 62 - 26*$i
                Add-Wire $Pg @(11,$y,24,$y)
                Add-NetworkBox $Pg 24 ($y-10) 48 20 ('Head ' + ($i+1)) $fills[$i]
                Add-Wire $Pg @(72,$y,86,$y)
                $null = New-Box $Pg 86 (48-24*$i) 8 24 $fills[$i] $ink
            }
            Add-NetworkBox $Pg 94 0 51 72 'Concat' $cream
        }
        'Attention' {
            # Dot-product attention: normalize the scores before multiplying by V.
            Add-Disc $Pg 10 70 20 $light $ink '*Q*'
            Add-Disc $Pg 10 40 20 $light $ink '*K*'
            Add-Disc $Pg 10 10 20 $gold $ink '*V*'
            Add-Wire $Pg @(20,70,54,70,54,52)
            Add-Wire $Pg @(20,40,35,40)
            Add-NetworkBox $Pg 35 28 38 24 '*QK*^{T}' $blue 14
            Add-Wire $Pg @(73,40,86,40)
            Add-NetworkBox $Pg 86 28 53 24 'Softmax' $lavender
            Add-Wire $Pg @(139,40,152,40)
            Add-Wire $Pg @(20,10,163,10,163,29)
            Add-Disc $Pg 163 40 22 $gold $ink '×' 17
        }
        'Residual' {
            Add-Wire $Pg @(0,32,10,32) -Plain
            Add-Wire $Pg @(10,32,10,64,110,64,110,42)
            Add-Text $Pg 60 51 22 20 '*x*' 15
            Add-Wire $Pg @(10,32,10,12,31,12)
            Add-Disc $Pg 10 32 3 $ink
            Add-NetworkBox $Pg 31 0 56 24 '*F*(*x*)' $light 15
            Add-Wire $Pg @(87,12,110,12,110,22)
            Add-Disc $Pg 110 32 20 $gold $ink '+' 17
        }
        'TeacherStudent' {
            Add-Wire $Pg @(0,40,7,40) -Plain
            Add-Wire $Pg @(7,40,7,58,19,58)
            Add-Wire $Pg @(7,40,7,22,19,22)
            Add-Disc $Pg 7 40 3 $ink
            Add-NetworkBox $Pg 19 46 55 24 'Teacher' $light
            Add-NetworkBox $Pg 19 10 55 24 'Student' $cream
            Add-Wire $Pg @(74,58,140,58)
            Add-Text $Pg 107 70 66 20 'soft targets' 13
            Add-Wire $Pg @(74,22,140,22)
            Add-Text $Pg 107 10 66 20 'predictions' 13
            Add-NetworkBox $Pg 140 8 34 64 "KD`nloss" $lavender 14
        }
        'Frozen' {
            $null = New-Box $Pg 0 0 112 44 $light $deep
            # Three diameters and six forked tips, centered at (22,22).
            Add-Wire $Pg @(22,6,22,38) -Color $deep -Weight 2 -Plain
            Add-Wire $Pg @(8.14,14,35.86,30) -Color $deep -Weight 2 -Plain
            Add-Wire $Pg @(8.14,30,35.86,14) -Color $deep -Weight 2 -Plain
            foreach ($tip in @(
                @(17,35,22,30,27,35), @(17,9,22,14,27,9),
                @(8.24,24.17,15.07,26,13.24,32.83), @(30.76,11.17,28.93,18,35.76,19.83),
                @(8.24,19.83,15.07,18,13.24,11.17), @(30.76,32.83,28.93,26,35.76,24.17)
            )) { Add-Wire $Pg $tip -Color $deep -Weight 1.7 -Plain }
            Add-Text $Pg 76 22 68 24 'Frozen' 15
        }
        'Trainable' {
            $null = New-Box $Pg 0 0 112 44 $cream $amber
            $null = New-Path $Pg @(18,39,25,33,28,28,29,22,33,27,35,21,35,16,33,11,29,7,24,5,19,5,14,7,10,11,9,17,11,22,14,26,14,20,18,24,20,31,18,39) $gold $amber 1.2
            $null = New-Path $Pg @(23,25,28,17,28,13,26,10,23,8,19,9,16,12,16,16,19,19,19,15,22,19,23,25) $amber $null
            Add-Text $Pg 76 22 68 24 'Trainable' 15
        }
        'StopGradient' {
            # Forward identity; only the backward path terminates at the bar.
            Add-Text $Pg 70 52 106 20 'Stop gradient' 14
            Add-Disc $Pg 11 31 22 $light $ink '*x*' 16
            Add-Wire $Pg @(22,31,118,31)
            Add-Disc $Pg 129 31 22 $light $ink '*x*' 16
            Add-Wire $Pg @(129,20,129,10,72,10) -Color $gray -Dash
            Add-Wire $Pg @(70,1,70,19) -Color $amber -Weight 3 -Plain
            Add-Text $Pg 57 10 18 20 '0' 15
        }
        default { throw "Unknown network master: $Kind" }
    }
}
