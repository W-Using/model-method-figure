#Requires -Version 5.1
# 用途：从本地 PNG 或 JPEG 的指定像素邻域提取配色，仅返回绘图所需的色值。
function Get-ImageStyle([string]$Path, $Map) {
    if ($null -eq $Map -or $Map.GetType() -ne [System.Management.Automation.PSCustomObject]) {
        throw 'Expected an image sample map.'
    }
    $keys=$Map.PSObject.Properties
    if (!$keys['primary'] -or !$keys['accent']) { throw 'Provide primary and accent coordinates.' }
    Assert-Fields $Map @('primary','accent','ink','auxiliary','fills')
    if ($keys['fills']) {
        $fills=$Map.fills
        if ($null -eq $fills -or $fills.GetType() -ne [System.Management.Automation.PSCustomObject] -or
            !@($fills.PSObject.Properties).Count) { throw 'Expected a nonempty fills object.' }
    }

    function Read-Patch($Point, $Field) {
        if ($Point -isnot [array] -or $Point.Rank -ne 1 -or $Point.Length -ne 2) {
            throw "Expected [x,y] for $Field."
        }
        foreach ($v in $Point) {
            if ($v -isnot [int] -and $v -isnot [long]) { throw "Expected integer coordinates for $Field." }
        }
        $x=$Point[0]; $y=$Point[1]
        if ($x -lt 0 -or $x -ge $width -or $y -lt 0 -or $y -ge $height) {
            throw "Sample outside image: $Field."
        }
        $left=[math]::Max(0, [int]$x-1); $right=[math]::Min($width-1, [int]$x+1)
        $top=[math]::Max(0, [int]$y-1); $bottom=[math]::Min($height-1, [int]$y+1)
        $n=0; $visible=$false
        try {
            for ($j=$top; $j -le $bottom; $j++) {
                for ($i=$left; $i -le $right; $i++) {
                    $pixel=$image.GetPixel($i,$j)
                    $a=[int]$pixel.A
                    if ($a) { $visible=$true }
                    # Keep the white-composited channels scaled by 255 until the final rounding.
                    $white=255*(255-$a)
                    $red[$n]=$white+$a*$pixel.R
                    $green[$n]=$white+$a*$pixel.G
                    $blue[$n]=$white+$a*$pixel.B
                    $n++
                }
            }
        } catch { throw 'Cannot decode image pixels.' }
        if (!$visible) { throw "Fully transparent sample: $Field." }
        $lo=($n-1) -shr 1; $hi=$n -shr 1
        $hex='#'
        foreach ($channel in $red,$green,$blue) {
            [array]::Sort($channel,0,$n)
            $value=[math]::Round(($channel[$lo]+$channel[$hi])/510, [MidpointRounding]::AwayFromZero)
            $hex+=([int]$value).ToString('X2')
        }
        return $hex
    }

    if ($Path -notmatch '^[A-Za-z]:[\\/]' -or $Path -match '[\\/]\.\.([\\/]|$)' -or
        $Path.IndexOf(':',2) -ge 0 -or [IO.DriveInfo]::new($Path.Substring(0,3)).DriveType -eq 'Network') {
        throw 'Use a resolved local image path.'
    }
    Add-Type -AssemblyName System.Drawing
    $stream=$null; $image=$null
    try {
        try {
            $stream=[IO.File]::OpenRead($Path)
            $image=[Drawing.Image]::FromStream($stream,$false,$true)
            $format=$image.RawFormat.Guid
            $width=$image.Width; $height=$image.Height
        } catch { throw 'Cannot read image. Use a valid PNG or JPEG.' }
        if ($format -ne [Drawing.Imaging.ImageFormat]::Png.Guid -and
            $format -ne [Drawing.Imaging.ImageFormat]::Jpeg.Guid) { throw 'Expected PNG or JPEG.' }

        $red=[int[]]::new(9); $green=[int[]]::new(9); $blue=[int[]]::new(9)
        $result=[ordered]@{}
        foreach ($key in 'primary','accent','ink','auxiliary') {
            if ($keys[$key]) { $result[$key]=Read-Patch $Map.$key $key }
        }
        if ($keys['fills']) {
            $roles=[ordered]@{}
            foreach ($property in $fills.PSObject.Properties) {
                $color=Read-Patch $property.Value "fills.$($property.Name)"
                $roles[$property.Name]=[pscustomobject]@{fill=$color}
            }
            $result.roles=[pscustomobject]$roles
        }
        return [pscustomobject]$result
    } finally {
        if ($null -ne $image) { $image.Dispose() }
        if ($null -ne $stream) { $stream.Dispose() }
    }
}
