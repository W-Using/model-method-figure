#Requires -Version 5.1
# 用途：用原生可编辑图形展示概率分布、筛选、冲突裁决和特征加权机制。

function Add-SelectionCell($Pg, $X, $Y, $W, $H, $Fill, $Text) {
    $cell = New-Box $Pg ($X - $W / 2) ($Y - $H / 2) $W $H $Fill $ink
    Set-Label $cell $Text 13
}

function New-SelectionArt($Pg, $Kind) {
    switch ($Kind) {
        'Distribution' {
            Add-Text $Pg 80 62 160 20 'Class probabilities' 14
            Add-SelectionCell $Pg 40 36 80 26 $blue 'A'
            Add-SelectionCell $Pg 100 36 40 26 $cream 'B'
            Add-SelectionCell $Pg 140 36 40 26 $lavender 'C'
            Add-Text $Pg 40 10 80 20 '0.50' 13
            Add-Text $Pg 100 10 40 20 '0.25' 13
            Add-Text $Pg 140 10 40 20 '0.25' 13
        }
        'Threshold' {
            Add-Text $Pg 80 68 160 20 'Score threshold' 14
            Add-SelectionCell $Pg 40 40 80 22 $muted 'Reject'
            Add-SelectionCell $Pg 120 40 80 22 $light 'Keep'
            Add-Wire $Pg @(80,24,80,56) -Plain -Weight 1.6
            Add-Text $Pg 40 12 80 20 '*s* < 0.5' 13
            Add-Text $Pg 120 12 80 20 '*s* ≥ 0.5' 13
        }
        'SigmoidGate' {
            Add-SelectionCell $Pg 15 62 30 24 $light '*z*'
            Add-Wire $Pg @(30,62,48,62)
            Add-Disc $Pg 63 62 30 $cream $ink 'σ' 17
            Add-Wire $Pg @(78,62,107,62,107,34)
            Add-SelectionCell $Pg 15 18 30 24 $blue '*x*'
            Add-Wire $Pg @(30,18,91,18)
            Add-Disc $Pg 107 18 32 $white $ink
            Add-Disc $Pg 107 18 14 $white $ink
            Add-Disc $Pg 107 18 3 $ink
            Add-Wire $Pg @(123,18,143,18)
            Add-SelectionCell $Pg 158 18 30 24 $light '*y*'
        }
        'MaskMatrix' {
            $rows = @('1100','0110','1001')
            for ($r = 0; $r -lt 3; $r++) {
                for ($c = 0; $c -lt 4; $c++) {
                    $fill = if ($rows[$r][$c] -eq '1') { $blue } else { $muted }
                    $null = New-Box $Pg (21 * $c) (42 - 21 * $r) 19 19 $fill $ink
                }
            }
            Add-SelectionCell $Pg 104 44 20 20 $blue '1'
            Add-SelectionCell $Pg 104 17 20 20 $muted '0'
            Add-Text $Pg 143 44 54 20 'Valid' 13
            Add-Text $Pg 143 17 54 20 'Invalid' 13
        }
        'Filter' {
            Add-Text $Pg 25 68 50 20 'Feature' 13
            Add-Text $Pg 75 68 48 20 'Mask' 13
            Add-Text $Pg 147 68 54 20 'Kept' 13
            foreach ($y in 48,28,8) {
                $feature = switch ($y) { 48 { 'a' } 28 { 'b' } 8 { 'c' } }
                Add-SelectionCell $Pg 25 $y 34 20 $light $feature
                Add-Wire $Pg @(42,$y,60,$y)
                if ($y -eq 28) {
                    Add-SelectionCell $Pg 75 $y 30 20 $muted '0'
                } else {
                    Add-SelectionCell $Pg 75 $y 30 20 $cream '1'
                    Add-Wire $Pg @(90,$y,130,$y)
                    Add-SelectionCell $Pg 147 $y 34 20 $blue $feature
                }
            }
        }
        'Conflict' {
            Add-Text $Pg 27 52 54 20 'Label 1' 13
            Add-Text $Pg 129 52 54 20 'Label 2' 13
            Add-Disc $Pg 27 19 36 $light $ink 'A' 16
            Add-Text $Pg 78 19 42 34 '≠' 23
            Add-Disc $Pg 129 19 36 $cream $ink 'B' 16
        }
        'Arbitration' {
            Add-SelectionCell $Pg 30 59 60 24 $light 'A  0.8'
            Add-SelectionCell $Pg 30 15 60 24 $cream 'B  0.6'
            Add-Wire $Pg @(60,59,70,59,70,46,84,46)
            Add-Wire $Pg @(60,15,70,15,70,28,84,28)
            Add-SelectionCell $Pg 106 37 44 40 $white "Max`nconf."
            Add-Wire $Pg @(128,37,143,37)
            Add-Disc $Pg 158 37 30 $light $ink 'A' 15
        }
        'WeightedSum' {
            foreach ($i in 1,2) {
                $y = if ($i -eq 1) { 71 } else { 13 }
                $endY = if ($i -eq 1) { 58 } else { 26 }
                Add-SelectionCell $Pg 14 $y 28 26 $cream "*w*_{$i}"
                Add-Text $Pg 40 $y 22 22 '×' 15
                Add-SelectionCell $Pg 66 $y 28 26 $light "*x*_{$i}"
                Add-Wire $Pg @(80,$y,108,$y,108,$endY)
            }
            Add-Disc $Pg 108 42 32 $white $ink '+' 18
            Add-Wire $Pg @(124,42,143,42)
            Add-SelectionCell $Pg 158 42 30 26 $blue '*y*'
        }
        default { throw "Unknown selection master: $Kind" }
    }
}
