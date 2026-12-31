#Requires -Version 5.1
# 用途：从空白 Visio 页面绘制原创模型图元，生成不含论文、位图和外部链接的可拖放模具。
$arrowNames = 'Forward','Auxiliary','Transfer'
$baseMasters = @(
    'Signal','Maps','Tokens','Matrix',
    'Encoder','Fusion','Projection','Feature',
    'Mask','Weight','Probability','LinearHead',
    'Softmax','Loss','Sum','Multiply',
    'Add','Concat','Sigmoid','Frame',
    'Forward','Auxiliary','Transfer','Label'
)
$blockMasters = 'Tensor','Vector','ChannelStack','PatchGrid','MultiScaleConv','DilatedConv','MaxPool','AvgPool'
$networkMasters = 'Transformer','MultiHead','Attention','Residual','TeacherStudent','Frozen','Trainable','StopGradient'
$selectionMasters = 'Distribution','Threshold','SigmoidGate','MaskMatrix','Filter','Conflict','Arbitration','WeightedSum'
$extraMasters = $blockMasters + $networkMasters + $selectionMasters
$volumeMasters = 'ImagePlane','SlimVolume','WideVolume','LayerPlate','PatchConv','StrideConv','SpatialPool','SpatialNorm','BlueProfile','GoldProfile'
$operatorMasters = 'Depthwise','LayerNorm','Gelu','AxisOrder','ExpandChannels','ReduceChannels'
$mechanismMasters = $volumeMasters + $operatorMasters
$detailMasters = 'FeatureMap','Ribbon','LayerBlock','Coefficient','ChannelBand'
$masterNames = $baseMasters + $extraMasters + $mechanismMasters + $detailMasters

