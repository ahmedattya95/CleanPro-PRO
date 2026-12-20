# CleanPro PRO - برنامج التثبيت
param([switch]$uninstall, [switch]$silent, [switch]$run)
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$AppName = "CleanPro PRO"; $AppVer = "__VERSION__"; $Publisher = "CleanPro"
$RegKey = "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\CleanProPRO"
$StartLnk = Join-Path ([Environment]::GetFolderPath("CommonStartMenu")) "Programs\$AppName.lnk"
$DeskLnk = Join-Path ([Environment]::GetFolderPath("CommonDesktopDirectory")) "$AppName.lnk"
# الملفات دي بتتفك من جوه Setup.exe لما يشتغل
$SrcDir = Join-Path $env:TEMP "CleanProSetup"

$C_BG = [Drawing.Color]::FromArgb(24, 26, 33); $C_PANEL = [Drawing.Color]::FromArgb(34, 37, 46)
$C_TEXT = [Drawing.Color]::FromArgb(230, 232, 238); $C_MUTED = [Drawing.Color]::FromArgb(140, 146, 160)
$C_GREEN = [Drawing.Color]::FromArgb(0, 200, 120); $C_RED = [Drawing.Color]::FromArgb(235, 80, 80)
function F($s, $b) { if ($b) { New-Object Drawing.Font("Segoe UI", $s, [Drawing.FontStyle]::Bold) } else { New-Object Drawing.Font("Segoe UI", $s) } }
function Msg($t, $i) { if (-not $silent) { [Windows.Forms.MessageBox]::Show($t, $AppName, "OK", $i) | Out-Null } }

function New-Shortcut($lnk, $target, $dir) {
    $sh = New-Object -ComObject WScript.Shell; $s = $sh.CreateShortcut($lnk)
    $s.TargetPath = $target; $s.WorkingDirectory = $dir; $s.IconLocation = "$target,0"; $s.Save()
}

