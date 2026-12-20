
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