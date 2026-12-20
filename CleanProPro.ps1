# CleanPro PRO - منظف ومُسرّع ويندوز
Add-Type -AssemblyName System.Windows.Forms, System.Drawing, Microsoft.VisualBasic
# الأوامر دي بتتنادى من أزرار الواجهة، وجوه event handlers الـ PowerShell مبيحمّلش الموديولات لوحده
foreach ($m in "DnsClient", "Defender") { try { Import-Module $m -ErrorAction Stop -WarningAction SilentlyContinue 3>$null } catch { } }

# ---------- عناصر الواجهة المرسومة (C#) ----------
$ControlsCs = @'
// CleanPro PRO - custom WinForms controls (compiled at startup with Add-Type)
// C# 5 only (Windows PowerShell 5.1 / .NET Framework compiler).
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace CPUI
{
    public static class Gfx
    {
        [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int i);
        [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr h, int attr, ref int val, int size);

        public static GraphicsPath Round(RectangleF r, float rad)
        {
            GraphicsPath p = new GraphicsPath();
            float d = rad * 2;
            if (d <= 0 || r.Width < d || r.Height < d) { p.AddRectangle(r); return p; }
            p.AddArc(r.X, r.Y, d, d, 180, 90);
            p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
            p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
            p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
            p.CloseFigure();
            return p;
        }
        public static Color Mix(Color a, Color b, float t)
        {
            return Color.FromArgb((int)(a.R + (b.R - a.R) * t), (int)(a.G + (b.G - a.G) * t), (int)(a.B + (b.B - a.B) * t));
        }
        // true when Windows already mirrors this control (RightToLeftLayout); then we draw as LTR
        public static bool Mirrored(Control c)
        {
            return c.IsHandleCreated && (GetWindowLong(c.Handle, -20) & 0x400000) != 0;
        }
        // RTL that we must handle ourselves (not mirrored by Windows)
        public static bool ManualRtl(Control c) { return c.RightToLeft == RightToLeft.Yes && !Mirrored(c); }
        public static TextFormatFlags Dir(Control c) { return c.RightToLeft == RightToLeft.Yes ? TextFormatFlags.RightToLeft : TextFormatFlags.Default; }
        public static void DarkTitleBar(IntPtr h, bool dark)
        {
            int v = dark ? 1 : 0;
            try { DwmSetWindowAttribute(h, 20, ref v, 4); } catch { }
        }
        public static void Buffer(Control c)
        {
            typeof(Control).GetProperty("DoubleBuffered", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance).SetValue(c, true, null);
        }
    }

    // Main window: composited painting removes flicker when switching pages
    public class AppForm : Form
    {
        public static bool Composited = true;
        protected override CreateParams CreateParams
        {
            get { CreateParams cp = base.CreateParams; if (Composited) cp.ExStyle |= 0x02000000; return cp; }
        }
    }

    public class BufferedPanel : Panel
    {
        public BufferedPanel()
        {
            SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint, true);
        }
    }

    // Rounded card. BackColor = page colour (shows in the corners), Fill = card colour.
    public class Card : BufferedPanel
    {
        public int Radius = 14;
        public Color Fill = Color.FromArgb(34, 37, 46);
        public Card() { SetStyle(ControlStyles.ResizeRedraw, true); }
        protected override void OnPaint(PaintEventArgs e)
        {
            e.Graphics.Clear(BackColor);
            e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
            using (GraphicsPath p = Gfx.Round(new RectangleF(0, 0, Width - 1, Height - 1), Radius))
            using (SolidBrush b = new SolidBrush(Fill)) e.Graphics.FillPath(b, p);
            base.OnPaint(e);
        }
    }

    // Circular gauge (270° arc) with the percentage in the middle
    public class Gauge : Control
    {
        int _v;
        public int Value { get { return _v; } set { _v = Math.Max(0, Math.Min(100, value)); Invalidate(); } }
        public Color Track = Color.FromArgb(60, 60, 70);
        public Color Bar = Color.FromArgb(0, 200, 120);
        public Color TextColor = Color.White;
        public Color SubColor = Color.Gray;
        public string Sub = "";
        public float Thickness = 11;
        protected override AccessibleObject CreateAccessibilityInstance() { return new GaugeAcc(this); }
        class GaugeAcc : Control.ControlAccessibleObject
        {
            Gauge o;
            public GaugeAcc(Gauge g) : base(g) { o = g; }
            public override AccessibleRole Role { get { return AccessibleRole.ProgressBar; } }
            public override string Value { get { return o.Value + "%"; } }
        }
        public Gauge()
        {
            SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true);
        }
        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            g.Clear(BackColor);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            float s = Math.Min(Width, Height) - Thickness - 2;
            RectangleF r = new RectangleF((Width - s) / 2f, (Height - s) / 2f, s, s);
            using (Pen p = new Pen(Track, Thickness)) { p.StartCap = LineCap.Round; p.EndCap = LineCap.Round; g.DrawArc(p, r, 135, 270); }
            if (_v > 0)
                using (Pen p = new Pen(Bar, Thickness)) { p.StartCap = LineCap.Round; p.EndCap = LineCap.Round; g.DrawArc(p, r, 135, 270f * _v / 100f); }
            Rectangle tr = new Rectangle(0, (int)(Height / 2f - s * 0.22f), Width, (int)(s * 0.36f));
            using (Font f = new Font("Segoe UI Semibold", Math.Max(9f, s / 5.2f)))
                TextRenderer.DrawText(g, _v + "%", f, tr, TextColor, TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding);
            if (!string.IsNullOrEmpty(Sub))
            {
                Rectangle sr = new Rectangle(0, (int)(Height / 2f + s * 0.16f), Width, (int)(s * 0.2f));
                using (Font f = new Font("Segoe UI", Math.Max(7.5f, s / 14f)))
                    TextRenderer.DrawText(g, Sub, f, sr, SubColor, TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | Gfx.Dir(this));
            }
        }
    }

    // Thin rounded progress bar (same Value/Maximum API as ProgressBar)
    public class FlatBar : Control
    {
        int _v, _m = 100;
        public int Value { get { return _v; } set { _v = Math.Max(0, Math.Min(_m, value)); Invalidate(); } }
        public int Maximum { get { return _m; } set { _m = Math.Max(1, value); if (_v > _m) _v = _m; Invalidate(); } }
        public Color Track = Color.FromArgb(60, 60, 70);
        public Color Bar = Color.FromArgb(0, 200, 120);
        public FlatBar()
        {
            SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true);
        }
        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            g.Clear(BackColor);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            float rad = (Height - 1) / 2f;
            using (GraphicsPath p = Gfx.Round(new RectangleF(0, 0, Width - 1, Height - 1), rad))
            using (SolidBrush b = new SolidBrush(Track)) g.FillPath(b, p);
            float w = (Width - 1) * (float)_v / _m;
            if (w >= 1)
            {
                float x = Gfx.ManualRtl(this) ? Width - 1 - w : 0;
                using (GraphicsPath p = Gfx.Round(new RectangleF(x, 0, Math.Max(w, Height - 1), Height - 1), rad))
                using (SolidBrush b = new SolidBrush(Bar)) g.FillPath(b, p);
            }
        }
    }

    // Rounded button with hover / pressed states
    public class FlatButton : Button
    {
        public int Radius = 10;
        bool _hot, _down;
        public FlatButton()
        {
            SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true);
            FlatStyle = FlatStyle.Flat; FlatAppearance.BorderSize = 0; Cursor = Cursors.Hand; TextAlign = ContentAlignment.MiddleCenter;
        }
        Color Corner()
        {
            if (Parent == null) return BackColor;
            Card c = Parent as Card; return c != null ? c.Fill : Parent.BackColor;
        }
        protected override void OnMouseEnter(EventArgs e) { _hot = true; Invalidate(); base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { _hot = false; _down = false; Invalidate(); base.OnMouseLeave(e); }
        protected override void OnMouseDown(MouseEventArgs e) { _down = true; Invalidate(); base.OnMouseDown(e); }
        protected override void OnMouseUp(MouseEventArgs e) { _down = false; Invalidate(); base.OnMouseUp(e); }
        protected override void OnEnabledChanged(EventArgs e) { Invalidate(); base.OnEnabledChanged(e); }
        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            Color corner = Corner();
            g.Clear(corner);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            Color fill = BackColor;
            if (!Enabled) fill = Gfx.Mix(BackColor, corner, 0.55f);
            else if (_down) fill = Gfx.Mix(BackColor, Color.Black, 0.18f);
            else if (_hot) fill = Gfx.Mix(BackColor, Color.White, 0.14f);
            using (GraphicsPath p = Gfx.Round(new RectangleF(0, 0, Width - 1, Height - 1), Radius))
            using (SolidBrush b = new SolidBrush(fill)) g.FillPath(b, p);
            TextFormatFlags f = TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPrefix | Gfx.Dir(this);
            bool right = TextAlign == ContentAlignment.MiddleRight || TextAlign == ContentAlignment.TopRight || TextAlign == ContentAlignment.BottomRight;
            bool left = TextAlign == ContentAlignment.MiddleLeft || TextAlign == ContentAlignment.TopLeft || TextAlign == ContentAlignment.BottomLeft;
            if (Gfx.Mirrored(this)) { bool t = right; right = left; left = t; }
            if (right) f |= TextFormatFlags.Right; else if (left) f |= TextFormatFlags.Left; else f |= TextFormatFlags.HorizontalCenter;
            Rectangle tr = new Rectangle(14, 0, Width - 28, Height);
            TextRenderer.DrawText(g, Text, Font, tr, Enabled ? ForeColor : Gfx.Mix(ForeColor, corner, 0.4f), f);
        }
    }

    // Sidebar item: icon glyph + text, hover and an accent bar when active
    public class NavItem : Control
    {
        public string Glyph = "";
        public string IconFont = "Segoe MDL2 Assets";
        bool _active, _hot;
        public bool Active { get { return _active; } set { _active = value; Invalidate(); } }
        public Color Accent = Color.FromArgb(0, 200, 120);
        public Color Muted = Color.Gray;
        public Color HoverBack = Color.FromArgb(40, 40, 50);
        public Color ActiveBack = Color.FromArgb(40, 40, 50);
        public NavItem()
        {
            SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true);
            Cursor = Cursors.Hand;
        }
        public void PerformClick() { OnClick(EventArgs.Empty); }
        protected override AccessibleObject CreateAccessibilityInstance() { return new NavAcc(this); }
        class NavAcc : Control.ControlAccessibleObject
        {
            NavItem o;
            public NavAcc(NavItem n) : base(n) { o = n; }
            public override AccessibleRole Role { get { return AccessibleRole.PushButton; } }
            public override string Name { get { return o.Text; } }
            public override string DefaultAction { get { return "Press"; } }
            public override AccessibleStates State { get { return base.State | (o.Active ? AccessibleStates.Selected : AccessibleStates.None); } }
            public override void DoDefaultAction() { o.PerformClick(); }
        }
        protected override void OnMouseEnter(EventArgs e) { _hot = true; Invalidate(); base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { _hot = false; Invalidate(); base.OnMouseLeave(e); }
        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            g.Clear(BackColor);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            bool rtl = Gfx.ManualRtl(this);
            RectangleF pill = new RectangleF(10, 3, Width - 20, Height - 6);
            if (_active || _hot)
                using (GraphicsPath p = Gfx.Round(pill, 10))
                using (SolidBrush b = new SolidBrush(_active ? ActiveBack : HoverBack)) g.FillPath(b, p);
            if (_active)
            {
                float bx = rtl ? Width - 14 : 10;
                using (GraphicsPath p = Gfx.Round(new RectangleF(bx, 13, 4, Height - 26), 2))
                using (SolidBrush b = new SolidBrush(Accent)) g.FillPath(b, p);
            }
            Color ic = _active ? Accent : Muted;
            Color tc = _active ? Accent : ForeColor;
            Rectangle iconR = rtl ? new Rectangle(Width - 58, 0, 34, Height) : new Rectangle(24, 0, 34, Height);
            Rectangle textR = rtl ? new Rectangle(14, 0, Width - 76, Height) : new Rectangle(62, 0, Width - 76, Height);
            using (Font f = new Font(IconFont, 12f))
                TextRenderer.DrawText(g, Glyph, f, iconR, ic, TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding);
            TextFormatFlags tf = TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPrefix | Gfx.Dir(this);
            tf |= rtl ? TextFormatFlags.Right : TextFormatFlags.Left;
            using (Font f = new Font(Font, _active ? FontStyle.Bold : FontStyle.Regular))
                TextRenderer.DrawText(g, Text, f, textR, tc, tf);
        }
    }

    // ListView with themed header, taller rows, no flicker; the last column fills the width
    public class ThemedList : ListView
    {
        public Color HeaderBack = Color.FromArgb(40, 40, 50);
        public Color HeaderFore = Color.Gray;
        public Color Line = Color.FromArgb(60, 60, 70);
        bool _fitting;
        public ThemedList()
        {
            OwnerDraw = true; DoubleBuffered = true; View = View.Details; FullRowSelect = true;
            BorderStyle = BorderStyle.None; HeaderStyle = ColumnHeaderStyle.Nonclickable;
            ImageList il = new ImageList(); il.ImageSize = new Size(1, 28); SmallImageList = il;
        }
        protected override void OnDrawColumnHeader(DrawListViewColumnHeaderEventArgs e)
        {
            using (SolidBrush b = new SolidBrush(HeaderBack)) e.Graphics.FillRectangle(b, e.Bounds);
            using (Pen p = new Pen(Line)) e.Graphics.DrawLine(p, e.Bounds.Left, e.Bounds.Bottom - 1, e.Bounds.Right, e.Bounds.Bottom - 1);
            Rectangle r = new Rectangle(e.Bounds.X + 8, e.Bounds.Y, e.Bounds.Width - 16, e.Bounds.Height);
            TextFormatFlags f = TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis | TextFormatFlags.Left | Gfx.Dir(this);
            using (Font fnt = new Font(Font, FontStyle.Bold)) TextRenderer.DrawText(e.Graphics, e.Header.Text, fnt, r, HeaderFore, f);
        }
        protected override void OnDrawItem(DrawListViewItemEventArgs e) { e.DrawDefault = true; }
        protected override void OnDrawSubItem(DrawListViewSubItemEventArgs e) { e.DrawDefault = true; }
        public void FitLastColumn()
        {
            if (_fitting || Columns.Count == 0 || !IsHandleCreated) return;
            _fitting = true;
            try
            {
                int used = 0;
                for (int i = 0; i < Columns.Count - 1; i++) used += Columns[i].Width;
                int w = ClientSize.Width - used - 2;
                if (w > 60) Columns[Columns.Count - 1].Width = w;
            }
            finally { _fitting = false; }
        }
        protected override void OnResize(EventArgs e) { base.OnResize(e); FitLastColumn(); }
        protected override void OnHandleCreated(EventArgs e) { base.OnHandleCreated(e); FitLastColumn(); }
    }
}
'@
Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing, Accessibility -TypeDefinition $ControlsCs
[System.Windows.Forms.Application]::EnableVisualStyles()
Add-Type -Namespace CP -Name Native -MemberDefinition @'
[DllImport("psapi.dll")] public static extern bool EmptyWorkingSet(System.IntPtr hProcess);
'@

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$L = $env:LOCALAPPDATA; $R = $env:APPDATA
# Portable: البيانات بتتحفظ في فولدر جنب البرنامج (ولو مش متاح للكتابة تروح AppData)
$AppPath = [Diagnostics.Process]::GetCurrentProcess().MainModule.FileName; $ScriptPath = $PSCommandPath
$AppDir = if ($AppPath -like "*powershell*.exe") { $PSScriptRoot } else { Split-Path $AppPath }
$DataDir = Join-Path $AppDir "CleanPro-Data"
try { if (-not (Test-Path $DataDir)) { New-Item -ItemType Directory $DataDir -ErrorAction Stop | Out-Null }; $probe = Join-Path $DataDir ".w"; Set-Content $probe 1 -ErrorAction Stop; Remove-Item $probe }
catch { $DataDir = Join-Path $R "CleanPro"; if (-not (Test-Path $DataDir)) { New-Item -ItemType Directory $DataDir | Out-Null } }
$StatsFile = Join-Path $DataDir "stats.json"; $StartupBackup = Join-Path $DataDir "startup-backup.json"

