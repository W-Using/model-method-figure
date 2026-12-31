#Requires -Version 5.1
# 用途：在绘图前按页面提示主线折返、同形文字块连续堆叠和显式尺寸贴边，不依赖 Visio。
function Get-CompositionIssue($Recipe, [switch]$Flat) {
    # Family, default caption and nominal bounds from New-MethodStencil.
    $tiles = @{
        LinearHead = @('stack','Linear',100,40)
        Softmax    = @('stack','Softmax',100,40)
        Loss       = @('stack','Loss',100,40)
        Encoder    = @('wedge','Encoder',117,87)
        Fusion     = @('wedge','Fusion',117,87)
        Projection = @('wedge','Linear',63,45)
    }
    foreach ($sheet in $Recipe.pages) {
        $page = $sheet.name
        $nodes = @{}
        $operators = @{}
        foreach ($node in $sheet.nodes) {
            if ($node.master -in 'Frame','Label') { continue }
            $nodes[$node.id] = $node
            $keys = $node.PSObject.Properties
            $sides = @(
                if ($keys['width']) {
                    if ($node.x -le $node.width/2) { 'left' }
                    if ($sheet.width - $node.x -le $node.width/2) { 'right' }
                }
                if ($keys['height']) {
                    if ($node.y -le $node.height/2) { 'top' }
                    if ($sheet.height - $node.y -le $node.height/2) { 'bottom' }
                }
            )
            if ($sides.Count) {
                "Page '$page': node '$($node.id)' touches or crosses the canvas ($($sides -join ', ')). Move it inward or reduce its size."
            }

            if (!$tiles.ContainsKey($node.master)) { continue }
            $family,$caption,$w,$h = $tiles[$node.master]
            if ($Flat) { $family='flat' }
            if ($keys['width']) { $w = $node.width }
            if ($keys['height']) { $h = $node.height }
            if ($keys['text']) { $caption = $node.text }
            # Layer numbers and formatting alone do not demonstrate different operations.
            $meaning = $caption -replace '[\s*{}_^\d]+',''
            if (!$meaning) { continue }
            $operators[$node.id] = @{
                Family=$family; Meaning=$meaning; Width=$w; Height=$h
                Next=[Collections.Generic.List[string]]::new()
                Origins=[Collections.Generic.List[string]]::new()
            }
        }

        $rightward = $false
        $left = [Collections.Generic.List[object]]::new()
        $queue = [Collections.Generic.Queue[string]]::new()
        foreach ($edge in $sheet.edges) {
            $keys = $edge.PSObject.Properties
            if ($keys['style'] -and $edge.style -ne 'Forward') { continue }
            $from,$exitSide,$null = $edge.from.Split(':')
            $to,$entrySide,$null = $edge.to.Split(':')
            if (!$nodes.ContainsKey($from) -or !$nodes.ContainsKey($to)) { continue }
            # A same-side return on a parallel rail bypasses the intervening layers.
            # An ordinary elbow between opposing ports still belongs to the main path.
            if ($exitSide -eq $entrySide -and (
                ($keys['viaX'] -and $exitSide -in 'L','R') -or
                ($keys['viaY'] -and $exitSide -in 'T','B'))) { continue }
            $src = $nodes[$from]; $dst = $nodes[$to]
            $dx = $dst.x - $src.x
            if ($dx -gt 0.05 * $sheet.width) { $rightward = $true }
            if (!$keys['viaX'] -and !$keys['viaY'] -and $dx -lt 0 -and
                -$dx -ge [math]::Abs([double]($dst.y - $src.y))) {
                $left.Add(@{ X=$src.x; From=$from; To=$to; Edge=$edge })
            }

            $a = $operators[$from]; $b = $operators[$to]
            if (!$a -or !$b -or $a.Family -ne $b.Family) { continue }
            # Compare like silhouettes, not a deliberately larger focal block.
            if ($a.Width -gt 1.2*$b.Width -or $b.Width -gt 1.2*$a.Width -or
                $a.Height -gt 1.2*$b.Height -or $b.Height -gt 1.2*$a.Height) { continue }
            if (!$a.Next.Count) { $queue.Enqueue($from) }
            $a.Next.Add($to)
        }

        # Strictly decreasing x makes this subgraph acyclic. Keep the longest
        # reversal on the page, including runs of individually short steps.
        if ($rightward -and $left.Count) {
            $starts = @{}
            $longest = 0.0
            foreach ($step in ($left | Sort-Object -Descending -Property { $_.X })) {
                $start = $starts[$step.From]
                if (!$start) { $start = $nodes[$step.From] }
                $prior = $starts[$step.To]
                if ($prior -and $prior.x -ge $start.x) { continue }
                $starts[$step.To] = $start
                $span = $start.x - $nodes[$step.To].x
                if ($span -gt $longest) {
                    $longest = $span
                    $first = $start.id
                    $lastEdge = $step.Edge
                }
            }
            if ($longest -ge 0.30 * $sheet.width) {
                "Page '$page': long right-to-left reversal starting at '$first', ending with $($lastEdge.from) -> $($lastEdge.to). Keep the primary flow left to right or route a deliberate return on a separate rail."
            }
        }

        # Carry up to two distinct predecessor meanings through identical layers.
        # At least one must differ from any new third label. No path enumeration,
        # no combining siblings at joins, and bounded work even on cyclic graphs.
        $reported = @{}
        while ($queue.Count) {
            $from = $queue.Dequeue()
            $a = $operators[$from]
            if ($reported[$a.Family]) { continue }
            foreach ($to in $a.Next) {
                $b = $operators[$to]
                if ($a.Meaning -ne $b.Meaning) {
                    foreach ($origin in $a.Origins) {
                        if ($operators[$origin].Meaning -eq $b.Meaning) { continue }
                        "Page '$page': '$origin', '$from' and '$to' use similar $($a.Family) tiles for different operations along one forward path. Show an intermediate object or give the key operation a distinct shape."
                        $reported[$a.Family] = $true
                        break
                    }
                    if ($reported[$a.Family]) { break }
                    $candidates = $from
                } else {
                    $candidates = $a.Origins
                }
                foreach ($candidate in $candidates) {
                    if ($b.Origins.Count -ge 2) { break }
                    if ($b.Origins.Count -and $operators[$b.Origins[0]].Meaning -eq $operators[$candidate].Meaning) { continue }
                    $b.Origins.Add($candidate)
                    if ($b.Next.Count) { $queue.Enqueue($to) }
                }
            }
        }
    }
}
