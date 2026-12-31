# 用途：按页盘点嵌套图形、样式和粘附关系，并按源图形 ID 在副页上局部改字、缩放字号或平移。

function Get-DrawingPage($Document, [string]$PageName) {
    $found = $null
    foreach ($page in $Document.Pages) {
        if ($page.Name -eq $PageName -or $page.NameU -eq $PageName) {
            if ($null -ne $found) { throw "Ambiguous page name: $PageName" }
            $found = $page
        }
    }
    if ($null -eq $found) { throw "Unknown page: $PageName" }
    return ,$found
}

function Get-ShapeInventory($Shapes, [string]$GroupPath) {
    foreach ($shape in $Shapes) {
        $left = $bottom = $right = $top = 0.0
        $null = $shape.BoundingBox(0x2001, [ref]$left, [ref]$bottom, [ref]$right, [ref]$top)
        $oneD = [bool]$shape.OneD
        $text = [string]$shape.Text
        $style = [ordered]@{}
        $cells = 'LinePattern','LineColor','LineWeight','Rounding'
        if ($oneD) { $cells += 'BeginArrow','BeginArrowSize','EndArrow','EndArrowSize' }
        else { $cells += 'FillPattern','FillForegnd','FillBkgnd' }
        if ($text.Length) { $cells += 'Char.Font','Char.Size','Char.Style','Char.Color','Char.Pos' }
        foreach ($name in $cells) {
            if (Get-Indexed $shape 'CellExistsU' @($name, [int16]0)) {
                $cell = Get-Cell $shape $name
                $style[$name] = [string]$cell.FormulaU
                if ($name -eq 'Char.Size') { $style['FontPt'] = 72 * [double]$cell.ResultIU }
                if ($name -eq 'LineWeight') { $style['LineWeightPt'] = 72 * [double]$cell.ResultIU }
                if ($name -eq 'Rounding') { $style['RoundingPt'] = 72 * [double]$cell.ResultIU }
            }
        }
        $glue = @(foreach ($link in $shape.Connects) {
            [pscustomobject]@{
                FromCell = [string]$link.FromCell.Name
                ToId = [int]$link.ToSheet.ID
                ToCell = [string]$link.ToCell.Name
            }
        })
        $nameU = [string]$shape.NameU
        $type = [int]$shape.Type
        [pscustomobject]@{
            Id = [int]$shape.ID; NameU = $nameU; GroupPath = $GroupPath; Type = $type
            OneD = $oneD; Text = $text; Glue = $glue; Style = $style
            BoundsIn = [pscustomobject]@{ Left = $left; Bottom = $bottom; Right = $right; Top = $top }
        }
        if ($type -eq 2) { Get-ShapeInventory $shape.Shapes "$GroupPath/$nameU" } # visTypeGroup
    }
}

function Get-PageInventory($Page) {
    $items=@(Get-ShapeInventory $Page.Shapes '')
    $foreign=@($items | Where-Object Type -eq 4).Count # visTypeForeignObject
    $native=@($items | Where-Object Type -eq 3).Count # visTypeShape; don't count wrapper groups
    $kind=if ($native -and $foreign) { 'Mixed' } elseif ($native) { 'Native' }
          elseif ($foreign) { 'ForeignOnly' } else { 'NoShapeLeaves' }
    [pscustomobject]@{
        Page = [string]$Page.Name; NameU = [string]$Page.NameU
        WidthPt = 72*(Get-Cell $Page.PageSheet 'PageWidth').ResultIU
        HeightPt = 72*(Get-Cell $Page.PageSheet 'PageHeight').ResultIU
        Content = $kind; NativeLeaves = $native; ForeignObjects = $foreign
        Shapes = $items
    }
}

