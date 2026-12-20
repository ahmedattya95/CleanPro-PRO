# CleanPro - منظف ملفات مؤقتة لويندوز (شبيه Clean Master)
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$L = $env:LOCALAPPDATA

# الفئات: الاسم، المسارات (مجلدات يتمسح محتواها)
$categories = [ordered]@{
    "ملفات المستخدم المؤقتة (Temp)"      = @($env:TEMP)
    "ملفات ويندوز المؤقتة (يحتاج أدمن)"   = @("$env:WINDIR\Temp")
    "كاش Google Chrome"                   = @("$L\Google\Chrome\User Data\Default\Cache", "$L\Google\Chrome\User Data\Default\Code Cache")
    "كاش Microsoft Edge"                  = @("$L\Microsoft\Edge\User Data\Default\Cache", "$L\Microsoft\Edge\User Data\Default\Code Cache")
    "كاش Firefox"                         = @("$L\Mozilla\Firefox\Profiles")
    "كاش الصور المصغرة (Thumbnails)"      = @("$L\Microsoft\Windows\Explorer")
    "تقارير أخطاء ويندوز"                 = @("$L\Microsoft\Windows\WER", "$env:ProgramData\Microsoft\Windows\WER")
    "كاش تحديثات ويندوز (يحتاج أدمن)"     = @("$env:WINDIR\SoftwareDistribution\Download")
    "سلة المحذوفات"                       = @("::RECYCLE::")
}

function Get-TargetFiles($path) {
    if ($path -eq "::RECYCLE::" -or -not (Test-Path -LiteralPath $path)) { return @() }
    $files = Get-ChildItem -LiteralPath $path -Recurse -Force -File -ErrorAction SilentlyContinue
    if ($path -like "*Firefox\Profiles") { $files = $files | Where-Object { $_.FullName -match '\\cache2\\' } }
    if ($path -like "*Windows\Explorer") { $files = $files | Where-Object { $_.Name -like 'thumbcache_*.db' } }
    return $files
}

function Get-RecycleSize {
    $shell = New-Object -ComObject Shell.Application
    $sum = 0; foreach ($i in $shell.NameSpace(10).Items()) { $sum += $i.Size }; return $sum
}

function Format-Size($b) {
    if ($b -ge 1GB) { "{0:N2} GB" -f ($b / 1GB) } elseif ($b -ge 1MB) { "{0:N1} MB" -f ($b / 1MB) } else { "{0:N0} KB" -f ($b / 1KB) }
}

# ---------- الواجهة ----------
$form = New-Object Windows.Forms.Form
$form.Text = "CleanPro - منظف الجهاز"
$form.Size = New-Object Drawing.Size(560, 560)
$form.StartPosition = "CenterScreen"
try { $form.Icon = [Drawing.Icon]::ExtractAssociatedIcon([Diagnostics.Process]::GetCurrentProcess().MainModule.FileName) } catch {}
$form.RightToLeft = "Yes"; $form.RightToLeftLayout = $true
$form.Font = New-Object Drawing.Font("Segoe UI", 10)
$form.BackColor = [Drawing.Color]::White

$header = New-Object Windows.Forms.Label
$header.Text = "CleanPro"; $header.Font = New-Object Drawing.Font("Segoe UI", 20, [Drawing.FontStyle]::Bold)
$header.ForeColor = [Drawing.Color]::FromArgb(0, 150, 90); $header.AutoSize = $true
$header.Location = New-Object Drawing.Point(20, 10)
$form.Controls.Add($header)

$total = New-Object Windows.Forms.Label
$total.Text = "اضغط (فحص) لمعرفة المساحة اللي ممكن توفرها"
$total.AutoSize = $true; $total.Location = New-Object Drawing.Point(22, 60)
$form.Controls.Add($total)

