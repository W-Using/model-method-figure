#Requires -Version 5.1
# 用途：提供图元共享的学术配色、可编辑文字、短连线、圆形算子和立体特征块。
$ink = 'RGB(25,31,39)'
$white = 'RGB(255,255,255)'
$gray = 'RGB(111,129,143)'
$muted = 'RGB(232,232,232)'
$methodFont='Times New Roman'
$typeScale=1.0
$wirePt=1.1
$flatBlocks=$false

# In all themes: feature / highlight / auxiliary. Neutral strokes do not change roles.
function Set-MethodPalette([string]$Name) {
    switch ($Name) {
        'Classic' {
            $script:light='RGB(222,237,249)'; $script:blue='RGB(156,195,229)'; $script:deep='RGB(99,153,196)'
            $script:cream='RGB(255,245,207)'; $script:gold='RGB(255,232,159)'; $script:amber='RGB(228,185,76)'
            $script:lavender='RGB(225,230,246)'; $script:teal='RGB(24,113,124)'
            $script:waveColor='RGB(37,89,149)'; $script:tokenColor='RGB(153,107,22)'
            $script:mapSide='RGB(72,123,168)'; $script:blockSide='RGB(112,163,206)'
            $script:rampStart='RGB(237,245,251)'; $script:rampEnd='RGB(117,176,214)'
            $script:focus='RGB(225,166,41)'; $script:barStart='RGB(255,239,185)'; $script:barEnd='RGB(233,171,83)'
            $script:lossFill='RGB(255,232,211)'
        }
        'Sage' {
            $script:light='RGB(220,241,234)'; $script:blue='RGB(144,206,189)'; $script:deep='RGB(65,148,134)'
            $script:cream='RGB(255,237,218)'; $script:gold='RGB(251,188,153)'; $script:amber='RGB(211,119,84)'
            $script:lavender='RGB(219,232,243)'; $script:teal='RGB(62,84,152)'
            $script:waveColor='RGB(25,111,98)'; $script:tokenColor='RGB(161,72,39)'
            $script:mapSide=$deep; $script:blockSide=$deep
            $script:rampStart='RGB(241,250,246)'; $script:rampEnd='RGB(100,178,160)'
            $script:focus=$amber; $script:barStart=$cream; $script:barEnd=$amber; $script:lossFill=$cream
        }
        'Violet' {
            $script:light='RGB(237,231,252)'; $script:blue='RGB(187,172,229)'; $script:deep='RGB(127,103,182)'
            $script:cream='RGB(215,243,245)'; $script:gold='RGB(136,211,217)'; $script:amber='RGB(59,147,160)'
            $script:lavender='RGB(224,230,247)'; $script:teal='RGB(162,70,55)'
            $script:waveColor='RGB(98,74,152)'; $script:tokenColor='RGB(28,107,116)'
            $script:mapSide=$deep; $script:blockSide=$deep
            $script:rampStart='RGB(246,243,253)'; $script:rampEnd='RGB(160,139,212)'
            $script:focus=$amber; $script:barStart=$cream; $script:barEnd=$amber; $script:lossFill='RGB(255,228,215)'
        }
        default { throw "Unknown palette: $Name" }
    }
}

function Add-Text($Pg,$X,$Y,$W,$H,[string]$Text,[double]$Pt=14) {
    $s=New-Box $Pg ($X-$W/2) ($Y-$H/2) $W $H $null
    Set-Label $s $Text $Pt
}
function Add-Wire($Pg,[double[]]$Points,$Color=$ink,[double]$Weight=1.0,[switch]$Dash,[switch]$Plain) {
    # DrawLine creates 1-D children with absolute endpoints. A 2-D polyline inherits group scaling.
    $s=New-Path $Pg $Points $null $Color $Weight
    if ($Dash) { Set-Cell $s 'LinePattern' 2 }
    if (!$Plain) {
        Set-Cell $s 'EndArrow' 5
        Set-Cell $s 'EndArrowSize' 1
    }
}
function Add-Disc($Pg,$X,$Y,$Diameter,$Fill,$Stroke=$ink,[string]$Text='',[double]$Pt=14) {
    $r=$Diameter/2
    $s=$Pg.DrawOval((($X-$r)/72),(($Y-$r)/72),(($X+$r)/72),(($Y+$r)/72))
    Set-Paint $s $Fill $Stroke 1
    if ($Text) { Set-Label $s $Text $Pt }
}
function Add-Slab($Pg,$X,$Y,$W,$H,$Depth,[switch]$Warm) {
    if ($Warm) { $top=$cream; $base=$gold; $side=$amber }
    else { $top=$light; $base=$blue; $side=$deep }
    $r=$X+$W; $t=$Y+$H; $d=$Depth
    $null=New-Path $Pg @($X,$t,($X+$d),($t+$d),($r+$d),($t+$d),$r,$t,$X,$t) $top $white 0.65
    $null=New-Path $Pg @($r,$Y,($r+$d),($Y+$d),($r+$d),($t+$d),$r,$t,$r,$Y) $side $white 0.65
    $front=New-Box $Pg $X $Y $W $H $base $white 0.65
    Set-Gradient $front $top $base
}