# ================= إلغاء التثبيت =================
if ($uninstall) {
    $dir = (Get-ItemProperty $RegKey -ErrorAction SilentlyContinue).InstallLocation
    if (-not $dir) { $dir = Split-Path ([Diagnostics.Process]::GetCurrentProcess().MainModule.FileName) }
    if (-not $silent) {
        if ([Windows.Forms.MessageBox]::Show("عايز تشيل $AppName من جهازك؟", $AppName, "YesNo", "Question") -ne "Yes") { exit }
    }
    Get-Process -Name "CleanPro PRO" -ErrorAction SilentlyContinue | Stop-Process -Force
    $keepData = $false
    if (-not $silent -and (Test-Path (Join-Path $dir "CleanPro-Data"))) {
        $keepData = [Windows.Forms.MessageBox]::Show("تحب تحتفظ بالإحصائيات والنسخ الاحتياطية (فولدر CleanPro-Data)؟", $AppName, "YesNo", "Question") -eq "Yes"
    }
    Remove-Item $StartLnk, $DeskLnk -Force -ErrorAction SilentlyContinue
    Remove-Item $RegKey -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item (Join-Path $dir "CleanPro PRO.exe"), (Join-Path $dir "CleanPro.ico") -Force -ErrorAction SilentlyContinue
    if (-not $keepData) { Remove-Item (Join-Path $dir "CleanPro-Data") -Recurse -Force -ErrorAction SilentlyContinue }
    # البرنامج ده نفسه (uninstall.exe) شغّال، فبنمسحه هو والفولدر بعد ما يقفل
    $rm = if ($keepData) { "del /f /q `"$dir\uninstall.exe`"" } else { "rmdir /s /q `"$dir`"" }
    Start-Process cmd.exe "/c timeout /t 2 /nobreak >nul & $rm" -WindowStyle Hidden
    Remove-Item $SrcDir -Recurse -Force -ErrorAction SilentlyContinue
    Msg "تم إلغاء تثبيت $AppName." "Information"
    exit
}

# ================= التثبيت =================
$defaultDir = Join-Path $env:ProgramFiles $AppName
# لو متثبت قبل كده (تحديث)، نثبّت في نفس المكان
$prev = (Get-ItemProperty $RegKey -ErrorAction SilentlyContinue).InstallLocation; if ($prev) { $defaultDir = $prev }
$hadDesk = Test-Path $DeskLnk; $hadStart = Test-Path $StartLnk; $isUpdate = [bool]$prev
$form = New-Object Windows.Forms.Form
$form.Text = "تثبيت $AppName"; $form.Size = New-Object Drawing.Size(560, 400); $form.StartPosition = "CenterScreen"
$form.FormBorderStyle = "FixedDialog"; $form.MaximizeBox = $false; $form.BackColor = $C_BG; $form.ForeColor = $C_TEXT; $form.Font = F 10 $false
$form.RightToLeft = "Yes"; $form.RightToLeftLayout = $true
try { $form.Icon = [Drawing.Icon]::ExtractAssociatedIcon([Diagnostics.Process]::GetCurrentProcess().MainModule.FileName) } catch {}

$logo = New-Object Windows.Forms.PictureBox; $logo.Size = New-Object Drawing.Size(72, 72); $logo.Location = New-Object Drawing.Point(24, 24); $logo.SizeMode = "Zoom"
try { $logo.Image = (New-Object Drawing.Icon((Join-Path $SrcDir "CleanPro.ico"), 256, 256)).ToBitmap() } catch {}
$form.Controls.Add($logo)
$t = New-Object Windows.Forms.Label; $t.Text = $AppName; $t.Font = F 20 $true; $t.ForeColor = $C_GREEN; $t.AutoSize = $true; $t.Location = New-Object Drawing.Point(110, 26); $form.Controls.Add($t)
$s = New-Object Windows.Forms.Label; $s.Text = "الإصدار $AppVer  -  منظف ومُسرّع ويندوز"; $s.ForeColor = $C_MUTED; $s.AutoSize = $true; $s.Location = New-Object Drawing.Point(112, 68); $form.Controls.Add($s)

$l = New-Object Windows.Forms.Label; $l.Text = "مكان التثبيت:"; $l.AutoSize = $true; $l.Location = New-Object Drawing.Point(24, 125); $form.Controls.Add($l)
$txt = New-Object Windows.Forms.TextBox; $txt.Text = $defaultDir; $txt.Location = New-Object Drawing.Point(24, 150); $txt.Width = 400
$txt.BackColor = $C_PANEL; $txt.ForeColor = $C_TEXT; $txt.BorderStyle = "FixedSingle"; $form.Controls.Add($txt)
$br = New-Object Windows.Forms.Button; $br.Text = "استعراض..."; $br.Location = New-Object Drawing.Point(432, 148); $br.Size = New-Object Drawing.Size(92, 28)
$br.FlatStyle = "Flat"; $br.BackColor = $C_PANEL; $form.Controls.Add($br)
$br.Add_Click({ $d = New-Object Windows.Forms.FolderBrowserDialog; if ($d.ShowDialog() -eq "OK") { $txt.Text = Join-Path $d.SelectedPath $AppName } })

$cDesk = New-Object Windows.Forms.CheckBox; $cDesk.Text = "اختصار على سطح المكتب"; $cDesk.Checked = $true; $cDesk.AutoSize = $true; $cDesk.Location = New-Object Drawing.Point(24, 195); $form.Controls.Add($cDesk)
$cStart = New-Object Windows.Forms.CheckBox; $cStart.Text = "اختصار في قائمة ابدأ"; $cStart.Checked = $true; $cStart.AutoSize = $true; $cStart.Location = New-Object Drawing.Point(24, 222); $form.Controls.Add($cStart)
$cRun = New-Object Windows.Forms.CheckBox; $cRun.Text = "شغّل البرنامج بعد التثبيت"; $cRun.Checked = $true; $cRun.AutoSize = $true; $cRun.Location = New-Object Drawing.Point(24, 249); $form.Controls.Add($cRun)

$bar = New-Object Windows.Forms.ProgressBar; $bar.Location = New-Object Drawing.Point(24, 285); $bar.Size = New-Object Drawing.Size(500, 10); $form.Controls.Add($bar)
$bi = New-Object Windows.Forms.Button; $bi.Text = "تثبيت"; $bi.Size = New-Object Drawing.Size(150, 42); $bi.Location = New-Object Drawing.Point(24, 305)
$bi.FlatStyle = "Flat"; $bi.FlatAppearance.BorderSize = 0; $bi.BackColor = $C_GREEN; $bi.ForeColor = [Drawing.Color]::White; $bi.Font = F 11 $true; $form.Controls.Add($bi)
$bc = New-Object Windows.Forms.Button; $bc.Text = "إلغاء"; $bc.Size = New-Object Drawing.Size(100, 42); $bc.Location = New-Object Drawing.Point(184, 305)
$bc.FlatStyle = "Flat"; $bc.FlatAppearance.BorderSize = 0; $bc.BackColor = $C_PANEL; $bc.ForeColor = $C_TEXT; $form.Controls.Add($bc)
$bc.Add_Click({ $form.Close() })

function Install-App($dir, $desk, $start) {
    Get-Process -Name "CleanPro PRO" -ErrorAction SilentlyContinue | Stop-Process -Force
    New-Item -ItemType Directory $dir -Force | Out-Null
    $exe = Join-Path $dir "CleanPro PRO.exe"
    Copy-Item (Join-Path $SrcDir "CleanPro PRO.exe") $exe -Force
    Copy-Item (Join-Path $SrcDir "CleanPro.ico") (Join-Path $dir "CleanPro.ico") -Force
    Copy-Item ([Diagnostics.Process]::GetCurrentProcess().MainModule.FileName) (Join-Path $dir "uninstall.exe") -Force
    if ($start) { New-Shortcut $StartLnk $exe $dir }
    if ($desk) { New-Shortcut $DeskLnk $exe $dir }
    New-Item $RegKey -Force | Out-Null
    $size = [int]((Get-ChildItem $dir -File | Measure-Object Length -Sum).Sum / 1KB)
    $vals = @{ DisplayName = $AppName; DisplayVersion = $AppVer; Publisher = $Publisher; InstallLocation = $dir
        DisplayIcon = (Join-Path $dir "CleanPro.ico"); UninstallString = "`"$dir\uninstall.exe`" -uninstall"
        QuietUninstallString = "`"$dir\uninstall.exe`" -uninstall -silent"; InstallDate = (Get-Date -Format "yyyyMMdd") }
    foreach ($k in $vals.Keys) { New-ItemProperty $RegKey -Name $k -Value $vals[$k] -PropertyType String -Force | Out-Null }
    New-ItemProperty $RegKey -Name EstimatedSize -Value $size -PropertyType DWord -Force | Out-Null
    New-ItemProperty $RegKey -Name NoModify -Value 1 -PropertyType DWord -Force | Out-Null
    New-ItemProperty $RegKey -Name NoRepair -Value 1 -PropertyType DWord -Force | Out-Null
    return $exe
}

if ($silent) {
    $d = $true; $s = $true; if ($isUpdate) { $d = $hadDesk; $s = $hadStart }
    $exe = Install-App $defaultDir $d $s; if ($run) { Start-Process $exe }; Remove-Item $SrcDir -Recurse -Force -ErrorAction SilentlyContinue; exit }

$bi.Add_Click({
    $bi.Enabled = $false; $bc.Enabled = $false; $bar.Value = 30; $form.Refresh()
    try {
        $exe = Install-App $txt.Text.Trim() $cDesk.Checked $cStart.Checked
        $bar.Value = 100
        Msg "تم تثبيت $AppName بنجاح!" "Information"
        if ($cRun.Checked) { Start-Process $exe }
        $form.Close()
    } catch { Msg "حصلت مشكلة أثناء التثبيت:`n$_" "Error"; $bi.Enabled = $true; $bc.Enabled = $true; $bar.Value = 0 }
})
[void]$form.ShowDialog()
Remove-Item $SrcDir -Recurse -Force -ErrorAction SilentlyContinue