$list = New-Object Windows.Forms.ListView
$list.View = "Details"; $list.CheckBoxes = $true; $list.FullRowSelect = $true
$list.Location = New-Object Drawing.Point(20, 95); $list.Size = New-Object Drawing.Size(505, 310)
$list.RightToLeftLayout = $true
[void]$list.Columns.Add("الفئة", 360); [void]$list.Columns.Add("الحجم", 120)
foreach ($k in $categories.Keys) {
    $it = New-Object Windows.Forms.ListViewItem($k); [void]$it.SubItems.Add("—")
    $it.Checked = -not ($k -like "*أدمن*" -and -not $isAdmin)
    [void]$list.Items.Add($it)
}
$form.Controls.Add($list)

$bar = New-Object Windows.Forms.ProgressBar
$bar.Location = New-Object Drawing.Point(20, 415); $bar.Size = New-Object Drawing.Size(505, 18)
$form.Controls.Add($bar)

function New-Btn($text, $x, $color) {
    $b = New-Object Windows.Forms.Button
    $b.Text = $text; $b.Size = New-Object Drawing.Size(160, 45); $b.Location = New-Object Drawing.Point($x, 450)
    $b.FlatStyle = "Flat"; $b.BackColor = $color; $b.ForeColor = [Drawing.Color]::White
    $b.Font = New-Object Drawing.Font("Segoe UI", 11, [Drawing.FontStyle]::Bold)
    $form.Controls.Add($b); return $b
}
$btnScan  = New-Btn "فحص" 20 ([Drawing.Color]::FromArgb(40, 120, 220))
$btnClean = New-Btn "تنظيف" 192 ([Drawing.Color]::FromArgb(0, 160, 90))
$btnClean.Enabled = $false
if (-not $isAdmin) {
    $note = New-Object Windows.Forms.Label
    $note.Text = "شغّله كمسؤول لتنظيف أكتر"; $note.ForeColor = [Drawing.Color]::Gray
    $note.AutoSize = $true; $note.Location = New-Object Drawing.Point(365, 462)
    $form.Controls.Add($note)
}

$btnScan.Add_Click({
    $form.Cursor = "WaitCursor"; $sum = 0; $bar.Maximum = $list.Items.Count; $bar.Value = 0
    foreach ($it in $list.Items) {
        $size = 0
        foreach ($p in $categories[$it.Text]) {
            if ($p -eq "::RECYCLE::") { $size += Get-RecycleSize }
            else { $size += (Get-TargetFiles $p | Measure-Object Length -Sum).Sum }
        }
        $it.SubItems[1].Text = Format-Size $size; $it.Tag = $size
        if ($it.Checked) { $sum += $size }
        $bar.Value++; [Windows.Forms.Application]::DoEvents()
    }
    $total.Text = "ممكن توفر: " + (Format-Size $sum)
    $btnClean.Enabled = $true; $form.Cursor = "Default"
})

$btnClean.Add_Click({
    $ans = [Windows.Forms.MessageBox]::Show("هيتم حذف الملفات المؤقتة في الفئات المختارة. متأكد؟", "تأكيد", "YesNo", "Warning")
    if ($ans -ne "Yes") { return }
    $form.Cursor = "WaitCursor"; $freed = 0; $bar.Value = 0
    foreach ($it in $list.Items) {
        if ($it.Checked) {
            foreach ($p in $categories[$it.Text]) {
                if ($p -eq "::RECYCLE::") {
                    $freed += Get-RecycleSize
                    Clear-RecycleBin -Force -ErrorAction SilentlyContinue
                } else {
                    foreach ($f in (Get-TargetFiles $p)) {
                        try { Remove-Item -LiteralPath $f.FullName -Force -ErrorAction Stop; $freed += $f.Length } catch {}
                    }
                }
            }
            $it.SubItems[1].Text = "✔ تم"
        }
        $bar.Value++; [Windows.Forms.Application]::DoEvents()
    }
    $form.Cursor = "Default"
    $total.Text = "تم توفير: " + (Format-Size $freed)
    [Windows.Forms.MessageBox]::Show("تم التنظيف! وفرت " + (Format-Size $freed) + "`n(الملفات المستخدمة حاليًا اتسابت)", "CleanPro") | Out-Null
})

[void]$form.ShowDialog()
