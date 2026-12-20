<p align="center"><img src="CleanPro.png" width="96" alt="CleanPro PRO"></p>

<h1 align="center">CleanPro PRO</h1>

<p align="center">منظف ومُسرّع ويندوز، وفيه إلغاء تثبيت البرامج ومعلومات الجهاز، في برنامج واحد بالعربي والإنجليزي.<br>
A Windows cleaner, uninstaller and system-info tool in one app (Arabic / English).</p>

<p align="center"><a href="../../releases/latest"><b>⬇ تنزيل آخر إصدار / Download latest release</b></a></p>

---

## المميزات / Features

| | |
|---|---|
| 🧹 **تنظيف الملفات** | 16 فئة: الملفات المؤقتة، وكاش المتصفحات (Chrome وEdge وFirefox وOpera وBrave)، وكاش Discord وTeams، والصور المصغّرة، وكاش تحديثات ويندوز، والسجلات، وسلة المحذوفات، وكاش DNS |
| 🚀 **تسريع الذاكرة** | بيفضّي الذاكرة اللي البرامج حاجزاها، وبيعرض أكتر البرامج استهلاكًا للرام وتقدر تقفلها |
| 🗑 **إلغاء تثبيت البرامج** | تختار برنامج أو أكتر وتشيلهم مرة واحدة، وبعدها بيدوّر على البقايا: الفولدرات بتروح سلة المحذوفات، ومفاتيح الريجستري بيتعملها نسخة احتياطية قبل المسح |
| ⚡ **برامج بدء التشغيل** | توقف البرامج اللي بتفتح مع الويندوز أو ترجّعها |
| 📦 **الملفات الكبيرة** | بيدوّر على أكبر الملفات في أي فولدر |
| 🖥 **معلومات الجهاز** | المعالج وحرارته، والرام شريحة شريحة، وكارت الشاشة، والهاردات وحالتها، واللوحة الأم، والشبكة. وتقدر تصدّر التقرير |
| 🛠 **أدوات النظام** | SFC، وDisk Cleanup، وإلغاء التجزئة، وDefender، وتقرير البطارية... |
| 🌐 **لغتين** | عربي (من اليمين للشمال) وإنجليزي (من الشمال لليمين) |
| 🎨 **5 ثيمات** | داكن، فاتح، أزرق ليلي، أسود AMOLED، بنفسجي |
| 🔄 **تحديث تلقائي** | من GitHub Releases، وبيتأكد من الملف بـ SHA256 قبل التثبيت |

كل الشغل التقيل بيتعمل في الخلفية، فالواجهة مبتهنّجش.

## التثبيت / Install

- **`CleanPro-PRO-Setup.exe`**: برنامج تثبيت. بيعمل اختصارات، وبيتسجّل في إعدادات ويندوز، وفيه إلغاء تثبيت.
- **`CleanPro-PRO.exe`**: نسخة محمولة (Portable) من غير تثبيت. بياناتها بتتحفظ في فولدر `CleanPro-Data` جنبها.

محتاج ويندوز 10 أو 11. البرنامج بيطلب صلاحيات المسؤول عشان ينظّف ملفات النظام.

> الملفات مش موقّعة رقميًا، فممكن يطلعلك تحذير SmartScreen. دوس **More info** وبعدين **Run anyway**.

## البناء من الكود / Build from source

البرنامج مكتوب بـ PowerShell و WinForms، وبيتحوّل لـ exe بـ [PS2EXE](https://github.com/MScholtes/PS2EXE).

```powershell
Install-Module ps2exe -Scope CurrentUser
.\installer\build-setup.ps1                      # CleanPro PRO.exe + Portable.zip + Setup.exe
.\installer\publish.ps1 -Version 3.2.1 -Notes "..."   # بيبني وينشر إصدار جديد على GitHub Releases
```

تشغيل مباشر من غير بناء:

```powershell
powershell -STA -ExecutionPolicy Bypass -File .\CleanProPro.ps1
```

## هيكل المشروع / Project layout

| الملف | الوظيفة |
|---|---|
| `CleanProPro.ps1` | البرنامج كله |
| `CleanPro.ps1` | النسخة البسيطة الأولى (منظف بس) |
| `installer/Setup.template.ps1` | برنامج التثبيت وإلغاء التثبيت |
| `installer/build-setup.ps1` | بناء محلي |
| `installer/release.ps1` | بيبني إصدار وبيعمل `version.json` |
| `installer/publish.ps1` | بينشر على GitHub Releases |
| `installer/dict-en.txt` | الترجمة الإنجليزية (المفتاح هو النص العربي) |
| `installer/i18n-wrap.ps1` | بيلف أي نص عربي جديد بدالة الترجمة `T` |
| `installer/make-icon.ps1` | بيرسم الأيقونة |

### إضافة نص جديد / Adding UI text
اكتب النص بالعربي عادي في `CleanProPro.ps1`، وبعدين:
1. شغّل `installer/i18n-wrap.ps1 -Path CleanProPro.ps1 -KeysOut installer/keys.txt`، وده بيلف أي نص عربي جديد بالدالة `T`.
2. ضيف الترجمة في `installer/dict-en.txt` وفي قاموس `$Dict` جوه `CleanProPro.ps1`.

## الرخصة / License

[MIT](LICENSE): تقدر تستخدم الكود وتعدّله وتوزّعه بحرية، بشرط تسيب ملف الرخصة معاه.