function Get-RevisionEdits($Recipe) {
    $edits = @{}
    if ($null -eq $Recipe) { return $edits }
    if ($Recipe -isnot [pscustomobject] -or $null -eq $Recipe.PSObject.Properties['edits'] -or
        $Recipe.edits -isnot [array] -or !$Recipe.edits.Count) {
        throw 'A revision requires a non-empty edits array.'
    }
    foreach ($property in $Recipe.PSObject.Properties) {
        if ($property.Name -cne 'edits') { throw "Unknown revision field: $($property.Name)" }
    }
    foreach ($edit in $Recipe.edits) {
        if ($edit -isnot [pscustomobject]) { throw 'Each edit must be a JSON object.' }
        $values = @{}
        foreach ($property in $edit.PSObject.Properties) {
            $key = $property.Name
            $value = $property.Value
            if ($key -ceq 'id') {
                if (($value -isnot [int] -and $value -isnot [long]) -or $value -lt 1 -or $value -gt [int]::MaxValue) {
                    throw 'Expected a positive integer source shape id.'
                }
                $values[$key] = [int]$value
            } elseif ($key -cin 'old','new') {
                if ($value -isnot [string] -or [string]::IsNullOrWhiteSpace($value)) { throw "Invalid $key text." }
                $values[$key] = $value
            } elseif ($key -cin 'fontPt','dx','dy') {
                if (($value -isnot [int] -and $value -isnot [long] -and $value -isnot [double] -and $value -isnot [decimal]) -or
                    [double]::IsNaN($value) -or [double]::IsInfinity($value)) { throw "Expected a finite number for $key." }
                if ($key -eq 'fontPt' -and $value -le 0) { throw 'fontPt must be positive.' }
                $values[$key] = [double]$value
            } else { throw "Unknown edit field: $key" }
        }
        if (!$values.ContainsKey('id')) { throw 'Missing source shape id.' }
        $id = $values['id']
        if ($edits.ContainsKey($id)) { throw "Duplicate edit for shape $id." }
        if ($values.ContainsKey('old') -ne $values.ContainsKey('new')) { throw "Shape ${id}: specify both old and new." }
        if ($values.ContainsKey('new')) {
            Assert-English $values['new']
            if ($values['old'].Equals($values['new'])) { throw "Shape ${id}: unchanged replacement." }
        }
        if (!$values['old'] -and !$values['fontPt'] -and !$values['dx'] -and !$values['dy']) { throw "Empty edit for shape $id." }
        $edits[$id] = $values
    }
    return $edits
}

function Set-RevisionTargets($Originals, $Copies, $Edits, [bool]$TopLevel) {
    # A duplicate may renumber sheets. Pair by sibling index, never by the new page's IDs.
    $count = $Originals.Count
    if ($Copies.Count -ne $count) { throw 'Shape count changed during page duplication.' }
    for ($i = 1; $i -le $count; $i++) {
        $source = Get-Indexed $Originals 'Item' @($i)
        $copy = Get-Indexed $Copies 'Item' @($i)
        $id = [int]$source.ID
        if ($source.Type -ne $copy.Type -or $source.OneD -ne $copy.OneD -or
            ![string]::Equals($source.Text, $copy.Text, [StringComparison]::Ordinal)) {
            throw "Duplicate does not match source shape $id."
        }
        $edit = $Edits[$id]
        if ($null -ne $edit) {
            if (($edit['dx'] -or $edit['dy']) -and (!$TopLevel -or $copy.OneD -or $copy.Connects.Count)) {
                throw "Shape ${id}: move only top-level 2-D shapes without outgoing glue."
            }
            $edit['target'] = $copy
        }
        if ($source.Type -eq 2) { Set-RevisionTargets $source.Shapes $copy.Shapes $Edits $false }
    }
}

function Set-RevisionText($Shape, [string]$Old, [string]$New) {
    $text = [string]$Shape.Text
    $start = $text.IndexOf($Old, [StringComparison]::Ordinal)
    if ($start -lt 0 -or $start -ne $text.LastIndexOf($Old, [StringComparison]::Ordinal)) {
        throw "Expected exactly one literal match for '$Old' on copied shape $($Shape.ID)."
    }
    $chars = $Shape.Characters
    $chars.Begin = $start
    $chars.End = $start + $Old.Length
    if (!$Old.Equals([string]$chars.Text)) { throw 'Visio character range does not match the source text.' }
    $chars.Text = $New
    if (!$text.Replace($Old, $New).Equals([string]$Shape.Text)) { throw 'Visio did not preserve the requested text.' }
    Write-Verbose "Replaced '$Old' with '$New'."
}