# ---------- التحديث التلقائي ----------
$AppVersion = "3.3.1"
# رابط ملف version.json على الإنترنت. ممكن تغيّره من غير إعادة بناء بملف update-url.txt جنب البرنامج
$UpdateUrl = "https://github.com/ahmedattya95/CleanPro-PRO/releases/latest/download/version.json"
$urlFile = Join-Path $AppDir "update-url.txt"; if (Test-Path $urlFile) { $UpdateUrl = (Get-Content $urlFile -Raw).Trim() }

# ---------- الإعدادات (اللغة / الثيم / التحديث) ----------
$SettingsFile = Join-Path $DataDir "settings.json"
$Settings = [pscustomobject]@{ Lang = "ar"; Theme = "dark"; AutoUpdate = $true }
if (Test-Path $SettingsFile) { try { $s = Get-Content $SettingsFile -Raw | ConvertFrom-Json; foreach ($k in "Lang", "Theme", "AutoUpdate") { if ($null -ne $s.$k) { $Settings.$k = $s.$k } } } catch {} }
function Save-Settings { $Settings | ConvertTo-Json | Set-Content $SettingsFile -Encoding UTF8 }
$Lang = $Settings.Lang; $IsRTL = ($Lang -eq "ar")
$RTL = if ($IsRTL) { "Yes" } else { "No" }

