# بينشر إصدار جديد من CleanPro PRO على GitHub Releases، وكل اللي متثبت عندهم البرنامج هيوصلهم التحديث تلقائي.
#
# الاستخدام:
#   .\publish.ps1 -Version 3.3.0 -Notes "حاجة جديدة","إصلاح مشكلة"
#
# لازم رقم الإصدار يكون أكبر من آخر إصدار منشور.
param(
    [Parameter(Mandatory)][string]$Version,
    [string[]]$Notes = @()
)
$ErrorActionPreference = "Stop"
$Repo = "ahmedattya95/CleanPro-PRO"
$BaseUrl = "https://github.com/$Repo/releases/latest/download/"
$root = Split-Path $PSScriptRoot

# متأكدين إن الإصدار أحدث من المنشور
$latest = (gh release view --repo $Repo --json tagName -q .tagName 2>$null) -replace '^v', ''
if ($latest -and ([version]$Version -le [version]$latest)) { throw "الإصدار $Version مش أحدث من المنشور ($latest)." }

# نحدّث رقم الإصدار في الكود نفسه
$src = Join-Path $root "CleanProPro.ps1"
$t = [IO.File]::ReadAllText($src) -replace '\$AppVersion = "[^"]*"', ('$AppVersion = "' + $Version + '"')
[IO.File]::WriteAllText($src, $t, (New-Object Text.UTF8Encoding $true))

# نبني
& (Join-Path $PSScriptRoot "release.ps1") -Version $Version -BaseUrl $BaseUrl -Notes $Notes | Out-Null
$rel = Join-Path $root "release"

# ننشر
$body = "## CleanPro PRO v$Version`n`n**الجديد:**`n" + (($Notes | ForEach-Object { "- $_" }) -join "`n") +
        "`n`n**التنزيل:** ``CleanPro-PRO-Setup.exe`` (تثبيت) أو ``CleanPro-PRO.exe`` (محمول)."
$nf = Join-Path $env:TEMP "cleanpro-notes.md"; Set-Content $nf $body -Encoding UTF8
gh release create "v$Version" (Join-Path $rel "CleanPro-PRO-Setup.exe") (Join-Path $rel "CleanPro-PRO.exe") (Join-Path $rel "version.json") `
    --repo $Repo --title "CleanPro PRO v$Version" --notes-file $nf --latest
Remove-Item $nf

# نحدّث النسخ المحلية
Copy-Item (Join-Path $rel "CleanPro-PRO.exe") (Join-Path $root "CleanPro PRO.exe") -Force
Copy-Item (Join-Path $rel "CleanPro-PRO-Setup.exe") (Join-Path $root "CleanPro PRO Setup.exe") -Force
Write-Host "تم نشر v$Version. البرامج المتثبتة هتلاقي التحديث أول ما تفتح." -ForegroundColor Green