function Set-RevisionFontSize($Shape, [double]$FontPt) {
    if (![string]$Shape.Text) { throw "Copied shape $($Shape.ID) has no text to resize." }
    $section = [int16]3 # visSectionCharacter
    $count = Get-Indexed $Shape 'RowCount' @($section)
    $base = 0.0
    $runs = @(for ($row = 0; $row -lt $count; $row++) {
        $cell = Get-Indexed $Shape 'CellsSRC' @($section, [int16]$row, [int16]7)
        $size = [double]$cell.ResultIU * 72
        if ($size -le 0) { throw "Invalid character size on copied shape $($Shape.ID)." }
        $base = [Math]::Max($base, $size)
        [pscustomobject]@{ Cell = $cell; Size = $size }
    })
    if (!$count) { throw 'No character rows to resize.' }
    # Change the outermost sizes first so adjacent rows never temporarily coincide and merge.
    foreach ($run in ($runs | Sort-Object Size -Descending:($FontPt -gt $base))) {
        $points = $FontPt * ($run.Size / $base)
        $cell = $run.Cell
        $cell.ResultIU = $points / 72
        if ($cell.ResultIU -le 0 -or [Math]::Abs($cell.ResultIU * 72 - $points) -gt 0.0001) {
            throw "Visio rejected size $points pt."
        }
    }
    if ((Get-Indexed $Shape 'RowCount' @($section)) -ne $count) { throw 'Visio changed the character run structure.' }
    Write-Verbose "Scaled $count character rows from a base of $base pt to $FontPt pt."
}

function New-PageRevision($Document, $SourcePage, [string]$NewPageName, $Recipe) {
    if ([string]::IsNullOrWhiteSpace($NewPageName)) { throw 'Specify a new page name.' }
    Assert-English $NewPageName
    foreach ($page in $Document.Pages) {
        if ($page.Name -eq $NewPageName -or $page.NameU -eq $NewPageName) { throw "Page already exists: $NewPageName" }
    }
    $edits = Get-RevisionEdits $Recipe
    $revision = $SourcePage.Duplicate()
    if ($null -eq $revision -or $revision.ID -eq $SourcePage.ID) { throw 'Page duplication failed.' }
    $revision.Name = $NewPageName
    if ($revision.NameU -cne $NewPageName) { $revision.NameU = $NewPageName }
    if ($revision.Name -cne $NewPageName -or $revision.NameU -cne $NewPageName) { throw 'Visio rejected the new page name.' }
    Write-Verbose "Copied page '$($SourcePage.Name)' to '$NewPageName'."
    if (!$edits.Count) { return ,$revision }

    Set-RevisionTargets $SourcePage.Shapes $revision.Shapes $edits $true
    foreach ($edit in $edits.Values) {
        if (!$edit.ContainsKey('target')) { throw "Unknown source shape id: $($edit['id'])" }
    }
    foreach ($item in $Recipe.edits) {
        $edit = $edits[[int]$item.id]
        $shape = $edit['target']
        Write-Verbose "Editing source ID $($item.id) on '$NewPageName' as copied ID $($shape.ID)."
        if ($edit['old']) { Set-RevisionText $shape $edit['old'] $edit['new'] }
        if ($edit['fontPt']) { Set-RevisionFontSize $shape $edit['fontPt'] }
        foreach ($axis in 'X','Y') {
            $delta = $edit["d$axis"]
            if (!$delta) { continue }
            $pin = Get-Cell $shape "Pin$axis"
            $before = [double]$pin.ResultIU
            $pin.ResultIU = $before + $delta
            if ([Math]::Abs($pin.ResultIU - $before - $delta) -gt 0.000001) { throw "Visio rejected the $axis movement." }
            Write-Verbose "Moved Pin$axis from $before to $($pin.ResultIU) in."
        }
    }
    return ,$revision
}