function Set-Paint($Shape, $Fill, $Stroke, $Weight=0.85) {
    Set-Cell $Shape 'ShdwPattern' 0
    if ($Fill) {
        Set-Cell $Shape 'FillPattern' 1
        Set-Cell $Shape 'FillForegnd' $Fill
    } else { Set-Cell $Shape 'FillPattern' 0 }
    if ($Stroke) {
        Set-Cell $Shape 'LinePattern' 1
        Set-Cell $Shape 'LineColor' $Stroke
        Set-Points $Shape 'LineWeight' $Weight
    } else { Set-Cell $Shape 'LinePattern' 0 }
}
function Set-Gradient($Shape, $Start, $End) {
    Set-Cell $Shape 'FillGradientEnabled' 'FALSE'
    if ($flatBlocks) { Set-Cell $Shape 'FillForegnd' $End; Set-Cell $Shape 'FillPattern' 1; return }
    Set-Cell $Shape 'FillBkgnd' $Start
    Set-Cell $Shape 'FillForegnd' $End
    Set-Cell $Shape 'FillPattern' 25
}
function Set-Label($Shape, [string]$Text, [double]$Pt=16, [bool]$Bold=$false) {
    Assert-English $Text
    # New labels only. Visio Characters counts UTF-16 code units like .NET strings.
    $plain = [Text.StringBuilder]::new()
    $runs = [Collections.Generic.List[object]]::new()
    foreach ($m in [regex]::Matches($Text, '([_^])\{([^{}]+)\}|\*([^*]+)\*|[\s\S]')) {
        $start = $plain.Length
        if ($m.Groups[1].Success) {
            [void]$plain.Append($m.Groups[2].Value)
            $pos = if ($m.Groups[1].Value -eq '_') { 2 } else { 1 }
            $runs.Add(@($start,$plain.Length,4,$pos))
        } elseif ($m.Groups[3].Success) {
            [void]$plain.Append($m.Groups[3].Value)
            $runs.Add(@($start,$plain.Length,2,(2 -bor [int]$Bold)))
        } else { [void]$plain.Append($m.Value) }
    }
    $Shape.Text = $plain.ToString()
    $fontFormula='FONT("'+$methodFont+'")'
    Set-Cell $Shape 'Char.Font' $fontFormula
    Set-Cell $Shape 'Char.AsianFont' $fontFormula
    Set-Points $Shape 'Char.Size' ($Pt*$typeScale)
    Set-Cell $Shape 'Char.Color' $ink
    Set-Cell $Shape 'Char.Style' ([int]$Bold)
    Set-Cell $Shape 'Para.HorzAlign' 1
    Set-Cell $Shape 'VerticalAlign' 1
    foreach ($name in 'LeftMargin','RightMargin','TopMargin','BottomMargin') { Set-Cell $Shape $name 0 }
    foreach ($run in $runs) {
        $ch = $Shape.Characters
        $ch.Begin = $run[0]; $ch.End = $run[1]
        [void][System.__ComObject].InvokeMember('CharProps',[Reflection.BindingFlags]::SetProperty,$null,$ch,@($run[2],$run[3]))
    }
}
function New-Box($Pg, $X, $Y, $W, $H, $Fill, $Stroke=$null, $Weight=0.85) {
    $shape = $Pg.DrawRectangle(($X/72),($Y/72),(($X+$W)/72),(($Y+$H)/72))
    Set-Paint $shape $Fill $Stroke $Weight
    return ,$shape
}
function New-Path($Pg, [double[]]$Points, $Fill, $Stroke, $Weight=0.85) {
    for ($i=0; $i -lt $Points.Length; $i++) { $Points[$i] /= 72 }
    $shape = $Pg.DrawPolyline($Points, 0)
    Set-Paint $shape $Fill $Stroke $Weight
    return ,$shape
}
# The renderer also uses these dimensions to glue ports on the sloped faces.
$blockSizes = @{Encoder=@(108,78,9,15);Fusion=@(108,78,9,15);Projection=@(57,39,6,5)}
function New-Block($Pg, $Name) {
    $w,$h,$d,$cut = $blockSizes[$Name]
    if ($Name -eq 'Encoder') { $top=$light; $bottom=$blue; $side=$blockSide }
    else { $top=$cream; $bottom=$gold; $side=$amber }
    if ($flatBlocks) {
        $null=New-Box $Pg 0 0 ($w+$d) ($h+$d) $bottom $side
        return
    }
    $r = $w + $d; $y = $h - $cut
    $null = New-Path $Pg @(0,$h,$d,($h+$d),$r,($y+$d),$w,$y,0,$h) $top $white 1
    $null = New-Path $Pg @($w,$cut,$r,($cut+$d),$r,($y+$d),$w,$y,$w,$cut) $side $white 1
    $front = New-Path $Pg @(0,0,$w,$cut,$w,$y,0,$h,0,0) $bottom $white 1
    Set-Gradient $front $top $bottom
}
function New-Grid($Pg, $Kind) {
    switch ($Kind) {
        'Matrix'  { $cols=7; $rows=4; $cw=14; $ch=14 }
        'Feature' { $cols=4; $rows=1; $cw=23; $ch=25 }
        'Mask'    { $cols=3; $rows=1; $cw=27; $ch=26 }
    }
    $ramp = $rampStart,$light,$blue,$rampEnd
    for ($i=0; $i -lt $cols; $i++) {
        $x=$cw*$i; $r=$x+$cw
        if ($Kind -eq 'Feature') {
            $null = New-Path $Pg @($x,$ch,($x+6),($ch+7),($r+6),($ch+7),$r,$ch,$x,$ch) $light $white 1
            if ($i -eq ($cols-1)) {
                $null = New-Path $Pg @($r,0,($r+6),7,($r+6),($ch+7),$r,$ch,$r,0) $deep $white 1
            }
        }
        for ($j=0; $j -lt $rows; $j++) {
            $fill = $ramp[($i*3+$j*2+1)%4]
            if ($Kind -eq 'Mask') { $fill = if ($i -eq 2) { $muted } else { $light } }
            $line = if ($Kind -eq 'Feature') { $white } else { $gray }
            $cell = New-Box $Pg $x ($ch*$j) $cw $ch $fill $line 0.7
            if ($Kind -ne 'Matrix') { $cell.NameU = 'Cell' + ($i+1) }
            if ($Kind -eq 'Mask') { Set-Label $cell (@('1','1','0')[$i]) }
        }
    }
}
# Discrete channel identities, unlike the continuous shading of a pooled vector.
function New-ChannelBand($Pg) {
    $d=if ($flatBlocks) { 0 } else { 6 }
    $suffixes='1','2','','n'
    for ($i=0; $i -lt 8; $i++) {
        $l=16*$i; $r=$l+16; $n=$i+1
        if ($i -lt 4) { $hue=$blue; $pale=$light; $edge=$deep; $letter='a' }
        else { $hue=$gold; $pale=$cream; $edge=$amber; $letter='b' }
        if ($d) {
            $top=New-Path $Pg @($l,17,($l+$d),24,($r+$d),24,$r,17,$l,17) $pale $white 0.7
            $top.NameU="Cap$n"
            if ($n -eq 8) {
                $end=New-Path $Pg @($r,0,($r+$d),7,($r+$d),24,$r,17,$r,0) $edge $white 0.7
                $end.NameU='Side'
            }
        }
        $cell=New-Box $Pg $l 0 16 17 $hue $white 0.7
        $cell.NameU="Cell$n"
        Set-ContinuousFill $cell $pale $hue
        $suffix=$suffixes[$i%4]
        $caption=if ($suffix) { "*$letter*_{${suffix}}" } else { '...' }
        Set-Label $cell $caption 10
    }
}
# A single pair of stops spans the group. Dividers are strokes, not six independent fills.
function Set-ContinuousFill($Shape, $Start, $End) {
    if ($flatBlocks) { Set-Cell $Shape 'FillForegnd' $End; return }
    Set-Cell $Shape 'FillGradientEnabled' 'TRUE'
    Set-Cell $Shape 'FillGradientAngle' '45 deg'
    # Visio exposes FillGradient via CellsSRC: section 249, color / transparency / position.
    for ($i=0; $i -lt 2; $i++) {
        $color=if ($i) { $End } else { $Start }
        (Get-Indexed $Shape 'CellsSRC' @([int16]249,[int16]$i,[int16]0)).FormulaU=$color
        (Get-Indexed $Shape 'CellsSRC' @([int16]249,[int16]$i,[int16]1)).FormulaU='0'
        (Get-Indexed $Shape 'CellsSRC' @([int16]249,[int16]$i,[int16]2)).FormulaU=[string]$i
    }
}
function New-FeatureStrip($Pg, $Kind) {
    $map=$Kind -eq 'FeatureMap'
    $h=if ($map) { 34 } else { 18 }
    $dx=7; $dy=14
    if ($flatBlocks) { $dx=0; $dy=0 }
    if ($dy) {
        $top=New-Path $Pg @(0,$h,$dx,($h+$dy),(90+$dx),($h+$dy),90,$h,0,$h) $light $white 0.9
        $side=New-Path $Pg @(90,0,(90+$dx),$dy,(90+$dx),($h+$dy),90,$h,90,0) $deep $white 0.9
        $top.NameU='Top'; $side.NameU='Side'
    }
    $front=New-Box $Pg 0 0 90 $h $blue $white 0.9
    $front.NameU='Front'
    for ($x=15; $x -lt 90; $x+=15) {
        $xy=if ($dy) { $x,0,$x,$h,($x+$dx),($h+$dy) } else { $x,0,$x,$h }
        $separator=New-Path $Pg $xy $null $white 0.85
        $separator.NameU='Seam'+($x/15)
    }
    if ($map) {
        foreach ($y in 11,23) {
            $xy=if ($dy) { 0,$y,90,$y,(90+$dx),($y+$dy) } else { 0,$y,90,$y }
            $separator=New-Path $Pg $xy $null $white 0.65
            $separator.NameU='Row'+$y
        }
    }
}
function Set-StripFill($Shape, $Start, $End) {
    if (!$flatBlocks) { Set-Cell $Shape 'FillBkgnd' $Start }
    Set-Cell $Shape 'FillForegnd' $End
}
function Initialize-Strip($Shape, $Start, $End) {
    Set-StripFill $Shape $Start $End
    $group="Sheet.$($Shape.ID)!"
    # UseGroupGradient shares coordinates, not colors. Each face needs explicit
    # stops, linked to one editable pair on the group even after a master drop.
    if (!$flatBlocks) { Set-ContinuousFill $Shape 'FillBkgnd' 'FillForegnd' }
    foreach ($surface in $Shape.Shapes) {
        if ($surface.NameU -notin 'Front','Top','Side') { continue }
        Set-ContinuousFill $surface ($group+'FillBkgnd') ($group+'FillForegnd')
        if (!$flatBlocks) { Set-Cell $surface 'UseGroupGradient' 'TRUE' }
    }
}
function New-SymbolArt($Pg, $Kind) {
    switch ($Kind) {
        'Signal' {
            $frame = New-Box $Pg 0 0 132 50 $white $gray
            Set-Points $frame 'Rounding' 4
            $xy = [double[]]::new(242)
            for ($i=0; $i -le 120; $i++) {
                $t=$i%40; $y=21 + 1.5*[math]::Sin($i/8)
                foreach ($pulse in @(@(5,3,6),@(11,-4,2),@(13,20,1.5),@(15,-9,2),@(25,5,19))) {
                    $y += $pulse[1]*[math]::Exp(-[math]::Pow(($t-$pulse[0]),2)/$pulse[2])
                }
                $xy[2*$i]=6+$i; $xy[2*$i+1]=$y
            }
            $null=New-Path $Pg $xy $null $waveColor 1.1
        }
        'Maps' {
            for ($i=0; $i -lt 4; $i++) {
                $x=25*$i; $r=$x+9+2*$i; $b=5*$i; $t=58-$b
                $null=New-Path $Pg @($x,$t,($x+6),($t+6),($r+6),($t+6),$r,$t,$x,$t) $light $white
                $null=New-Path $Pg @($r,$b,($r+6),($b+6),($r+6),($t+6),$r,$t,$r,$b) $mapSide $white
                $null=New-Box $Pg $x $b ($r-$x) ($t-$b) $blue $white
            }
        }
        'Tokens' {
            for ($i=0; $i -lt 6; $i++) {
                $fill = if ($i -eq 2) { $focus } else { $gold }
                $null=New-Box $Pg (19*$i) 0 16 16 $fill $white
                if ($i -eq 2) { continue }
                $arc=[double[]]::new(34)
                for ($j=0; $j -le 16; $j++) {
                    $a=[math]::PI*$j/16
                    $arc[2*$j]=46+9.5*($i-2)*(1-[math]::Cos($a))
                    $arc[2*$j+1]=16+(10+8*[math]::Abs($i-2))*[math]::Sin($a)
                }
                $null=New-Path $Pg $arc $null $tokenColor 1.1
            }
        }
        {$_ -in 'Matrix','Mask','Feature'} { New-Grid $Pg $Kind }
        'ChannelBand' { New-ChannelBand $Pg }
        {$_ -in 'FeatureMap','Ribbon'} { New-FeatureStrip $Pg $Kind }
        'LayerBlock' {
            if ($flatBlocks) { $null=New-Box $Pg 0 0 66 48 $blue $deep }
            else {
                $null=New-Path $Pg @(0,39,9,48,66,48,57,39,0,39) $light $white 1
                $null=New-Path $Pg @(57,0,66,9,66,48,57,39,57,0) $deep $white 1
                $null=New-Box $Pg 0 0 57 39 $blue $white 1
            }
        }
        'Coefficient' {
            $tile=New-Box $Pg 0 0 72 27 $gold $null
            Set-ContinuousFill $tile $gold $blue
        }
        {$_ -in 'Encoder','Fusion','Projection'} { New-Block $Pg $Kind }
        {$_ -in 'Weight','Probability'} {
            $null = New-Box $Pg 0 0 96 18 $white $gray
            $bar = New-Box $Pg 0 0 64 18 $gold $null
            $bar.NameU = 'Level'
            if ($Kind -eq 'Weight') { Set-Gradient $bar $barStart $barEnd }
            else {
                Set-Gradient $bar $light $blue
                $tick=$Pg.DrawLine((64/72),(-3/72),(64/72),(21/72))
                $tick.NameU='Tick'; Set-Paint $tick $null $ink 1.3
            }
        }
        {$_ -in 'LinearHead','Softmax','Loss'} {
            $fill = if ($Kind -eq 'Loss') { $lossFill } else { $lavender }
            if ($flatBlocks) { $null=New-Box $Pg 0 0 100 40 $fill $gray }
            else {
                $null = New-Box $Pg 6 6 94 34 $fill $white
                $null = New-Box $Pg 0 0 94 34 $fill $white
            }
        }
        {$_ -in 'Sum','Multiply','Add','Concat','Sigmoid'} {
            $circle=$Pg.DrawOval(0,0,0.5,0.5)
            Set-Paint $circle $white $ink 1.5
        }
        'Frame' {
            $region = New-Box $Pg 0 0 128 58 $null $ink 1
            Set-Points $region 'Rounding' 8
            Set-Cell $region 'LinePattern' 2
        }
        {$_ -in $arrowNames} {
            $line=$Pg.DrawLine(0,0,1.1,0)
            $color=if ($Kind -eq 'Auxiliary') { $teal } else { $ink }
            Set-Paint $line $null $color $wirePt
            if ($Kind -eq 'Transfer') { Set-Cell $line 'LinePattern' 2 }
            Set-Cell $line 'EndArrow' 5
            Set-Cell $line 'EndArrowSize' 2
        }
        'Label' { $null = New-Box $Pg 0 0 130 24 $null $null }
        {$_ -in $blockMasters} { New-BlockArt $Pg $Kind }
        {$_ -in $networkMasters} { New-NetworkArt $Pg $Kind }
        {$_ -in $selectionMasters} { New-SelectionArt $Pg $Kind }
        {$_ -in $volumeMasters} { New-VolumeArt $Pg $Kind }
        {$_ -in $operatorMasters} { New-OperatorArt $Pg $Kind }
    }
}
# Thin paths and pale fills can disappear in Visio's 32 x 32, 16-color icon palette.
# Render a bolder proxy through Visio's own icon codec; never alter the real master.
function Set-MethodIcon($Master, $Scratch, $Pg, $Name) {
    $dark='RGB(0,0,0)'
    $accent='RGB(0,128,128)'
    $badge = @{
        LinearHead='L'; Softmax='S'; Loss='BCE'; Label='Aa'; Sum='Σ'; Multiply='×'; Add='+'; Concat='C'; Sigmoid='σ'
        MultiScaleConv='MS'; DilatedConv='Dil'; MaxPool='Max'; AvgPool='Avg'
        Transformer='TF'; MultiHead='MH'; Attention='QK'; Residual='R+'; TeacherStudent='T/S'; StopGradient='SG'
        Distribution='P'; Threshold='≥'; SigmoidGate='σ·'; Filter='Sel'; Conflict='≠'; Arbitration='Win'; WeightedSum='αΣ'
    }
    if ($Name -in $arrowNames) {
        $color=if ($Name -eq 'Auxiliary') { $accent } else { $dark }
        $x=if ($Name -eq 'Auxiliary') { 20 } else { 0 }
        $null=New-Path $Pg @((40+$x),10,(40+$x),0,(60+$x),15,(40+$x),30,(40+$x),20,(40+$x),10) $color $null
        if ($Name -eq 'Transfer') {
            foreach ($start in 0,16,32) { $null=New-Box $Pg $start 12 10 6 $color }
        } elseif ($Name -eq 'Auxiliary') {
            $null=New-Path $Pg @(0,45,0,15,62,15) $null $color 6
        } else { $null=New-Box $Pg 0 12 40 6 $color }
    } elseif ($Name -eq 'Frame') {
        $null=New-Box $Pg 0 0 60 38 $null $dark 4
    } elseif ($Name -in 'Encoder','Fusion','Projection') {
        $fill=if ($Name -eq 'Encoder') { 'RGB(0,128,255)' } else { 'RGB(255,210,0)' }
        $h=if ($Name -eq 'Projection') { 26 } else { 56 }
        $null=New-Path $Pg @(0,0,60,($h*0.22),60,($h*0.78),0,$h,0,0) $fill $dark 3
    } elseif ($badge.ContainsKey($Name)) {
        if ($Name -in 'Sum','Multiply','Add','Concat','Sigmoid') {
            $proxy=$Pg.DrawOval(0,0,0.75,0.75)
            Set-Paint $proxy $white $dark 3
        } else {
            $fill=if ($Name -in $blockMasters) { $blue } elseif ($Name -in $networkMasters) { $gold } elseif ($Name -in $selectionMasters) { $lavender } else { $white }
            $proxy=New-Box $Pg 0 0 68 44 $fill $dark 3
        }
        $pt=if ($badge[$Name].Length -ge 3) { 26 } else { 35 }
        Set-Label $proxy $badge[$Name] $pt
        Set-Cell $proxy 'Char.Style' 1
    } else {
        $Master.IconUpdate=1
        return
    }
    $selection=$Pg.CreateSelection(1,1024)
    if ($selection.Count -gt 1) { $proxy=$selection.Group() }
    else { $proxy=Get-Indexed $Pg.Shapes 'Item' @(1) }
    $tmpMaster=$Scratch.Masters.Drop($proxy,0,0)
    $tmpMaster.IconUpdate=1
    $iconFile=Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N')+'.ico')
    try {
        $tmpMaster.ExportIcon($iconFile,0)
        $Master.IconUpdate=0
        $Master.ImportIcon($iconFile)
    } finally {
        if ([IO.File]::Exists($iconFile)) { [IO.File]::Delete($iconFile) }
    }
    $proxy.Delete()
}