# ---------- الترجمة ----------
# كل النصوص في البرنامج بتعدّي على T. العربي هو الأصل، والقاموس ده بيترجمه للإنجليزي
$I18nSrc = @"
`$Lang = '$Lang'
`$Dict = @{
    "مستخدمة" = "used"
    "فاضية" = "free"
    "من " = "of "
    "فحص وتنظيف سريع" = "Quick scan and clean"
    "إجمالي ما تم توفيره" = "Total space freed"
    " ... (فحصت " = " ... (scanned "
    " ملف)" = " files)"
    " من " = " of "
    " من الذاكرة" = " of memory"
    "، " = ", "
    "({0}/{1}) بيشيل: {2} ... (كمّل في نافذة برنامج الإزالة)" = "({0}/{1}) Removing: {2} ... (continue in the uninstaller window)"
    "{0}  ({1} شريحة)" = "{0}  ({1} modules)"
    "{0}  {1} {2}  |  الحالة: {3}{4}" = "{0}  {1} {2}  |  Health: {3}{4}"
    "{0} أنوية / {1} خيط" = "{0} cores / {1} threads"
    "`n`nالجديد:`n" = "`n`nWhat's new:`n"
    "`nالملفات المفتوحة حاليًا اتسابت." = "`nFiles currently in use were skipped."
    "↻ تحديث" = "↻ Refresh"
    "⏸ إيقاف" = "⏸ Disable"
    "▶ تفعيل" = "▶ Enable"
    "● بدون صلاحيات مسؤول" = "● Not running as admin"
    "● وضع المسؤول مفعّل" = "● Running as admin"
    "♻  إجمالي ما تم توفيره" = "♻  Total space freed"
    "⚡ فحص وتنظيف سريع" = "⚡ Quick scan and clean"
    "✔ تم" = "✔ Done"
    "✖ إغلاق المحدد" = "✖ End selected"
    "اتحفظ في: {0}" = "Saved to: {0}"
    "اتحفظت الإعدادات" = "Settings saved"
    "اتمسح {0} من {1}. (الأحمر محتاج صلاحيات مسؤول أو مستخدم دلوقتي)" = "Removed {0} of {1}. (Red items need admin rights or are in use)"
    "اتنسخ التقرير" = "Report copied"
    "اختار الفئات واضغط فحص" = "Choose categories and press Scan"
    "اختار فولدر وفحص" = "Choose folder & scan"
    "أدوات النظام" = "System Tools"
    "أدوات ويندوز المفيدة في مكان واحد" = "Useful Windows tools in one place"
    "أزرق ليلي" = "Midnight Blue"
    "اسم الجهاز" = "Computer name"
    "أسود AMOLED" = "AMOLED Black"
    "إعادة ضبط الشبكة (DNS)" = "Reset network (flush DNS)"
    "أكبر من 1 GB" = "Larger than 1 GB"
    "أكبر من 100 MB" = "Larger than 100 MB"
    "أكبر من 500 MB" = "Larger than 500 MB"
    "الإجمالي" = "Total"
    "الاستخدام الحالي" = "Current load"
    "الاسم" = "Name"
    "الإصدار الحالي: v{0}" = "Current version: v{0}"
    "الإصدار" = "Version"
    "الإعدادات" = "Settings"
    "الأمر" = "Command"
    "الأنوية / الخيوط" = "Cores / Threads"
    "البارتيشن {0}" = "Partition {0}"
    "البحث عن تحديثات للبرنامج" = "Check for app updates"
    "البحث عن تحديثات" = "Check for updates"
    "البرنامج ده محتاج صلاحيات مسؤول." = "This item needs admin rights."
    "البرنامج" = "Program"
    "البطارية" = "Battery"
    "البقايا" = "Leftovers"
    "البند" = "Item"
    "التحديث التلقائي لسه متضبطلوش رابط." = "Auto-update has no server URL configured yet."
    "التحديثات" = "Updates"
    "التخزين" = "Storage"
    "التعريف" = "Driver"
    "الثيم" = "Theme"
    "الحالة" = "Status"
    "الحجم" = "Size"
    "الحرارة ({0})" = "Temperature ({0})"
    "الدقة" = "Resolution"
    "الذاكرة RAM" = "Memory (RAM)"
    "الذاكرة" = "Memory"
    "الرئيسية" = "Home"
    "السرعة القصوى" = "Max speed"
    "السوكيت" = "Socket"
    "الشاشة" = "Monitor"
    "الشبكة" = "Network"
    "الشركة / الموديل" = "Manufacturer / Model"
    "الشركة" = "Manufacturer"
    "الصوت" = "Audio"
    "العربية" = "العربية"
    "إلغاء التثبيت" = "Uninstall"
    "إلغاء تثبيت {0} برنامج؟`n{1}`n`nهيتشالوا واحد ورا التاني، وبعدها هدوّر على البقايا." = "Uninstall {0} program(s)?`n{1}`n`nThey will be removed one after another, then leftovers will be scanned."
    "إلغاء تثبيت البرامج" = "Uninstaller"
    "إلغاء تجزئة / تحسين الأقراص" = "Defragment / optimize drives"
    "الفئة" = "Category"
    "القيمة" = "Value"
    "الكاش L2 / L3" = "L2 / L3 cache"
    "اللغة / Language" = "Language / اللغة"
    "اللغة والشكل والتحديثات" = "Language, appearance and updates"
    "اللوحة الأم" = "Motherboard"
    "المسار" = "Path"
    "المستخدم" = "User"
    "المعالج CPU" = "Processor (CPU)"
    "المكان" = "Scope"
    "الملف اللي نزل مش مطابق (SHA256 غلط)، فمش هثبّته." = "The downloaded file failed verification (SHA256 mismatch), so it will not be installed."
    "الملف" = "File"
    "الملفات الكبيرة" = "Large Files"
    "الملفات" = "Files"
    "الموديل" = "Model"
    "الناشر" = "Publisher"
    "النظام" = "System"
    "النوع" = "Type"
    "إنت على آخر إصدار (v{0})." = "You have the latest version (v{0})."
    "بجمع المعلومات..." = "Collecting information..."
    "بحث عن بقايا فقط" = "Scan leftovers only"
    "بحث:" = "Search:"
    "بدأ الفحص في الخلفية" = "Scan started in the background"
    "بدوّر على البقايا..." = "Scanning for leftovers..."
    "برامج بدء التشغيل" = "Startup Manager"
    "بنفسجي" = "Purple"
    "بيفضّي الذاكرة اللي البرامج حاجزاها ومش بتستخدمها" = "Frees memory that programs reserve but don't use"
    "بينزّل التحديث..." = "Downloading update..."
    "تاريخ تثبيت الويندوز" = "Windows install date"
    "تأكيد" = "Confirm"
    "تالف ✖" = "Failing ✖"
    "تحديث متاح: v{0}" = "Update available: v{0}"
    "تحديث CleanPro PRO" = "CleanPro PRO Update"
    "تحديث" = "Refresh"
    "تحذير !" = "Warning !"
    "تسريع الآن" = "Boost now"
    "تسريع الذاكرة" = "Memory Boost"
    "تشغيل كمسؤول" = "Run as admin"
    "تقارير أخطاء ويندوز" = "Windows error reports"
    "تقرير البطارية" = "Battery report"
    "تم التنظيف! وفرت " = "Cleaning done! Freed "
    "تم تحديث المعلومات " = "Information updated "
    "تم تفريغ " = "Freed "
    "تم توفير: " = "Freed: "
    "تم مسح كاش DNS" = "DNS cache flushed"
    "تنظيف القرص (Disk Cleanup)" = "Disk Cleanup"
    "تنظيف الملفات الزائدة" = "Junk File Cleaner"
    "تنظيف الملفات" = "Junk Cleaner"
    "تنظيف" = "Clean"
    "جاري البحث في " = "Searching in "
    "جاري التنظيف..." = "Cleaning..."
    "جاري الفحص..." = "Scanning..."
    "جاري..." = "Working..."
    "حالة الجهاز" = "System Status"
    "حفظ على سطح المكتب" = "Save to Desktop"
    "حفظ" = "Save"
    "داكن" = "Dark"
    "دوّر على أكبر الملفات اللي واخدة مساحة" = "Find the biggest files taking up space"
    "دوّر على تحديثات أول ما البرنامج يفتح" = "Check for updates when the app starts"
    "ريجستري" = "Registry"
    "سجلات ويندوز (Logs)" = "Windows logs"
    "سلة المحذوفات" = "Recycle Bin"
    "سليم ✔" = "Healthy ✔"
    "شحن {0}%" = "Charge {0}%"
    "شغال من: {0} يوم و {1} ساعة" = "Uptime: {0} days {1} hours"
    "عدد البرامج: {0}" = "Programs: {0}"
    "عدد مرات التنظيف: {0}  |  آخر مرة: {1}" = "Cleanups: {0}  |  Last: {1}"
    "علّم اللي عايز تمسحه. الفولدرات بتروح سلة المحذوفات، ومفاتيح الريجستري بيتعملها نسخة احتياطية الأول." = "Tick what to remove. Folders go to the Recycle Bin; registry keys are backed up first."
    "علّم على برنامج أو أكتر، وبعد ما يتشالوا هيدوّر على البقايا" = "Tick one or more programs; leftovers are scanned after removal"
    "فاتح" = "Light"
    "فاضي " = "Free "
    "فاضي {0} من {1}  ({2})" = "{0} free of {1}  ({2})"
    "فتح المكان" = "Open location"
    "فحص سريع بـ Windows Defender" = "Windows Defender quick scan"
    "فحص ملفات النظام (SFC)" = "System File Checker (SFC)"
    "فحص" = "Scan"
    "فشل التنزيل:`n{0}" = "Download failed:`n{0}"
    "فشل: {0}" = "Failed: {0}"
    "فولدر" = "Folder"
    "فيه إصدار جديد v{0} (إنت على v{1}).{2}`n`nتنزّله وتثبّته دلوقتي؟" = "Version v{0} is available (you have v{1}).{2}`n`nDownload and install it now?"
    "كارت الشاشة GPU" = "Graphics (GPU)"
    "كارت الصوت" = "Sound card"
    "كاش الخطوط والأيقونات" = "Icon cache"
    "كاش الصور المصغرة" = "Thumbnail cache"
    "كاش تحديثات ويندوز" = "Windows Update cache"
    "كاش Delivery Optimization" = "Delivery Optimization cache"
    "كاش Discord" = "Discord cache"
    "كاش Firefox" = "Firefox cache"
    "كاش Google Chrome" = "Google Chrome cache"
    "كاش Microsoft Edge" = "Microsoft Edge cache"
    "كاش Microsoft Teams" = "Microsoft Teams cache"
    "كاش Opera / Brave" = "Opera / Brave cache"
    "كل مواصفات جهازك في مكان واحد" = "All your hardware specs in one place"
    "لازم البرنامج يعيد التشغيل عشان التغيير يظهر. أعيد تشغيله دلوقتي؟" = "The app needs to restart to apply this. Restart now?"
    "لسلة المحذوفات" = "To Recycle Bin"
    "لقيت {0} ملف بإجمالي " = "Found {0} files, total "
    "لم يتم بعد" = "Never"
    "متوقف" = "Disabled"
    "مدير المهام" = "Task Manager"
    "مساحة القرص C:" = "Disk C: usage"
    "مستخدم " = "Used "
    "مستخدم" = "User"
    "مسح المحدد" = "Remove selected"
    "مسح كاش DNS كمان" = "Also flush DNS cache"
    "معلومات الجهاز" = "System Info"
    "مفعّل" = "Enabled"
    "مفيش بقايا. نضيف!" = "No leftovers found. All clean!"
    "مقدرتش أشغّل برنامج الإزالة: {0}`n{1}" = "Couldn't start the uninstaller: {0}`n{1}"
    "مقدرتش أوصل لسيرفر التحديثات.`n{0}" = "Couldn't reach the update server.`n{0}"
    "ملفات المستخدم المؤقتة" = "User temp files"
    "ملفات ويندوز المؤقتة" = "Windows temp files"
    "ملفات Memory Dump" = "Memory dump files"
    "ممكن توفر: " = "You can free: "
    "مواصفات-الجهاز.txt" = "system-specs.txt"
    "نسخ التقرير" = "Copy report"
    "نظام التشغيل" = "Operating system"
    "نظرة سريعة على أداء جهازك" = "A quick look at your PC's health"
    "هيتم إغلاق: {0}`nأي شغل مش متسيّف فيهم هيضيع. متأكد؟" = "This will end: {0}`nAny unsaved work in them will be lost. Continue?"
    "هيتم حذف الملفات في الفئات المختارة. متأكد؟" = "Files in the selected categories will be deleted. Continue?"
    "هيتم مسح {0} عنصر. متأكد؟" = "{0} item(s) will be removed. Continue?"
    "هيتم نقل {0} ملف لسلة المحذوفات. متأكد؟" = "{0} file(s) will be moved to the Recycle Bin. Continue?"
    "وقّف البرامج اللي بتفتح مع الويندوز عشان الجهاز يقوم أسرع" = "Disable programs that start with Windows for a faster boot"
    "CleanPro PRO - تقرير مواصفات الجهاز`r`n" = "CleanPro PRO - System Specs Report`r`n"
}
function T(`$s) { if (`$Lang -eq 'ar') { return `$s }; `$v = `$Dict[`$s]; if (`$v) { return `$v }; return `$s }
"@
. ([scriptblock]::Create($I18nSrc))

# ---------- الثيمات ----------
$Themes = [ordered]@{
    dark     = @{ Name = (T "داكن");        BG = 24, 26, 33;    PANEL = 34, 37, 46;    SIDE = 18, 20, 26;    TEXT = 230, 232, 238; MUTED = 140, 146, 160; ACCENT = 0, 200, 120 }
    light    = @{ Name = (T "فاتح");        BG = 244, 246, 250; PANEL = 255, 255, 255; SIDE = 228, 232, 240; TEXT = 30, 34, 44;    MUTED = 100, 108, 122; ACCENT = 0, 150, 90 }
    midnight = @{ Name = (T "أزرق ليلي");   BG = 16, 24, 44;    PANEL = 26, 38, 66;    SIDE = 10, 16, 32;    TEXT = 225, 233, 250; MUTED = 130, 150, 185; ACCENT = 80, 170, 255 }
    amoled   = @{ Name = (T "أسود AMOLED"); BG = 0, 0, 0;       PANEL = 18, 18, 18;    SIDE = 0, 0, 0;       TEXT = 240, 240, 240; MUTED = 150, 150, 150; ACCENT = 0, 230, 140 }
    purple   = @{ Name = (T "بنفسجي");      BG = 30, 22, 44;    PANEL = 44, 33, 64;    SIDE = 22, 16, 34;    TEXT = 238, 230, 250; MUTED = 160, 145, 185; ACCENT = 190, 120, 255 }
}
if (-not $Themes.Contains($Settings.Theme)) { $Settings.Theme = "dark" }
$TH = $Themes[$Settings.Theme]
function RGB($a) { [Drawing.Color]::FromArgb($a[0], $a[1], $a[2]) }
$C_BG    = RGB $TH.BG
$C_PANEL = RGB $TH.PANEL
$C_SIDE  = RGB $TH.SIDE
$C_TEXT  = RGB $TH.TEXT
$C_MUTED = RGB $TH.MUTED
$C_GREEN = RGB $TH.ACCENT
$C_BLUE  = [Drawing.Color]::FromArgb(60, 140, 255)
$C_RED   = [Drawing.Color]::FromArgb(235, 80, 80)
$C_ORANGE= [Drawing.Color]::FromArgb(255, 160, 40)
function F($size, $bold) { if ($bold) { New-Object Drawing.Font("Segoe UI", $size, [Drawing.FontStyle]::Bold) } else { New-Object Drawing.Font("Segoe UI", $size) } }

function Format-Size($b) { return ([string][char]0x202A + (Format-SizeRaw $b) + [char]0x202C) }
function Format-SizeRaw($b) {
    if ($null -eq $b) { $b = 0 }
    if ($b -ge 1GB) { "{0:N2} GB" -f ($b / 1GB) } elseif ($b -ge 1MB) { "{0:N1} MB" -f ($b / 1MB) } else { "{0:N0} KB" -f ($b / 1KB) }
}
function Get-Stats { if (Test-Path $StatsFile) { Get-Content $StatsFile -Raw | ConvertFrom-Json } else { [pscustomobject]@{ TotalFreed = 0; LastClean = (T "لم يتم بعد"); Cleans = 0 } } }
function Save-Stats($s) { $s | ConvertTo-Json | Set-Content $StatsFile -Encoding UTF8 }

# ---------- فئات التنظيف ----------
$categories = [ordered]@{
    (T "ملفات المستخدم المؤقتة")          = @{ Paths = @($env:TEMP) }
    (T "ملفات ويندوز المؤقتة")            = @{ Paths = @("$env:WINDIR\Temp"); Admin = $true }
    (T "كاش Google Chrome")               = @{ Paths = @("$L\Google\Chrome\User Data"); Filter = '\\(Cache|Code Cache|GPUCache)\\' }
    (T "كاش Microsoft Edge")              = @{ Paths = @("$L\Microsoft\Edge\User Data"); Filter = '\\(Cache|Code Cache|GPUCache)\\' }
    (T "كاش Firefox")                     = @{ Paths = @("$L\Mozilla\Firefox\Profiles"); Filter = '\\cache2\\' }
    (T "كاش Opera / Brave")               = @{ Paths = @("$L\Opera Software", "$L\BraveSoftware\Brave-Browser\User Data"); Filter = '\\(Cache|Code Cache|GPUCache)\\' }
    (T "كاش Discord")                     = @{ Paths = @("$R\discord"); Filter = '\\(Cache|Code Cache|GPUCache)\\' }
    (T "كاش Microsoft Teams")             = @{ Paths = @("$R\Microsoft\Teams", "$L\Packages\MSTeams_8wekyb3d8bbwe\LocalCache"); Filter = '\\(Cache|Code Cache|GPUCache|tmp)\\' }
    (T "كاش الصور المصغرة")               = @{ Paths = @("$L\Microsoft\Windows\Explorer"); Filter = 'thumbcache_.*\.db$' }
    (T "كاش الخطوط والأيقونات")           = @{ Paths = @("$L\Microsoft\Windows\Explorer"); Filter = 'iconcache_.*\.db$' }
    (T "تقارير أخطاء ويندوز")             = @{ Paths = @("$L\Microsoft\Windows\WER", "$env:ProgramData\Microsoft\Windows\WER") }
    (T "ملفات Memory Dump")               = @{ Paths = @("$env:WINDIR\Minidump", "$L\CrashDumps"); Admin = $true }
    (T "سجلات ويندوز (Logs)")             = @{ Paths = @("$env:WINDIR\Logs\CBS", "$env:WINDIR\Logs\DISM"); Filter = '\.(log|cab)$'; Admin = $true }
    (T "كاش تحديثات ويندوز")              = @{ Paths = @("$env:WINDIR\SoftwareDistribution\Download"); Admin = $true }
    (T "كاش Delivery Optimization")       = @{ Paths = @("$env:WINDIR\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache"); Admin = $true }
    (T "سلة المحذوفات")                   = @{ Paths = @("::RECYCLE::") }
}

# ---------- تشغيل الشغل التقيل في الخلفية عشان الواجهة متهنّجش ----------
$Sync = [hashtable]::Synchronized(@{})
function Start-Bg($code, $argList, $onTick, $onDone) {
    $rs = [runspacefactory]::CreateRunspace(); $rs.ApartmentState = "STA"; $rs.Open()
    $init = [powershell]::Create(); $init.Runspace = $rs; [void]$init.AddScript($I18nSrc + "`n" + $WorkerLib).Invoke(); $init.Dispose()
    $ps = [powershell]::Create(); $ps.Runspace = $rs
    [void]$ps.AddScript($code.ToString()); foreach ($a in $argList) { [void]$ps.AddArgument($a) }
    $h = $ps.BeginInvoke()
    $tm = New-Object Windows.Forms.Timer; $tm.Interval = 150
    $tm.Tag = @{ PS = $ps; H = $h; RS = $rs; Tick = $onTick; Done = $onDone }
    $tm.Add_Tick({
        $s = $this.Tag; if ($s.Tick) { & $s.Tick }
        if ($s.H.IsCompleted) {
            $this.Stop(); $r = $null; try { $r = $s.PS.EndInvoke($s.H) } catch {}
            $s.PS.Dispose(); $s.RS.Close(); & $s.Done $r; $this.Dispose()
        }
    })
    $tm.Start()
}
$WorkerLib = @'
function Get-CatFiles($cat) {
    $all = @()
    foreach ($p in $cat.Paths) {
        if ($p -eq "::RECYCLE::" -or -not (Test-Path -LiteralPath $p)) { continue }
        $files = Get-ChildItem -LiteralPath $p -Recurse -Force -File -ErrorAction SilentlyContinue
        if ($cat.Filter) { $files = $files | Where-Object { $_.FullName -match $cat.Filter } }
        $all += $files
    }
    return $all
}
function Get-RecycleSize { $sum = 0; try { foreach ($i in (New-Object -ComObject Shell.Application).NameSpace(10).Items()) { $sum += $i.Size } } catch {}; return $sum }
'@

function Get-CatFiles($cat) {
    $all = @()
    foreach ($p in $cat.Paths) {
        if ($p -eq "::RECYCLE::" -or -not (Test-Path -LiteralPath $p)) { continue }
        $files = Get-ChildItem -LiteralPath $p -Recurse -Force -File -ErrorAction SilentlyContinue
        if ($cat.Filter) { $files = $files | Where-Object { $_.FullName -match $cat.Filter } }
        $all += $files
    }
    return $all
}
function Get-RecycleSize { $sum = 0; try { foreach ($i in (New-Object -ComObject Shell.Application).NameSpace(10).Items()) { $sum += $i.Size } } catch {}; return $sum }

# ---------- النافذة ----------
[CPUI.AppForm]::Composited = $true
$form = New-Object CPUI.AppForm
$form.Text = "CleanPro PRO"; $form.Size = New-Object Drawing.Size(1000, 660); $form.MinimumSize = $form.Size
$form.StartPosition = "CenterScreen"
try { $form.Icon = [Drawing.Icon]::ExtractAssociatedIcon([Diagnostics.Process]::GetCurrentProcess().MainModule.FileName) } catch {}; $form.BackColor = $C_BG; $form.ForeColor = $C_TEXT; $form.Font = F 10 $false
$form.RightToLeft = $RTL; $form.RightToLeftLayout = $IsRTL

