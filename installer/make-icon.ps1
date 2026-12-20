param($OutDir)
Add-Type -AssemblyName System.Drawing
function Draw($s) {
    $bmp = New-Object Drawing.Bitmap $s, $s
    $g = [Drawing.Graphics]::FromImage($bmp); $g.SmoothingMode = "AntiAlias"; $g.Clear([Drawing.Color]::Transparent)
    $k = $s / 256.0
    # خلفية مربع مدوّر بتدرّج أخضر
    $r = 56 * $k; $path = New-Object Drawing.Drawing2D.GraphicsPath
    $w = $s - 1
    $path.AddArc(0, 0, $r, $r, 180, 90); $path.AddArc($w - $r, 0, $r, $r, 270, 90)
    $path.AddArc($w - $r, $w - $r, $r, $r, 0, 90); $path.AddArc(0, $w - $r, $r, $r, 90, 90); $path.CloseFigure()
    $br = New-Object Drawing.Drawing2D.LinearGradientBrush((New-Object Drawing.Point 0, 0), (New-Object Drawing.Point $s, $s), [Drawing.Color]::FromArgb(0, 220, 130), [Drawing.Color]::FromArgb(0, 120, 200))
    $g.FillPath($br, $path)
    # درع/دائرة داخلية
    $pen = New-Object Drawing.Pen([Drawing.Color]::White, [single](22 * $k)); $pen.StartCap = "Round"; $pen.EndCap = "Round"
    $g.DrawArc($pen, [single](58 * $k), [single](58 * $k), [single](140 * $k), [single](140 * $k), 40, 280)
    # بريق (نجمة رباعية)
    $cx = 190 * $k; $cy = 70 * $k; $a = 34 * $k; $b = 9 * $k
    $pts = @(
        (New-Object Drawing.PointF $cx, ($cy - $a)), (New-Object Drawing.PointF ($cx + $b), ($cy - $b)),
        (New-Object Drawing.PointF ($cx + $a), $cy), (New-Object Drawing.PointF ($cx + $b), ($cy + $b)),
        (New-Object Drawing.PointF $cx, ($cy + $a)), (New-Object Drawing.PointF ($cx - $b), ($cy + $b)),
        (New-Object Drawing.PointF ($cx - $a), $cy), (New-Object Drawing.PointF ($cx - $b), ($cy - $b)))
    $g.FillPolygon([Drawing.Brushes]::White, [Drawing.PointF[]]$pts)
    $g.FillEllipse([Drawing.Brushes]::White, [single](112 * $k), [single](112 * $k), [single](32 * $k), [single](32 * $k))
    $g.Dispose(); return $bmp
}
$sizes = 16, 24, 32, 48, 64, 128, 256
$pngs = foreach ($s in $sizes) { $ms = New-Object IO.MemoryStream; (Draw $s).Save($ms, [Drawing.Imaging.ImageFormat]::Png); , $ms.ToArray() }
(Draw 256).Save((Join-Path $OutDir "CleanPro.png"), [Drawing.Imaging.ImageFormat]::Png)
$fs = [IO.File]::Create((Join-Path $OutDir "CleanPro.ico")); $bw = New-Object IO.BinaryWriter $fs
$bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]$sizes.Count)
$off = 6 + 16 * $sizes.Count
for ($i = 0; $i -lt $sizes.Count; $i++) {
    $s = $sizes[$i]; $d = if ($s -ge 256) { 0 } else { $s }
    $bw.Write([byte]$d); $bw.Write([byte]$d); $bw.Write([byte]0); $bw.Write([byte]0)
    $bw.Write([uint16]1); $bw.Write([uint16]32); $bw.Write([uint32]$pngs[$i].Length); $bw.Write([uint32]$off); $off += $pngs[$i].Length
}
foreach ($p in $pngs) { $bw.Write($p) }
$bw.Close(); "done"