function New-MethodStencil($App, $ForDrawing=$null) {
    $library = $App.Documents.AddEx('', 2, (512+128+256), 0)
    $scratch = $App.Documents.Add('')
    $pg = Get-Indexed $scratch.Pages 'Item' @(1)
    $pg.AutoSize = $false
    $captions = @{Encoder='Encoder';Fusion='Fusion';Projection='Linear';LinearHead='Linear';Softmax='Softmax';Loss='Loss';
        Sum='Σ';Multiply='×';Add='+';Concat='C';Sigmoid='σ';Label='Features *H*';LayerBlock='ReLU';Coefficient='*α*_{i}'}
    $names=$masterNames
    if ($ForDrawing) {
        $used=@{}
        foreach ($page in $ForDrawing.pages) {
            foreach ($node in $page.nodes) { $used[$node.master]=$true }
            foreach ($edge in $page.edges) {
                $key=if ($edge.PSObject.Properties['style']) { $edge.style } else { 'Forward' }
                $used[$key]=$true
            }
        }
        $names=$masterNames | Where-Object { $used.ContainsKey($_) }
    }
    foreach ($name in $names) {
        Write-Verbose "Building $name"
        New-SymbolArt $pg $name
        if ($pg.Shapes.Count -gt 1) { $shape = $pg.CreateSelection(1,1024).Group() }
        else { $shape = Get-Indexed $pg.Shapes 'Item' @(1) }
        if ($name -eq 'Ribbon') { Initialize-Strip $shape $blue $gold }
        if ($name -eq 'FeatureMap') { Initialize-Strip $shape $light $blue }
        if ($captions.ContainsKey($name)) {
            $pt = if ($name -in 'Sum','Multiply','Add','Concat','Sigmoid') { 20 } else { 16 }
            Set-Label $shape $captions[$name] $pt
        }
        $master = $library.Masters.Drop($shape, 0, 0)
        $master.Name = $name
        if ($master.NameU -cne $name) { $master.NameU = $name }
        if ($master.NameU -cne $name) { throw "Visio renamed stencil master: $name" }
        $shape.Delete()
        if (!$ForDrawing) { Set-MethodIcon $master $scratch $pg $name }
    }
    $scratch.Saved = $true
    $scratch.Close()
    return ,$library
}