# في العربي الفورم معكوس (RightToLeftLayout)، فـ Dock Left بيظهر على اليمين
$side = New-Object Windows.Forms.Panel; $side.Dock = "Left"; $side.Width = 230; $side.BackColor = $C_SIDE
$form.Controls.Add($side)
$content = New-Object CPUI.BufferedPanel; $content.Dock = "Fill"; $content.Padding = New-Object Windows.Forms.Padding(26, 22, 26, 18); $content.BackColor = $C_BG
$form.Controls.Add($content); $content.BringToFront()

$IconFont = if ((New-Object Drawing.Font("Segoe Fluent Icons", 10)).Name -eq "Segoe Fluent Icons") { "Segoe Fluent Icons" } else { "Segoe MDL2 Assets" }
function Glyph($hex) { [string][char][Convert]::ToInt32($hex, 16) }
$logoIco = New-Object Windows.Forms.Label; $logoIco.Text = (Glyph "EA99"); $logoIco.Font = New-Object Drawing.Font($IconFont, 20); $logoIco.ForeColor = $C_GREEN
$logoIco.AutoSize = $true; $logoIco.Location = New-Object Drawing.Point(22, 26); $side.Controls.Add($logoIco)
$logo = New-Object Windows.Forms.Label; $logo.Text = "CleanPro"; $logo.Font = New-Object Drawing.Font("Segoe UI Semibold", 17); $logo.ForeColor = $C_TEXT
$logo.AutoSize = $true; $logo.Location = New-Object Drawing.Point(56, 20); $side.Controls.Add($logo)
$badge = New-Object Windows.Forms.Label; $badge.Text = " PRO "; $badge.Font = F 8 $true; $badge.BackColor = $C_GREEN; $badge.ForeColor = $C_SIDE
$badge.AutoSize = $true; $badge.Location = New-Object Drawing.Point(60, 56); $side.Controls.Add($badge)

