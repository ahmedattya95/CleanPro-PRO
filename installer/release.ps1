# يبني إصدار جديد كامل في فولدر release\ :
#   CleanPro-PRO.exe + CleanPro-PRO-Setup.exe + version.json
# بعدها ترفع الثلاث ملفات على المكان اللي BaseUrl بيشاور عليه.
#
# مثال:
#   .\release.ps1 -Version 3.3.0 -BaseUrl "https://example.com/cleanpro/" -Notes "تحسين سرعة الفحص","إصلاح أخطاء"
param(
    [Parameter(Mandatory)][string]$Version,
    [Parameter(Mandatory)][string]$BaseUrl,
    [string[]]$Notes = @()
)
$ErrorActionPreference = "Stop"
if (-not $BaseUrl.EndsWith("/")) { $BaseUrl += "/" }
$root = Split-Path $PSScriptRoot
$rel = Join-Path $root "release"; New-Item -ItemType Directory $rel -Force | Out-Null
$ico = Join-Path $root "CleanPro.ico"
$utf8 = New-Object Text.UTF8Encoding $true
Import-Module ps2exe

# 1) البرنامج نفسه بالإصدار ورابط التحديث
$src = [IO.File]::ReadAllText((Join-Path $root "CleanProPro.ps1"))
$src = $src -replace '\$AppVersion = "[^"]*"', ('$AppVersion = "' + $Version + '"')
$src = $src.Replace('"__UPDATE_URL__"', '"' + $BaseUrl + 'version.json"')
$genApp = Join-Path $PSScriptRoot "app.generated.ps1"; [IO.File]::WriteAllText($genApp, $src, $utf8)
$appExe = Join-Path $rel "CleanPro-PRO.exe"
Invoke-ps2exe -inputFile $genApp -outputFile $appExe -iconFile $ico -noConsole -requireAdmin -STA -title "CleanPro PRO" -product "CleanPro PRO" -version "$Version.0" *> $null
Remove-Item $genApp
if (-not (Test-Path $appExe)) { throw "فشل بناء البرنامج" }

# 2) برنامج التثبيت وجواه البرنامج
$tpl = [IO.File]::ReadAllText((Join-Path $PSScriptRoot "Setup.template.ps1")).Replace("__VERSION__", $Version)
$genSetup = Join-Path $PSScriptRoot "setup.generated.ps1"; [IO.File]::WriteAllText($genSetup, $tpl, $utf8)
$tmpApp = Join-Path $env:TEMP "cp-build\CleanPro PRO.exe"; New-Item -ItemType Directory (Split-Path $tmpApp) -Force | Out-Null; Copy-Item $appExe $tmpApp -Force
$setupExe = Join-Path $rel "CleanPro-PRO-Setup.exe"
Invoke-ps2exe -inputFile $genSetup -outputFile $setupExe -iconFile $ico -noConsole -requireAdmin -STA `
    -embedFiles @{ '%TEMP%\CleanProSetup\CleanPro PRO.exe' = $tmpApp; '%TEMP%\CleanProSetup\CleanPro.ico' = $ico } `
    -title "CleanPro PRO Setup" -product "CleanPro PRO" -description "CleanPro PRO Installer" -version "$Version.0" *> $null
Remove-Item $genSetup; Remove-Item (Split-Path $tmpApp) -Recurse -Force
if (-not (Test-Path $setupExe)) { throw "فشل بناء برنامج التثبيت" }

# 3) version.json
$manifest = [ordered]@{
    version     = $Version
    date        = (Get-Date -Format "yyyy-MM-dd")
    notes       = $Notes
    setup       = $BaseUrl + "CleanPro-PRO-Setup.exe"
    setupSha256 = (Get-FileHash $setupExe -Algorithm SHA256).Hash
    exe         = $BaseUrl + "CleanPro-PRO.exe"
    exeSha256   = (Get-FileHash $appExe -Algorithm SHA256).Hash
}
[IO.File]::WriteAllText((Join-Path $rel "version.json"), ($manifest | ConvertTo-Json), (New-Object Text.UTF8Encoding $false))
Write-Host "تم! ارفع محتويات الفولدر ده على $BaseUrl :" -ForegroundColor Green
Get-ChildItem $rel | Select-Object Name, Length
