# يبني CleanPro PRO.exe + النسخة المحمولة + CleanPro PRO Setup.exe (من غير رابط تحديث)
# للإصدار اللي فيه تحديث تلقائي استخدم release.ps1
$root = Split-Path $PSScriptRoot; $ico = Join-Path $root "CleanPro.ico"; $utf8 = New-Object Text.UTF8Encoding $true
$ver = ([regex]::Match([IO.File]::ReadAllText((Join-Path $root "CleanProPro.ps1")), '\$AppVersion = "([^"]+)"')).Groups[1].Value
Import-Module ps2exe
$app = Join-Path $root "CleanPro PRO.exe"
Invoke-ps2exe -inputFile (Join-Path $root "CleanProPro.ps1") -outputFile $app -iconFile $ico -noConsole -requireAdmin -STA -title "CleanPro PRO" -product "CleanPro PRO" -version "$ver.0" *> $null
$port = Join-Path $root "CleanPro PRO Portable"; New-Item -ItemType Directory $port -Force | Out-Null; Copy-Item $app $port -Force
Compress-Archive -Path $port -DestinationPath (Join-Path $root "CleanPro PRO Portable.zip") -Force
$gen = Join-Path $PSScriptRoot "setup.generated.ps1"
[IO.File]::WriteAllText($gen, [IO.File]::ReadAllText((Join-Path $PSScriptRoot "Setup.template.ps1")).Replace("__VERSION__", $ver), $utf8)
Invoke-ps2exe -inputFile $gen -outputFile (Join-Path $root "CleanPro PRO Setup.exe") -iconFile $ico -noConsole -requireAdmin -STA `
    -embedFiles @{ '%TEMP%\CleanProSetup\CleanPro PRO.exe' = $app; '%TEMP%\CleanProSetup\CleanPro.ico' = $ico } `
    -title "CleanPro PRO Setup" -product "CleanPro PRO" -description "CleanPro PRO Installer" -version "$ver.0" *> $null
Remove-Item $gen
"built v$ver"