$pages = @{}; $navButtons = @()
function New-Page($name) { $p = New-Object CPUI.BufferedPanel; $p.BackColor = $C_BG; $p.Size = New-Object Drawing.Size(714, 561); $p.Visible = $false; $content.Controls.Add($p); $p.Dock = "Fill"; $pages[$name] = $p; return $p }
function Show-Page($name) {
    $content.SuspendLayout()
    foreach ($k in $pages.Keys) { $pages[$k].Visible = ($k -eq $name) }
    $content.ResumeLayout()
    foreach ($b in $script:navButtons) { $b.Active = ($b.Tag -eq $name) }
    if ($name -eq "home") { Update-Dashboard }
    if ($name -eq "specs" -and -not $script:SpecsLoaded) { $script:SpecsLoaded = $true; Load-Specs }
}
$y = 100
$NavIcons = @{ home = "E80F"; clean = "EA99"; boost = "E945"; uninstall = "E74D"; startup = "E7E8"; big = "E8B7"; specs = "E964"; tools = "E90F"; settings = "E713" }
foreach ($n in @(@("home", (T "الرئيسية")), @("clean", (T "تنظيف الملفات")), @("boost", (T "تسريع الذاكرة")), @("uninstall", (T "إلغاء تثبيت البرامج")), @("startup", (T "برامج بدء التشغيل")), @("big", (T "الملفات الكبيرة")), @("specs", (T "معلومات الجهاز")), @("tools", (T "أدوات النظام")), @("settings", (T "الإعدادات")))) {
    $b = New-Object CPUI.NavItem; $b.Text = $n[1]; $b.Tag = $n[0]; $b.Glyph = (Glyph $NavIcons[$n[0]]); $b.IconFont = $IconFont
    $b.Font = F 10.5 $false; $b.Size = New-Object Drawing.Size(230, 44); $b.Location = New-Object Drawing.Point(0, $y)
    $b.BackColor = $C_SIDE; $b.ForeColor = $C_TEXT; $b.Muted = $C_MUTED; $b.Accent = $C_GREEN
    $b.HoverBack = [CPUI.Gfx]::Mix($C_SIDE, $C_TEXT, 0.06); $b.ActiveBack = [CPUI.Gfx]::Mix($C_SIDE, $C_GREEN, 0.14)
    $b.Add_Click({ Show-Page $this.Tag }); $side.Controls.Add($b); $navButtons += $b; $y += 46
}
$adm = New-Object Windows.Forms.Label; $adm.AutoSize = $true; $adm.Location = New-Object Drawing.Point(22, 585); $adm.Font = F 9 $false
if ($isAdmin) { $adm.Text = (T "● وضع المسؤول مفعّل"); $adm.ForeColor = $C_GREEN } else {
    $adm.Text = (T "● بدون صلاحيات مسؤول"); $adm.ForeColor = $C_ORANGE
    $btnAdm = New-Object CPUI.FlatButton; $btnAdm.Text = (T "تشغيل كمسؤول")
    $btnAdm.BackColor = $C_ORANGE; $btnAdm.ForeColor = $C_SIDE; $btnAdm.Font = F 10 $true; $btnAdm.Size = New-Object Drawing.Size(196, 36); $btnAdm.Location = New-Object Drawing.Point(17, 542); $btnAdm.Cursor = "Hand"
    $btnAdm.Add_Click({
        $exe = [Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
        try {
            if ($exe -like "*powershell*.exe") { Start-Process $exe "-NoProfile -ExecutionPolicy Bypass -STA -File `"$ScriptPath`"" -Verb RunAs -WindowStyle Hidden } else { Start-Process $exe -Verb RunAs }
            $form.Close()
        } catch { }
    })
    $side.Controls.Add($btnAdm)
}
$side.Controls.Add($adm)

function New-Title($page, $text, $sub) {
    $t = New-Object Windows.Forms.Label; $t.Text = $text; $t.Font = New-Object Drawing.Font("Segoe UI Semibold", 19); $t.AutoSize = $true; $t.Location = New-Object Drawing.Point(8, 0); $page.Controls.Add($t)
    $s = New-Object Windows.Forms.Label; $s.Text = $sub; $s.ForeColor = $C_MUTED; $s.AutoSize = $true; $s.Location = New-Object Drawing.Point(11, 44); $page.Controls.Add($s)
    return $s
}
function New-Btn($page, $text, $x, $y, $color, $w) {
    if (-not $w) { $w = 170 }
    $b = New-Object CPUI.FlatButton; $b.Text = $text; $b.Size = New-Object Drawing.Size($w, 44); $b.Location = New-Object Drawing.Point($x, $y)
    $b.BackColor = $color; $b.ForeColor = $(if ($color -eq $C_PANEL) { $C_TEXT } else { [Drawing.Color]::White }); $b.Font = F 10.5 $true
    $page.Controls.Add($b); return $b
}
function Set-ListTheme($lv) { $lv.HeaderBack = [CPUI.Gfx]::Mix($C_PANEL, $C_BG, 0.5); $lv.HeaderFore = $C_MUTED; $lv.Line = [CPUI.Gfx]::Mix($C_PANEL, $C_TEXT, 0.1) }
function New-List($page, $y, $h, $cols) {
    $lv = New-Object CPUI.ThemedList; Set-ListTheme $lv
    $lv.BackColor = $C_PANEL; $lv.ForeColor = $C_TEXT; $lv.RightToLeftLayout = $IsRTL; $lv.Location = New-Object Drawing.Point(10, $y)
    $lv.Size = New-Object Drawing.Size(694, $h); $lv.Anchor = "Top,Bottom,Left,Right"
    foreach ($c in $cols) { [void]$lv.Columns.Add($c[0], $c[1]) }
    $page.Controls.Add($lv); $lv.FitLastColumn(); return $lv
}
function New-Card($page, $x, $y, $w, $h) {
    $c = New-Object CPUI.Card; $c.BackColor = $C_BG; $c.Fill = $C_PANEL; $c.Size = New-Object Drawing.Size($w, $h); $c.Location = New-Object Drawing.Point($x, $y); $page.Controls.Add($c); return $c
}
function New-CardLabel($card, $text, $x, $y, $font, $color) {
    $l = New-Object Windows.Forms.Label; $l.Text = $text; $l.AutoSize = $true; $l.BackColor = $card.Fill; $l.ForeColor = $color; $l.Location = New-Object Drawing.Point($x, $y)
    if ($font) { $l.Font = $font }; $card.Controls.Add($l); return $l
}
function New-GaugeCard($page, $x, $y, $title, $glyph) {
    $c = New-Card $page $x $y 330 200
    [void](New-CardLabel $c (Glyph $glyph) 18 18 (New-Object Drawing.Font($IconFont, 13)) $C_GREEN)
    [void](New-CardLabel $c $title 46 16 (New-Object Drawing.Font("Segoe UI Semibold", 11)) $C_TEXT)
    $g = New-Object CPUI.Gauge; $g.Size = New-Object Drawing.Size(140, 140); $g.Location = New-Object Drawing.Point(14, 52); $g.BackColor = $c.Fill
    $g.Track = [CPUI.Gfx]::Mix($C_PANEL, $C_TEXT, 0.1); $g.Bar = $C_GREEN; $g.TextColor = $C_TEXT; $g.SubColor = $C_MUTED; $c.Controls.Add($g)
    $l1 = New-CardLabel $c "" 170 82 (New-Object Drawing.Font("Segoe UI Semibold", 14)) $C_TEXT
    $l2 = New-CardLabel $c "" 172 116 $null $C_MUTED
    $l3 = New-CardLabel $c "" 172 140 $null $C_MUTED
    return @{ Card = $c; Gauge = $g; Big = $l1; Line1 = $l2; Line2 = $l3 }
}
function Get-LevelColor($pct) { if ($pct -gt 85) { $C_RED } elseif ($pct -gt 70) { $C_ORANGE } else { $C_GREEN } }

# ========== الرئيسية ==========
$pgHome = New-Page "home"
$homeSub = New-Title $pgHome (T "حالة الجهاز") (T "نظرة سريعة على أداء جهازك")
$gDisk = New-GaugeCard $pgHome 8 82 (T "مساحة القرص C:") "EDA2"
$gRam  = New-GaugeCard $pgHome 352 82 (T "الذاكرة RAM") "E964"
$cStat = New-Card $pgHome 8 296 330 112
[void](New-CardLabel $cStat (Glyph "E74D") 18 18 (New-Object Drawing.Font($IconFont, 13)) $C_GREEN)
[void](New-CardLabel $cStat (T "إجمالي ما تم توفيره") 46 16 (New-Object Drawing.Font("Segoe UI Semibold", 11)) $C_TEXT)
$statBig = New-CardLabel $cStat "" 18 44 (New-Object Drawing.Font("Segoe UI Semibold", 18)) $C_GREEN
$statSub = New-CardLabel $cStat "" 20 82 $null $C_MUTED
$cSys = New-Card $pgHome 352 296 330 112
[void](New-CardLabel $cSys (Glyph "E770") 18 18 (New-Object Drawing.Font($IconFont, 13)) $C_GREEN)
[void](New-CardLabel $cSys (T "النظام") 46 16 (New-Object Drawing.Font("Segoe UI Semibold", 11)) $C_TEXT)
$sysBig = New-CardLabel $cSys "" 18 46 (New-Object Drawing.Font("Segoe UI Semibold", 12.5)) $C_TEXT
$sysSub = New-CardLabel $cSys "" 20 82 $null $C_MUTED
$btnQuick = New-Btn $pgHome (T "فحص وتنظيف سريع") 8 424 $C_GREEN 674; $btnQuick.Height = 54; $btnQuick.Radius = 14; $btnQuick.Font = New-Object Drawing.Font("Segoe UI Semibold", 12.5)
$btnQuick.ForeColor = $(if ($Settings.Theme -eq "light") { [Drawing.Color]::White } else { $C_SIDE })
$btnQuick.Add_Click({ Show-Page "clean"; $btnScan.PerformClick() })

function Update-Dashboard {
    $d = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
    $pct = [int](100 * ($d.Size - $d.FreeSpace) / $d.Size)
    $gDisk.Gauge.Value = $pct; $gDisk.Gauge.Bar = Get-LevelColor $pct; $gDisk.Gauge.Sub = (T "مستخدمة")
    $gDisk.Big.Text = Format-Size $d.FreeSpace; $gDisk.Line1.Text = (T "فاضية"); $gDisk.Line2.Text = (T "من ") + (Format-Size $d.Size)
    $os = Get-CimInstance Win32_OperatingSystem
    $tot = $os.TotalVisibleMemorySize * 1KB; $free = $os.FreePhysicalMemory * 1KB; $rp = [int](100 * ($tot - $free) / $tot)
    $gRam.Gauge.Value = $rp; $gRam.Gauge.Bar = Get-LevelColor $rp; $gRam.Gauge.Sub = (T "مستخدمة")
    $gRam.Big.Text = Format-Size ($tot - $free); $gRam.Line1.Text = (T "مستخدمة"); $gRam.Line2.Text = (T "من ") + (Format-Size $tot)
    $s = Get-Stats
    $statBig.Text = Format-Size $s.TotalFreed
    $statSub.Text = ((T "عدد مرات التنظيف: {0}  |  آخر مرة: {1}") -f ($($s.Cleans)), ($($s.LastClean)))
    $up = (Get-Date) - $os.LastBootUpTime
    $sysBig.Text = ($os.Caption -replace 'Microsoft ', '')
    $sysSub.Text = (T "شغال من: {0} يوم و {1} ساعة") -f $up.Days, $up.Hours
}
# ========== التنظيف ==========
$clean = New-Page "clean"
$cleanSub = New-Title $clean (T "تنظيف الملفات الزائدة") (T "اختار الفئات واضغط فحص")
$lvClean = New-List $clean 80 380 @(@((T "الفئة"), 420), @((T "الملفات"), 110), @((T "الحجم"), 140))
$lvClean.CheckBoxes = $true
foreach ($k in $categories.Keys) {
    $it = New-Object Windows.Forms.ListViewItem($k); [void]$it.SubItems.Add("—"); [void]$it.SubItems.Add("—")
    $it.Checked = -not ($categories[$k].Admin -and -not $isAdmin); [void]$lvClean.Items.Add($it)
}
$barClean = New-Object CPUI.FlatBar; $barClean.BackColor = $C_BG; $barClean.Track = [CPUI.Gfx]::Mix($C_BG, $C_TEXT, 0.1); $barClean.Bar = $C_GREEN; $barClean.Location = New-Object Drawing.Point(10, 470); $barClean.Size = New-Object Drawing.Size(694, 10); $barClean.Anchor = "Bottom,Left,Right"; $clean.Controls.Add($barClean)
$btnScan  = New-Btn $clean (T "فحص") 10 495 $C_BLUE; $btnScan.Anchor = "Bottom,Left"
$btnClean = New-Btn $clean (T "تنظيف") 190 495 $C_GREEN; $btnClean.Anchor = "Bottom,Left"; $btnClean.Enabled = $false
$chkDns = New-Object Windows.Forms.CheckBox; $chkDns.Text = (T "مسح كاش DNS كمان"); $chkDns.Checked = $true; $chkDns.AutoSize = $true
$chkDns.Location = New-Object Drawing.Point(380, 507); $chkDns.Anchor = "Bottom,Left"; $clean.Controls.Add($chkDns)

function Set-CleanBusy($busy) { $btnScan.Enabled = -not $busy; $btnClean.Enabled = -not $busy; $btnQuick.Enabled = -not $busy }
function Get-CatJobs($onlyChecked) {
    $jobs = @(); $i = 0
    foreach ($it in $lvClean.Items) {
        if (-not $onlyChecked -or $it.Checked) { $c = $categories[$it.Text]; $jobs += @{ Index = $i; Paths = $c.Paths; Filter = $c.Filter } }
        $i++
    }
    return $jobs
}

$btnScan.Add_Click({
    Set-CleanBusy $true; $barClean.Maximum = $lvClean.Items.Count; $barClean.Value = 0
    foreach ($it in $lvClean.Items) { $it.SubItems[1].Text = "—"; $it.SubItems[2].Text = "—"; $it.ForeColor = $C_TEXT }
    $Sync.Done = [hashtable]::Synchronized(@{}); $Sync.Current = -1; $Sync.Shown = @{}
    $cleanSub.Text = (T "جاري الفحص..."); $cleanSub.ForeColor = $C_MUTED
    Start-Bg {
        param($jobs, $sync)
        foreach ($j in $jobs) {
            $sync.Current = $j.Index
            if ($j.Paths[0] -eq "::RECYCLE::") { $size = Get-RecycleSize; $cnt = "-" }
            else { $f = Get-CatFiles $j; $size = ($f | Measure-Object Length -Sum).Sum; $cnt = @($f).Count }
            if ($null -eq $size) { $size = 0 }
            $sync.Done[$j.Index] = @($size, "$cnt")
        }
    } @((Get-CatJobs $false), $Sync) {
        if ($Sync.Current -ge 0 -and -not $Sync.Done.ContainsKey($Sync.Current)) { $lvClean.Items[$Sync.Current].SubItems[2].Text = (T "جاري...") }
        foreach ($k in @($Sync.Done.Keys)) {
            if ($Sync.Shown.ContainsKey($k)) { continue }
            $it = $lvClean.Items[$k]; $size = $Sync.Done[$k][0]
            $it.Tag = $size; $it.SubItems[1].Text = $Sync.Done[$k][1]; $it.SubItems[2].Text = Format-Size $size
            $it.ForeColor = $(if ($size -gt 100MB) { $C_ORANGE } else { $C_TEXT })
            $Sync.Shown[$k] = $true; $barClean.Value = $Sync.Shown.Count
        }
    } {
        $sum = 0; foreach ($it in $lvClean.Items) { if ($it.Checked -and $it.Tag) { $sum += $it.Tag } }
        $cleanSub.Text = (T "ممكن توفر: ") + (Format-Size $sum); $cleanSub.ForeColor = $C_GREEN
        Set-CleanBusy $false
    }
})

$btnClean.Add_Click({
    if ([Windows.Forms.MessageBox]::Show((T "هيتم حذف الملفات في الفئات المختارة. متأكد؟"), (T "تأكيد"), "YesNo", "Warning") -ne "Yes") { return }
    Set-CleanBusy $true; $barClean.Value = 0
    $Sync.Done = [hashtable]::Synchronized(@{}); $Sync.Shown = @{}; $Sync.Freed = 0
    $jobs = Get-CatJobs $true; $barClean.Maximum = [math]::Max(1, $jobs.Count)
    $cleanSub.Text = (T "جاري التنظيف..."); $cleanSub.ForeColor = $C_MUTED
    Start-Bg {
        param($jobs, $sync, $dns)
        foreach ($j in $jobs) {
            if ($j.Paths[0] -eq "::RECYCLE::") { $sync.Freed += Get-RecycleSize; Clear-RecycleBin -Force -ErrorAction SilentlyContinue }
            else { foreach ($f in (Get-CatFiles $j)) { try { Remove-Item -LiteralPath $f.FullName -Force -ErrorAction Stop; $sync.Freed += $f.Length } catch {} } }
            $sync.Done[$j.Index] = $true
        }
        if ($dns) { Clear-DnsClientCache -ErrorAction SilentlyContinue }
    } @($jobs, $Sync, $chkDns.Checked) {
        foreach ($k in @($Sync.Done.Keys)) {
            if ($Sync.Shown.ContainsKey($k)) { continue }
            $it = $lvClean.Items[$k]; $it.SubItems[2].Text = (T "✔ تم"); $it.ForeColor = $C_GREEN
            $Sync.Shown[$k] = $true; $barClean.Value = [math]::Min($barClean.Maximum, $Sync.Shown.Count)
        }
    } {
        $freed = $Sync.Freed
        $s = Get-Stats; $s.TotalFreed = [double]$s.TotalFreed + $freed; $s.Cleans = [int]$s.Cleans + 1; $s.LastClean = (Get-Date -Format "yyyy/MM/dd HH:mm"); Save-Stats $s
        $cleanSub.Text = (T "تم توفير: ") + (Format-Size $freed); $cleanSub.ForeColor = $C_GREEN
        Set-CleanBusy $false; $btnClean.Enabled = $false
        [Windows.Forms.MessageBox]::Show((T "تم التنظيف! وفرت ") + (Format-Size $freed) + (T "`nالملفات المفتوحة حاليًا اتسابت."), "CleanPro PRO") | Out-Null
    }
})

# ========== تسريع الذاكرة ==========
$boost = New-Page "boost"
$boostSub = New-Title $boost (T "تسريع الذاكرة") (T "بيفضّي الذاكرة اللي البرامج حاجزاها ومش بتستخدمها")
$lvProc = New-List $boost 80 380 @(@((T "البرنامج"), 330), @("PID", 90), @((T "الذاكرة"), 140), @("", 100))
$lvProc.CheckBoxes = $true
function Load-Procs {
    $lvProc.Items.Clear()
    Get-Process | Where-Object { $_.WorkingSet64 -gt 50MB } | Sort-Object WorkingSet64 -Descending | Select-Object -First 40 | ForEach-Object {
        $it = New-Object Windows.Forms.ListViewItem($_.ProcessName); [void]$it.SubItems.Add("$($_.Id)"); [void]$it.SubItems.Add((Format-Size $_.WorkingSet64)); [void]$it.SubItems.Add("")
        $it.Tag = $_.Id; [void]$lvProc.Items.Add($it)
    }
}
$btnBoost = New-Btn $boost (T "تسريع الآن") 10 495 $C_GREEN; $btnBoost.Anchor = "Bottom,Left"
$btnKill  = New-Btn $boost (T "✖ إغلاق المحدد") 190 495 $C_RED; $btnKill.Anchor = "Bottom,Left"
$btnRef   = New-Btn $boost (T "↻ تحديث") 370 495 $C_BLUE 120; $btnRef.Anchor = "Bottom,Left"
$btnRef.Add_Click({ Load-Procs })
$btnBoost.Add_Click({
    $form.Cursor = "WaitCursor"
    $before = (Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory * 1KB
    foreach ($p in Get-Process) { try { [void][CP.Native]::EmptyWorkingSet($p.Handle) } catch {} }
    Start-Sleep -Milliseconds 500
    $after = (Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory * 1KB
    $gain = [math]::Max(0, $after - $before)
    $boostSub.Text = (T "تم تفريغ ") + (Format-Size $gain) + (T " من الذاكرة"); $boostSub.ForeColor = $C_GREEN
    Load-Procs; $form.Cursor = "Default"
})
$btnKill.Add_Click({
    $sel = @($lvProc.CheckedItems); if ($sel.Count -eq 0) { return }
    $names = ($sel | ForEach-Object { $_.Text }) -join (T "، ")
    if ([Windows.Forms.MessageBox]::Show(((T "هيتم إغلاق: {0}`nأي شغل مش متسيّف فيهم هيضيع. متأكد؟") -f ($names)), (T "تأكيد"), "YesNo", "Warning") -ne "Yes") { return }
    foreach ($it in $sel) { try { Stop-Process -Id $it.Tag -Force -ErrorAction Stop } catch {} }
    Load-Procs
})

# ========== بدء التشغيل ==========
$startup = New-Page "startup"
[void](New-Title $startup (T "برامج بدء التشغيل") (T "وقّف البرامج اللي بتفتح مع الويندوز عشان الجهاز يقوم أسرع"))
$lvStart = New-List $startup 80 380 @(@((T "البرنامج"), 200), @((T "الأمر"), 330), @((T "المكان"), 90), @((T "الحالة"), 80))
$runKeys = @(@("HKCU:\Software\Microsoft\Windows\CurrentVersion\Run", (T "مستخدم")), @("HKLM:\Software\Microsoft\Windows\CurrentVersion\Run", (T "النظام")), @("HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run", (T "النظام")))
function Get-Backup { if (Test-Path $StartupBackup) { @(Get-Content $StartupBackup -Raw | ConvertFrom-Json) } else { @() } }
function Load-Startup {
    $lvStart.Items.Clear()
    foreach ($rk in $runKeys) {
        if (-not (Test-Path $rk[0])) { continue }
        $props = Get-ItemProperty $rk[0]
        foreach ($p in $props.PSObject.Properties) {
            if ($p.Name -like "PS*") { continue }
            $it = New-Object Windows.Forms.ListViewItem($p.Name); [void]$it.SubItems.Add("$($p.Value)"); [void]$it.SubItems.Add($rk[1]); [void]$it.SubItems.Add((T "مفعّل"))
            $it.Tag = @{ Key = $rk[0]; Name = $p.Name; Value = "$($p.Value)"; Enabled = $true }; $it.ForeColor = $C_GREEN; [void]$lvStart.Items.Add($it)
        }
    }
    foreach ($b in Get-Backup) {
        $it = New-Object Windows.Forms.ListViewItem($b.Name); [void]$it.SubItems.Add($b.Value); [void]$it.SubItems.Add("—"); [void]$it.SubItems.Add((T "متوقف"))
        $it.Tag = @{ Key = $b.Key; Name = $b.Name; Value = $b.Value; Enabled = $false }; $it.ForeColor = $C_MUTED; [void]$lvStart.Items.Add($it)
    }
}
$btnDis = New-Btn $startup (T "⏸ إيقاف") 10 495 $C_RED; $btnDis.Anchor = "Bottom,Left"
$btnEn  = New-Btn $startup (T "▶ تفعيل") 190 495 $C_GREEN; $btnEn.Anchor = "Bottom,Left"
$btnDis.Add_Click({
    foreach ($it in @($lvStart.SelectedItems)) {
        $t = $it.Tag; if (-not $t.Enabled) { continue }
        if ($t.Key -like "HKLM*" -and -not $isAdmin) { [Windows.Forms.MessageBox]::Show((T "البرنامج ده محتاج صلاحيات مسؤول.")) | Out-Null; continue }
        try {
            Remove-ItemProperty -Path $t.Key -Name $t.Name -ErrorAction Stop
            $bk = @(Get-Backup) + [pscustomobject]@{ Key = $t.Key; Name = $t.Name; Value = $t.Value }
            ConvertTo-Json @($bk) | Set-Content $StartupBackup -Encoding UTF8
        } catch { [Windows.Forms.MessageBox]::Show(((T "فشل: {0}") -f ($_))) | Out-Null }
    }
    Load-Startup
})
$btnEn.Add_Click({
    foreach ($it in @($lvStart.SelectedItems)) {
        $t = $it.Tag; if ($t.Enabled) { continue }
        try {
            New-ItemProperty -Path $t.Key -Name $t.Name -Value $t.Value -PropertyType String -Force -ErrorAction Stop | Out-Null
            $bk = @(Get-Backup | Where-Object { -not ($_.Key -eq $t.Key -and $_.Name -eq $t.Name) })
            if ($bk.Count -eq 0) { Remove-Item $StartupBackup -ErrorAction SilentlyContinue } else { ConvertTo-Json @($bk) | Set-Content $StartupBackup -Encoding UTF8 }
        } catch { [Windows.Forms.MessageBox]::Show(((T "فشل: {0}") -f ($_))) | Out-Null }
    }
    Load-Startup
})

# ========== الملفات الكبيرة ==========
$big = New-Page "big"
$bigSub = New-Title $big (T "الملفات الكبيرة") (T "دوّر على أكبر الملفات اللي واخدة مساحة")
$lvBig = New-List $big 80 380 @(@((T "الملف"), 230), @((T "المسار"), 330), @((T "الحجم"), 120))
$lvBig.CheckBoxes = $true
$cmbMin = New-Object Windows.Forms.ComboBox; $cmbMin.DropDownStyle = "DropDownList"; [void]$cmbMin.Items.AddRange(@((T "أكبر من 100 MB"), (T "أكبر من 500 MB"), (T "أكبر من 1 GB"))); $cmbMin.SelectedIndex = 0
$cmbMin.Location = New-Object Drawing.Point(550, 505); $cmbMin.Width = 170; $cmbMin.Anchor = "Bottom,Left"; $big.Controls.Add($cmbMin)
$btnBigScan = New-Btn $big (T "اختار فولدر وفحص") 10 495 $C_BLUE 190; $btnBigScan.Anchor = "Bottom,Left"
$btnBigDel  = New-Btn $big (T "لسلة المحذوفات") 210 495 $C_RED; $btnBigDel.Anchor = "Bottom,Left"
$btnBigOpen = New-Btn $big (T "فتح المكان") 390 495 $C_PANEL 140; $btnBigOpen.Anchor = "Bottom,Left"
$btnBigScan.Add_Click({
    $dlg = New-Object Windows.Forms.FolderBrowserDialog; $dlg.SelectedPath = $env:USERPROFILE
    if ($dlg.ShowDialog() -ne "OK") { return }
    $min = @(100MB, 500MB, 1GB)[$cmbMin.SelectedIndex]
    $lvBig.Items.Clear(); $btnBigScan.Enabled = $false; $btnBigDel.Enabled = $false
    $Sync.BigCount = 0; $Sync.BigPath = $dlg.SelectedPath; $bigSub.ForeColor = $C_MUTED
    Start-Bg {
        param($root, $min, $sync)
        $found = New-Object System.Collections.ArrayList
        Get-ChildItem -LiteralPath $root -Recurse -File -Force -ErrorAction SilentlyContinue | ForEach-Object {
            $sync.BigCount++
            if ($_.Length -ge $min) { [void]$found.Add([pscustomobject]@{ Name = $_.Name; Dir = $_.DirectoryName; Full = $_.FullName; Length = $_.Length }) }
        }
        $found | Sort-Object Length -Descending | Select-Object -First 100
    } @($dlg.SelectedPath, $min, $Sync) {
        $bigSub.Text = (T "جاري البحث في ") + $Sync.BigPath + (T " ... (فحصت ") + $Sync.BigCount + (T " ملف)")
    } {
        param($files)
        $tot = 0
        foreach ($f in $files) {
            $it = New-Object Windows.Forms.ListViewItem($f.Name); [void]$it.SubItems.Add($f.Dir); [void]$it.SubItems.Add((Format-Size $f.Length))
            $it.Tag = $f.Full; [void]$lvBig.Items.Add($it); $tot += $f.Length
        }
        $bigSub.Text = ((T "لقيت {0} ملف بإجمالي ") -f ($(@($files).Count))) + (Format-Size $tot); $bigSub.ForeColor = $C_GREEN
        $btnBigScan.Enabled = $true; $btnBigDel.Enabled = $true
    }
})
$btnBigOpen.Add_Click({ if ($lvBig.SelectedItems.Count) { Start-Process explorer.exe "/select,`"$($lvBig.SelectedItems[0].Tag)`"" } })
$btnBigDel.Add_Click({
    $sel = @($lvBig.CheckedItems); if ($sel.Count -eq 0) { return }
    if ([Windows.Forms.MessageBox]::Show(((T "هيتم نقل {0} ملف لسلة المحذوفات. متأكد؟") -f ($($sel.Count))), (T "تأكيد"), "YesNo", "Warning") -ne "Yes") { return }
    foreach ($it in $sel) {
        try { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($it.Tag, 'OnlyErrorDialogs', 'SendToRecycleBin'); $lvBig.Items.Remove($it) } catch {}
    }
})

# ========== إلغاء تثبيت البرامج (زي Revo) ==========
$uni = New-Page "uninstall"
$uniSub = New-Title $uni (T "إلغاء تثبيت البرامج") (T "علّم على برنامج أو أكتر، وبعد ما يتشالوا هيدوّر على البقايا")
$txtSearch = New-Object Windows.Forms.TextBox; $txtSearch.Location = New-Object Drawing.Point(470, 8); $txtSearch.Width = 234; $txtSearch.Anchor = "Top,Right"
$txtSearch.BackColor = $C_PANEL; $txtSearch.ForeColor = $C_TEXT; $txtSearch.BorderStyle = "FixedSingle"; $uni.Controls.Add($txtSearch)
$lblSearch = New-Object Windows.Forms.Label; $lblSearch.Text = (T "بحث:"); $lblSearch.AutoSize = $true; $lblSearch.ForeColor = $C_MUTED; $lblSearch.Location = New-Object Drawing.Point(430, 11); $lblSearch.Anchor = "Top,Right"; $uni.Controls.Add($lblSearch)
$lvApps = New-List $uni 80 380 @(@((T "البرنامج"), 270), @((T "الناشر"), 180), @((T "الإصدار"), 110), @((T "الحجم"), 100))
$lvApps.CheckBoxes = $true
$AllApps = @()
function Load-Apps {
    $keys = @("HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*", "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*", "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*")
    $seen = @{}
    $script:AllApps = foreach ($k in $keys) {
        Get-ItemProperty $k -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -and $_.UninstallString -and $_.SystemComponent -ne 1 -and -not $_.ParentKeyName } | ForEach-Object {
            if ($seen.ContainsKey($_.DisplayName)) { return }; $seen[$_.DisplayName] = 1
            [pscustomobject]@{ Name = $_.DisplayName; Publisher = "$($_.Publisher)"; Version = "$($_.DisplayVersion)"; Size = [double]("0" + $_.EstimatedSize) * 1KB
                Uninstall = $_.UninstallString; Location = "$($_.InstallLocation)"; Key = $_.PSPath }
        }
    }
    $script:AllApps = @($script:AllApps | Sort-Object Name); Show-Apps
}
function Show-Apps {
    $q = $txtSearch.Text.Trim(); $lvApps.BeginUpdate(); $lvApps.Items.Clear()
    foreach ($a in $AllApps) {
        if ($q -and $a.Name -notlike "*$q*" -and $a.Publisher -notlike "*$q*") { continue }
        $it = New-Object Windows.Forms.ListViewItem($a.Name); [void]$it.SubItems.Add($a.Publisher); [void]$it.SubItems.Add($a.Version)
        [void]$it.SubItems.Add($(if ($a.Size -gt 0) { Format-Size $a.Size } else { "—" })); $it.Tag = $a; [void]$lvApps.Items.Add($it)
    }
    $lvApps.EndUpdate(); $uniSub.Text = ((T "عدد البرامج: {0}") -f ($($lvApps.Items.Count)))
}
$txtSearch.Add_TextChanged({ Show-Apps })
$btnUninst = New-Btn $uni (T "إلغاء التثبيت") 10 495 $C_RED; $btnUninst.Anchor = "Bottom,Left"
$btnLeft   = New-Btn $uni (T "بحث عن بقايا فقط") 190 495 $C_ORANGE; $btnLeft.Anchor = "Bottom,Left"
$btnAppRef = New-Btn $uni (T "تحديث") 370 495 $C_BLUE 120; $btnAppRef.Anchor = "Bottom,Left"
$btnAppRef.Add_Click({ Load-Apps })

$GenericWords = @("microsoft", "windows", "google", "intel", "nvidia", "amd", "update", "runtime", "visual", "driver", "redistributable", "the", "for", "and", "software", "system", "corporation", "inc", "ltd", "x64", "x86", "64-bit", "32-bit", "edition", "tools", "service", "common", "files", "program", "package")
function Get-AppKeywords($app) {
    $words = @(); $clean = ($app.Name -replace '\(.*?\)', '' -replace '[\d\.]+', '' -replace '[^\p{L}\s\-]', ' ').Trim()
    if ($clean.Length -ge 4) { $words += $clean }
    foreach ($w in ($clean -split '\s+')) { if ($w.Length -ge 4 -and $GenericWords -notcontains $w.ToLower()) { $words += $w } }
    return @($words | Select-Object -Unique)
}
function Get-PickedApps { $c = @($lvApps.CheckedItems | ForEach-Object { $_.Tag }); if ($c.Count) { return $c }; return @($lvApps.SelectedItems | ForEach-Object { $_.Tag }) }
function Show-Leftovers($apps) {
    $apps = @($apps); $script:LeftApps = $apps
    $uniSub.Text = (T "بدوّر على البقايا...")
    $jobs = @($apps | ForEach-Object { @{ Name = $_.Name; Loc = $_.Location; Keywords = (Get-AppKeywords $_); Key = $_.Key } })
    Start-Bg {
        param($jobs)
        $res = New-Object System.Collections.ArrayList
        $roots = @($env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:ProgramData, $env:APPDATA, $env:LOCALAPPDATA, "$env:USERPROFILE\Documents") | Where-Object { $_ -and (Test-Path $_) }
        $dirs = foreach ($r in $roots) { Get-ChildItem -LiteralPath $r -Directory -Force -ErrorAction SilentlyContinue }
        $regs = foreach ($hive in @("HKCU:\Software", "HKLM:\Software", "HKLM:\Software\WOW6432Node")) { Get-ChildItem $hive -ErrorAction SilentlyContinue }
        function AddIt($app, $type, $path, $sure) { if (-not ($res.Path -contains $path)) { [void]$res.Add([pscustomobject]@{ App = $app; Type = $type; Path = $path; Sure = $sure }) } }
        foreach ($j in $jobs) {
            $keywords = @($j.Keywords)
            if ($j.Loc -and (Test-Path -LiteralPath $j.Loc)) { AddIt $j.Name (T "فولدر") $j.Loc $true }
            foreach ($d in $dirs) { foreach ($k in $keywords) { if ($d.Name -eq $k -or $d.Name -like "$k*") { AddIt $j.Name (T "فولدر") $d.FullName ($d.Name -eq $keywords[0]); break } } }
            foreach ($sk in $regs) { foreach ($k in $keywords) { if ($sk.PSChildName -eq $k) { AddIt $j.Name (T "ريجستري") ($sk.PSPath -replace '^.*::', '') $false; break } } }
            if ($j.Key -and (Test-Path $j.Key)) { AddIt $j.Name (T "ريجستري") ($j.Key -replace '^.*::', '') $true }
        }
        $res
    } @(, $jobs) $null {
        param($items)
        $apps = $script:LeftApps
        $uniSub.Text = ((T "عدد البرامج: {0}") -f ($($lvApps.Items.Count)))
        $items = @($items | Where-Object { $_ })
        if ($items.Count -eq 0) { [Windows.Forms.MessageBox]::Show((T "مفيش بقايا. نضيف!"), "CleanPro PRO") | Out-Null; Load-Apps; return }
        $dlg = New-Object Windows.Forms.Form; $dlg.Text = (T "البقايا"); $dlg.Size = New-Object Drawing.Size(860, 500); $dlg.StartPosition = "CenterParent"
        $dlg.BackColor = $C_BG; $dlg.ForeColor = $C_TEXT; $dlg.Font = F 10 $false; $dlg.RightToLeft = $RTL; $dlg.RightToLeftLayout = $IsRTL
        $info = New-Object Windows.Forms.Label; $info.Text = (T "علّم اللي عايز تمسحه. الفولدرات بتروح سلة المحذوفات، ومفاتيح الريجستري بيتعملها نسخة احتياطية الأول.")
        $info.ForeColor = $C_MUTED; $info.AutoSize = $true; $info.Location = New-Object Drawing.Point(12, 12); $dlg.Controls.Add($info)
        $lv = New-Object CPUI.ThemedList; Set-ListTheme $lv; $lv.CheckBoxes = $true
        $lv.BackColor = $C_PANEL; $lv.ForeColor = $C_TEXT; $lv.RightToLeftLayout = $IsRTL; $lv.Location = New-Object Drawing.Point(12, 40); $lv.Size = New-Object Drawing.Size(820, 350)
        [void]$lv.Columns.Add((T "البرنامج"), 180); [void]$lv.Columns.Add((T "النوع"), 80); [void]$lv.Columns.Add((T "المسار"), 540)
        foreach ($x in $items) { $it = New-Object Windows.Forms.ListViewItem($x.App); [void]$it.SubItems.Add($x.Type); [void]$it.SubItems.Add($x.Path); $it.Tag = $x; $it.Checked = [bool]$x.Sure; [void]$lv.Items.Add($it) }
        $dlg.Controls.Add($lv)
        $bDel = New-Object CPUI.FlatButton; $bDel.Text = (T "مسح المحدد"); $bDel.Size = New-Object Drawing.Size(160, 40); $bDel.Location = New-Object Drawing.Point(12, 405)
        $bDel.BackColor = $C_RED; $bDel.ForeColor = [Drawing.Color]::White; $dlg.Controls.Add($bDel)
        $bDel.Add_Click({
            $sel = @($lv.CheckedItems); if ($sel.Count -eq 0) { $dlg.Close(); return }
            if ([Windows.Forms.MessageBox]::Show(((T "هيتم مسح {0} عنصر. متأكد؟") -f ($($sel.Count))), (T "تأكيد"), "YesNo", "Warning") -ne "Yes") { return }
            $ok = 0; $bk = Join-Path $DataDir ("registry-backup-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".reg")
            foreach ($it in $sel) {
                $x = $it.Tag
                try {
                    if ($x.Type -eq (T "فولدر")) { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($x.Path, 'OnlyErrorDialogs', 'SendToRecycleBin') }
                    else { $regPath = $x.Path -replace '^HKEY_CURRENT_USER', 'HKCU' -replace '^HKEY_LOCAL_MACHINE', 'HKLM'; $tmp = [IO.Path]::GetTempFileName(); reg export $regPath $tmp /y | Out-Null; Get-Content $tmp | Add-Content $bk; Remove-Item -LiteralPath ("Registry::" + $x.Path) -Recurse -Force -ErrorAction Stop }
                    $ok++; $it.ForeColor = $C_GREEN; $it.Checked = $false
                } catch { $it.ForeColor = $C_RED }
            }
            [Windows.Forms.MessageBox]::Show(((T "اتمسح {0} من {1}. (الأحمر محتاج صلاحيات مسؤول أو مستخدم دلوقتي)") -f ($ok), ($($sel.Count))), "CleanPro PRO") | Out-Null
        })
        [void]$dlg.ShowDialog($form); Load-Apps
    }
}
$btnLeft.Add_Click({ $a = Get-PickedApps; if ($a.Count) { Show-Leftovers $a } })

# إلغاء تثبيت أكتر من برنامج: واحد ورا التاني، وبعدين بحث واحد عن بقاياهم كلهم
function Start-NextUninstall {
    if ($script:UninstQueue.Count -eq 0) { Show-Leftovers $script:UninstDone; return }
    $app = $script:UninstQueue[0]; $script:UninstQueue = @($script:UninstQueue | Select-Object -Skip 1)
    $n = $script:UninstDone.Count + 1
    $uniSub.Text = ((T "({0}/{1}) بيشيل: {2} ... (كمّل في نافذة برنامج الإزالة)") -f ($n), ($($script:UninstTotal)), ($($app.Name)))
    $u = $app.Uninstall
    try {
        if ($u -match '(?i)msiexec.*?(\{[0-9A-F\-]+\})') { $proc = Start-Process msiexec.exe "/x $($Matches[1])" -PassThru }
        elseif ($u -match '^\s*"([^"]+)"\s*(.*)$') { $proc = Start-Process $Matches[1] $Matches[2] -PassThru }
        else { $proc = Start-Process cmd.exe "/c `"$u`"" -PassThru -WindowStyle Hidden }
    } catch { [Windows.Forms.MessageBox]::Show(((T "مقدرتش أشغّل برنامج الإزالة: {0}`n{1}") -f ($($app.Name)), ($_))) | Out-Null; Start-NextUninstall; return }
    $script:UninstDone += $app; $script:UninstProc = $proc
    $tm = New-Object Windows.Forms.Timer; $tm.Interval = 700
    $tm.Add_Tick({ if ($script:UninstProc.HasExited) { $this.Stop(); $this.Dispose(); Start-Sleep -Milliseconds 800; Start-NextUninstall } })
    $tm.Start()
}
$btnUninst.Add_Click({
    $apps = Get-PickedApps; if ($apps.Count -eq 0) { return }
    $names = ($apps | ForEach-Object { "• " + $_.Name }) -join "`n"
    if ([Windows.Forms.MessageBox]::Show(((T "إلغاء تثبيت {0} برنامج؟`n{1}`n`nهيتشالوا واحد ورا التاني، وبعدها هدوّر على البقايا.") -f ($($apps.Count)), ($names)), (T "تأكيد"), "YesNo", "Question") -ne "Yes") { return }
    $script:UninstQueue = $apps; $script:UninstDone = @(); $script:UninstTotal = $apps.Count
    Start-NextUninstall
})

# ========== معلومات الجهاز (زي Speccy) ==========
$specs = New-Page "specs"
$specsSub = New-Title $specs (T "معلومات الجهاز") (T "كل مواصفات جهازك في مكان واحد")
$lvSpecs = New-List $specs 80 380 @(@((T "البند"), 200), @((T "القيمة"), 470))

$btnSpecRef  = New-Btn $specs (T "تحديث") 10 495 $C_BLUE 120; $btnSpecRef.Anchor = "Bottom,Left"
$btnSpecCopy = New-Btn $specs (T "نسخ التقرير") 140 495 $C_PANEL 150; $btnSpecCopy.Anchor = "Bottom,Left"
$btnSpecSave = New-Btn $specs (T "حفظ على سطح المكتب") 300 495 $C_GREEN 190; $btnSpecSave.Anchor = "Bottom,Left"
$SpecRows = @()
function Load-Specs {
    $specsSub.Text = (T "بجمع المعلومات..."); $btnSpecRef.Enabled = $false
    Start-Bg {
        $out = New-Object System.Collections.ArrayList
        function A($g, $k, $v) { if ("$v".Trim()) { [void]$out.Add([pscustomobject]@{ G = $g; K = $k; V = "$v".Trim() }) } }
        function GB($b) { "{0:N1} GB" -f ($b / 1GB) }
        $os = Get-CimInstance Win32_OperatingSystem; $cs = Get-CimInstance Win32_ComputerSystem
        A (T "النظام") (T "نظام التشغيل") "$($os.Caption) ($($os.OSArchitecture))"
        A (T "النظام") (T "الإصدار") "$($os.Version)  Build $($os.BuildNumber)"
        A (T "النظام") (T "اسم الجهاز") $cs.Name
        A (T "النظام") (T "المستخدم") $env:USERNAME
        A (T "النظام") (T "تاريخ تثبيت الويندوز") $os.InstallDate.ToString("yyyy/MM/dd")
        A (T "النظام") (T "الشركة / الموديل") "$($cs.Manufacturer) $($cs.Model)"
        foreach ($c in Get-CimInstance Win32_Processor) {
            A (T "المعالج CPU") (T "الاسم") $c.Name
            A (T "المعالج CPU") (T "الأنوية / الخيوط") ((T "{0} أنوية / {1} خيط") -f ($($c.NumberOfCores)), ($($c.NumberOfLogicalProcessors)))
            A (T "المعالج CPU") (T "السرعة القصوى") ("{0:N2} GHz" -f ($c.MaxClockSpeed / 1000))
            A (T "المعالج CPU") (T "الكاش L2 / L3") ("{0} KB / {1} MB" -f $c.L2CacheSize, [math]::Round($c.L3CacheSize / 1024, 1))
            A (T "المعالج CPU") (T "الاستخدام الحالي") "$($c.LoadPercentage)%"
            A (T "المعالج CPU") (T "السوكيت") $c.SocketDesignation
        }
        try { foreach ($tz in Get-CimInstance -Namespace root/wmi MSAcpi_ThermalZoneTemperature -ErrorAction Stop) { A (T "المعالج CPU") ((T "الحرارة ({0})") -f ($($tz.InstanceName -replace '.*\\',''))) ("{0:N0} °C" -f ($tz.CurrentTemperature / 10 - 273.15)) } } catch {}
        $mods = @(Get-CimInstance Win32_PhysicalMemory)
        A (T "الذاكرة RAM") (T "الإجمالي") ((T "{0}  ({1} شريحة)") -f (GB ($mods | Measure-Object Capacity -Sum).Sum), $mods.Count)
        foreach ($m in $mods) {
            $spd = if ($m.ConfiguredClockSpeed) { $m.ConfiguredClockSpeed } else { $m.Speed }
            A (T "الذاكرة RAM") $m.DeviceLocator ("{0}  {1} MHz  {2} {3}" -f (GB $m.Capacity), $spd, "$($m.Manufacturer)".Trim(), "$($m.PartNumber)".Trim())
        }
        foreach ($g in Get-CimInstance Win32_VideoController) {
            A (T "كارت الشاشة GPU") (T "الاسم") $g.Name
            $vram = $null; try { $vram = (Get-ItemProperty "HKLM:\SYSTEM\ControlSet001\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\0*" -Name "HardwareInformation.qwMemorySize" -ErrorAction Stop | Where-Object { $_.DriverDesc -eq $g.Name } | Select-Object -First 1)."HardwareInformation.qwMemorySize" } catch {}
            if (-not $vram -and $g.AdapterRAM -gt 0) { $vram = [uint32]$g.AdapterRAM }
            if ($vram) { A (T "كارت الشاشة GPU") (T "الذاكرة") (GB $vram) }
            A (T "كارت الشاشة GPU") (T "التعريف") "$($g.DriverVersion)  ($($g.DriverDate.ToString('yyyy/MM/dd')))"
            if ($g.CurrentHorizontalResolution) { A (T "كارت الشاشة GPU") (T "الدقة") "$($g.CurrentHorizontalResolution) x $($g.CurrentVerticalResolution) @ $($g.CurrentRefreshRate) Hz" }
        }
        try {
            foreach ($d in Get-PhysicalDisk -ErrorAction Stop) {
                $t = ""; try { $r = $d | Get-StorageReliabilityCounter -ErrorAction Stop; if ($r.Temperature) { $t = "  |  $($r.Temperature) °C" } } catch {}
                $health = switch ("$($d.HealthStatus)") { "Healthy" { (T "سليم ✔") } "Warning" { (T "تحذير !") } "Unhealthy" { (T "تالف ✖") } default { "$($d.HealthStatus)" } }
                A (T "التخزين") $d.FriendlyName ((T "{0}  {1} {2}  |  الحالة: {3}{4}") -f (GB $d.Size), $d.MediaType, $d.BusType, $health, $t)
            }
        } catch { foreach ($d in Get-CimInstance Win32_DiskDrive) { A (T "التخزين") $d.Model (GB $d.Size) } }
        foreach ($v in Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3") { A (T "التخزين") ((T "البارتيشن {0}") -f ($($v.DeviceID))) ((T "فاضي {0} من {1}  ({2})") -f (GB $v.FreeSpace), (GB $v.Size), $v.FileSystem) }
        $bb = Get-CimInstance Win32_BaseBoard; $bios = Get-CimInstance Win32_BIOS
        A (T "اللوحة الأم") (T "الشركة") $bb.Manufacturer
        A (T "اللوحة الأم") (T "الموديل") $bb.Product
        A (T "اللوحة الأم") "BIOS" "$($bios.Manufacturer) $($bios.SMBIOSBIOSVersion)  ($($bios.ReleaseDate.ToString('yyyy/MM/dd')))"
        foreach ($n in Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object Status -eq "Up") {
            $ip = (Get-NetIPAddress -InterfaceIndex $n.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | Select-Object -First 1).IPAddress
            A (T "الشبكة") $n.Name "$($n.InterfaceDescription)  |  $($n.LinkSpeed)  |  IP: $ip  |  MAC: $($n.MacAddress)"
        }
        foreach ($b in Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue) { A (T "البطارية") $b.Name ((T "شحن {0}%") -f ($($b.EstimatedChargeRemaining))) }
        foreach ($m in Get-CimInstance Win32_DesktopMonitor -ErrorAction SilentlyContinue) { A (T "الشاشة") $m.Name "$($m.ScreenWidth) x $($m.ScreenHeight)" }
        foreach ($a in Get-CimInstance Win32_SoundDevice -ErrorAction SilentlyContinue) { A (T "الصوت") (T "كارت الصوت") $a.Name }
        $out
    } @() $null {
        param($rows)
        $script:SpecRows = @($rows | Where-Object { $_ })
        $lvSpecs.BeginUpdate(); $lvSpecs.Items.Clear(); $g = ""
        foreach ($r in $SpecRows) {
            if ($r.G -ne $g) {
                if ($g) { [void]$lvSpecs.Items.Add((New-Object Windows.Forms.ListViewItem("")))}
                $h = New-Object Windows.Forms.ListViewItem("■  " + $r.G); [void]$h.SubItems.Add(""); $h.ForeColor = $C_GREEN; $h.Font = F 10.5 $true; [void]$lvSpecs.Items.Add($h); $g = $r.G
            }
            $v = $r.V; if ($v -notmatch "\p{IsArabic}") { $v = [string][char]0x202A + $v + [char]0x202C }
            $it = New-Object Windows.Forms.ListViewItem("    " + $r.K); [void]$it.SubItems.Add($v); [void]$lvSpecs.Items.Add($it)
        }
        $lvSpecs.EndUpdate(); $specsSub.Text = (T "تم تحديث المعلومات ") + (Get-Date -Format "HH:mm"); $btnSpecRef.Enabled = $true
    }
}
function Get-SpecReport { $g = ""; $sb = New-Object Text.StringBuilder; foreach ($r in $SpecRows) { if ($r.G -ne $g) { [void]$sb.AppendLine(""); [void]$sb.AppendLine("== $($r.G) =="); $g = $r.G }; [void]$sb.AppendLine("$($r.K): $($r.V)") }; (T "CleanPro PRO - تقرير مواصفات الجهاز`r`n") + $sb.ToString() }
$btnSpecRef.Add_Click({ Load-Specs })
$btnSpecCopy.Add_Click({ [Windows.Forms.Clipboard]::SetText((Get-SpecReport)); $specsSub.Text = (T "اتنسخ التقرير") })
$btnSpecSave.Add_Click({ $f = Join-Path ([Environment]::GetFolderPath("Desktop")) (T "مواصفات-الجهاز.txt"); Get-SpecReport | Set-Content $f -Encoding UTF8; $specsSub.Text = ((T "اتحفظ في: {0}") -f ($f)) })
$SpecsLoaded = $false

# ========== أدوات النظام ==========
$tools = New-Page "tools"
$toolsSub = New-Title $tools (T "أدوات النظام") (T "أدوات ويندوز المفيدة في مكان واحد")
$toolList = @(
    @((T "البحث عن تحديثات للبرنامج"), { Check-Update $true }),
    @((T "تنظيف القرص (Disk Cleanup)"), { Start-Process cleanmgr.exe }),
    @((T "فحص ملفات النظام (SFC)"), { Start-Process cmd.exe "/k sfc /scannow" -Verb RunAs }),
    @((T "إلغاء تجزئة / تحسين الأقراص"), { Start-Process dfrgui.exe }),
    @((T "إلغاء تثبيت البرامج"), { Start-Process "ms-settings:appsfeatures" }),
    @((T "مدير المهام"), { Start-Process taskmgr.exe }),
    @((T "إعادة ضبط الشبكة (DNS)"), { Clear-DnsClientCache; $toolsSub.Text = (T "تم مسح كاش DNS"); $toolsSub.ForeColor = $C_GREEN }),
    @((T "تقرير البطارية"), { $p = "$env:USERPROFILE\Desktop\battery-report.html"; powercfg /batteryreport /output $p | Out-Null; if (Test-Path $p) { Start-Process $p } }),
    @((T "فحص سريع بـ Windows Defender"), { Start-MpScan -ScanType QuickScan -AsJob | Out-Null; $toolsSub.Text = (T "بدأ الفحص في الخلفية"); $toolsSub.ForeColor = $C_GREEN })
)
$i = 0
foreach ($t in $toolList) {
    $x = 10 + ($i % 2) * 360; $yy = 85 + [math]::Floor($i / 2) * 64
    $b = New-Btn $tools $t[0] $x $yy $C_PANEL 345; $b.TextAlign = $(if ($IsRTL) { "MiddleRight" } else { "MiddleLeft" }); $b.Font = F 10.5 $false
    $b.Tag = $t[1]; $b.Add_Click({ try { & $this.Tag } catch { [Windows.Forms.MessageBox]::Show("$_") | Out-Null } }); $i++
}

# ---------- تشغيل ----------
# ========== الإعدادات ==========
$setp = New-Page "settings"
$setSub = New-Title $setp (T "الإعدادات") (T "اللغة والشكل والتحديثات")
function New-SetLabel($text, $y) { $l = New-Object Windows.Forms.Label; $l.Text = $text; $l.AutoSize = $true; $l.Font = F 11 $true; $l.Location = New-Object Drawing.Point(12, $y); $setp.Controls.Add($l) }
New-SetLabel (T "اللغة / Language") 95
$cmbLang = New-Object Windows.Forms.ComboBox; $cmbLang.DropDownStyle = "DropDownList"; $cmbLang.Width = 260; $cmbLang.Location = New-Object Drawing.Point(12, 125)
[void]$cmbLang.Items.AddRange(@((T "العربية"), "English")); $cmbLang.SelectedIndex = $(if ($Lang -eq "en") { 1 } else { 0 }); $setp.Controls.Add($cmbLang)
New-SetLabel (T "الثيم") 175
$cmbTheme = New-Object Windows.Forms.ComboBox; $cmbTheme.DropDownStyle = "DropDownList"; $cmbTheme.Width = 260; $cmbTheme.Location = New-Object Drawing.Point(12, 205)
$themeKeys = @($Themes.Keys); foreach ($k in $themeKeys) { [void]$cmbTheme.Items.Add((T $Themes[$k].Name)) }; $cmbTheme.SelectedIndex = [array]::IndexOf($themeKeys, $Settings.Theme); $setp.Controls.Add($cmbTheme)
# معاينة ألوان الثيم
$preview = New-Object Windows.Forms.Panel; $preview.Size = New-Object Drawing.Size(260, 36); $preview.Location = New-Object Drawing.Point(12, 240); $setp.Controls.Add($preview)
function Show-ThemePreview {
    $preview.Controls.Clear(); $th = $Themes[$themeKeys[$cmbTheme.SelectedIndex]]; $i = 0
    foreach ($c in @($th.SIDE, $th.BG, $th.PANEL, $th.ACCENT, $th.TEXT)) { $sw = New-Object Windows.Forms.Panel; $sw.BackColor = RGB $c; $sw.Size = New-Object Drawing.Size(48, 32); $sw.Location = New-Object Drawing.Point(($i * 52), 2); $sw.BorderStyle = "FixedSingle"; $preview.Controls.Add($sw); $i++ }
}
$cmbTheme.Add_SelectedIndexChanged({ Show-ThemePreview }); Show-ThemePreview
New-SetLabel (T "التحديثات") 300
$chkAuto = New-Object Windows.Forms.CheckBox; $chkAuto.Text = (T "دوّر على تحديثات أول ما البرنامج يفتح"); $chkAuto.AutoSize = $true; $chkAuto.Checked = [bool]$Settings.AutoUpdate
$chkAuto.Location = New-Object Drawing.Point(12, 330); $setp.Controls.Add($chkAuto)
$lblVer = New-Object Windows.Forms.Label; $lblVer.Text = ((T "الإصدار الحالي: v{0}") -f ($AppVersion)); $lblVer.ForeColor = $C_MUTED; $lblVer.AutoSize = $true; $lblVer.Location = New-Object Drawing.Point(14, 360); $setp.Controls.Add($lblVer)
$btnSetUpd = New-Btn $setp (T "البحث عن تحديثات") 12 390 $C_BLUE 200; $btnSetUpd.Add_Click({ Check-Update $true })
$btnSetSave = New-Btn $setp (T "حفظ") 10 495 $C_GREEN; $btnSetSave.Anchor = "Bottom,Left"
$btnSetSave.Add_Click({
    $newLang = @("ar", "en")[$cmbLang.SelectedIndex]; $newTheme = $themeKeys[$cmbTheme.SelectedIndex]
    $needRestart = ($newLang -ne $Settings.Lang) -or ($newTheme -ne $Settings.Theme)
    $Settings.Lang = $newLang; $Settings.Theme = $newTheme; $Settings.AutoUpdate = $chkAuto.Checked; Save-Settings
    if (-not $needRestart) { $setSub.Text = (T "اتحفظت الإعدادات"); $setSub.ForeColor = $C_GREEN; return }
    if ([Windows.Forms.MessageBox]::Show((T "لازم البرنامج يعيد التشغيل عشان التغيير يظهر. أعيد تشغيله دلوقتي؟"), "CleanPro PRO", "YesNo", "Question") -ne "Yes") { return }
    if ($AppPath -like "*powershell*.exe") { Start-Process $AppPath "-NoProfile -ExecutionPolicy Bypass -STA -File `"$ScriptPath`"" -WindowStyle Hidden } else { Start-Process $AppPath }
    $form.Close()
})
# ========== التحديث ==========
$btnUpd = New-Object CPUI.FlatButton; $btnUpd.Visible = $false; $btnUpd.Radius = 8
$btnUpd.BackColor = $C_BLUE; $btnUpd.ForeColor = [Drawing.Color]::White; $btnUpd.Font = F 9 $true; $btnUpd.Size = New-Object Drawing.Size(196, 28)
$btnUpd.Location = New-Object Drawing.Point(17, 66); $btnUpd.Cursor = "Hand"; $side.Controls.Add($btnUpd)
$Update = $null

function Get-Sha256($path) {
    $sha = [Security.Cryptography.SHA256]::Create(); $fs = [IO.File]::OpenRead($path)
    try { return ([BitConverter]::ToString($sha.ComputeHash($fs)) -replace "-", "") } finally { $fs.Dispose(); $sha.Dispose() }
}
function Test-UpdateConfigured { return ($UpdateUrl -and $UpdateUrl -notlike "__*") }
function Check-Update($manual) {
    if (-not (Test-UpdateConfigured)) { if ($manual) { [Windows.Forms.MessageBox]::Show((T "التحديث التلقائي لسه متضبطلوش رابط."), "CleanPro PRO") | Out-Null }; return }
    $script:UpdManual = $manual
    Start-Bg {
        param($url)
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        try { Invoke-RestMethod -Uri $url -TimeoutSec 10 -Headers @{ "Cache-Control" = "no-cache" } } catch { [pscustomobject]@{ Error = "$_" } }
    } @($UpdateUrl) $null {
        param($r)
        $m = @($r)[0]
        if (-not $m -or $m.Error -or -not $m.version) { if ($script:UpdManual) { [Windows.Forms.MessageBox]::Show(((T "مقدرتش أوصل لسيرفر التحديثات.`n{0}") -f ($($m.Error))), "CleanPro PRO") | Out-Null }; return }
        if ([version]$m.version -gt [version]$AppVersion) {
            $script:Update = $m; $btnUpd.Text = ((T "تحديث متاح: v{0}") -f ($($m.version))); $btnUpd.Visible = $true
            if ($script:UpdManual) { $btnUpd.PerformClick() }
        } elseif ($script:UpdManual) { [Windows.Forms.MessageBox]::Show(((T "إنت على آخر إصدار (v{0}).") -f ($AppVersion)), "CleanPro PRO") | Out-Null }
    }
}

$btnUpd.Add_Click({
    $m = $script:Update; if (-not $m) { return }
    $notes = if ($m.notes) { (T "`n`nالجديد:`n") + (@($m.notes) -join "`n") } else { "" }
    if ([Windows.Forms.MessageBox]::Show(((T "فيه إصدار جديد v{0} (إنت على v{1}).{2}`n`nتنزّله وتثبّته دلوقتي؟") -f ($($m.version)), ($AppVersion), ($notes)), (T "تحديث CleanPro PRO"), "YesNo", "Information") -ne "Yes") { return }
    # متثبت ولا Portable؟
    $reg = Get-ItemProperty "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\CleanProPRO" -ErrorAction SilentlyContinue
    $installed = $reg -and $reg.InstallLocation -and ((Resolve-Path $reg.InstallLocation -ErrorAction SilentlyContinue).Path -eq (Resolve-Path $AppDir).Path)
    if (-not $installed -and $AppPath -like "*powershell*.exe") { $installed = $true }  # تشغيل من السكريبت: منبدّلش powershell.exe أبدًا
    if ($installed) { $dl = $m.setup; $sha = $m.setupSha256; $name = "CleanPro-PRO-Setup-$($m.version).exe" } else { $dl = $m.exe; $sha = $m.exeSha256; $name = "CleanPro-PRO-$($m.version).exe" }
    $script:UpdTarget = Join-Path $env:TEMP $name; $script:UpdInstalled = $installed; $script:UpdSha = $sha
    $btnUpd.Enabled = $false; $btnUpd.Text = (T "بينزّل التحديث...")
    Start-Bg {
        param($url, $out)
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        try { Invoke-WebRequest -Uri $url -OutFile $out -UseBasicParsing -TimeoutSec 120; "ok" } catch { "$_" }
    } @($dl, $script:UpdTarget) $null {
        param($r)
        $res = "$(@($r)[0])"
        $fail = { param($msg) Remove-Item $script:UpdTarget -ErrorAction SilentlyContinue; $btnUpd.Enabled = $true; $btnUpd.Text = ((T "تحديث متاح: v{0}") -f ($($script:Update.version))); [Windows.Forms.MessageBox]::Show($msg, "CleanPro PRO", "OK", "Error") | Out-Null }
        if ($res -ne "ok") { & $fail ((T "فشل التنزيل:`n{0}") -f ($res)); return }
        $hash = Get-Sha256 $script:UpdTarget
        if (-not $script:UpdSha -or $hash -ne $script:UpdSha.ToUpper()) { & $fail (T "الملف اللي نزل مش مطابق (SHA256 غلط)، فمش هثبّته."); return }
        if ($script:UpdInstalled) {
            Start-Process $script:UpdTarget "-silent -run"
        } else {
            # Portable: نستنى البرنامج يقفل، نبدّل الملف، ونشغّله تاني
            $me = $AppPath; $bat = Join-Path $env:TEMP "cleanpro-update.cmd"
            "@echo off`r`n:w`r`ntimeout /t 1 /nobreak >nul`r`ncopy /y `"$($script:UpdTarget)`" `"$me`" >nul || goto w`r`ndel `"$($script:UpdTarget)`"`r`nstart `"`" `"$me`"`r`ndel `"%~f0`"" | Set-Content $bat -Encoding Default
            Start-Process cmd.exe "/c `"$bat`"" -WindowStyle Hidden
        }
        $form.Close()
    }
})
$form.Add_Shown({ [CPUI.Gfx]::DarkTitleBar($form.Handle, ($Settings.Theme -ne "light")); Load-Procs; Load-Startup; Load-Apps; Show-Page "home"; if ($Settings.AutoUpdate) { Check-Update $false } })
[void]$form.ShowDialog()