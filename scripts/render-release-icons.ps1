[CmdletBinding()]
param([string]$PreviewPath)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$master = Join-Path $root 'shared/branding/privatedocs-icon-master.png'
if ((Get-FileHash -LiteralPath $master -Algorithm SHA256).Hash -ne '52FD5E40B179C9F4BAEDEDC8BA085A7006BC443BA42F881256AFE7606A657DDE') {
    throw 'The approved icon master hash does not match.'
}
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing.dll -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;

public static class IconRaster
{
    static bool NearSymbol(Color pixel, int x, int y)
    {
        if (x < 255 || x > 1020 || y < 216 || y > 1054) return false;
        bool blue = pixel.R < 180 && pixel.B - pixel.R > 23;
        bool gold = pixel.R >= 180 && pixel.R - pixel.B >= 41 && pixel.R - pixel.G >= 12;
        bool cream = pixel.R >= 246 && pixel.R - pixel.B >= 14 && pixel.R - pixel.G >= 4 &&
            ((x > 680 && y < 470) || (x >= 690 && y > 654));
        return blue || gold || cream;
    }

    static bool[] ForegroundMask(Bitmap master)
    {
        int size = master.Width;
        bool[] candidates = new bool[size * size];
        for (int y = 216; y <= 1054; y++)
            for (int x = 255; x <= 1020; x++)
                candidates[y * size + x] = NearSymbol(master.GetPixel(x, y), x, y);

        // Follow the document component. Then fill its interior cream details without
        // treating cream outside the silhouette as transparent foreground.
        bool[] foreground = Flood(candidates, size, 450 * size + 450, true);
        bool[] exterior = Flood(foreground, size, 0, false);
        for (int index = 0; index < foreground.Length; index++)
            foreground[index] = !exterior[index];
        return foreground;
    }

    static bool[] Flood(bool[] pixels, int size, int seed, bool value)
    {
        if (pixels[seed] != value) throw new InvalidDataException("Unexpected icon matte seed.");
        bool[] reached = new bool[pixels.Length];
        Queue<int> pending = new Queue<int>();
        reached[seed] = true;
        pending.Enqueue(seed);
        while (pending.Count > 0)
        {
            int current = pending.Dequeue();
            int x = current % size;
            int y = current / size;
            if (x > 0) Visit(current - 1, value, pixels, reached, pending);
            if (x < size - 1) Visit(current + 1, value, pixels, reached, pending);
            if (y > 0) Visit(current - size, value, pixels, reached, pending);
            if (y < size - 1) Visit(current + size, value, pixels, reached, pending);
        }
        return reached;
    }

    static void Visit(int index, bool value, bool[] pixels, bool[] reached, Queue<int> pending)
    {
        if (reached[index] || pixels[index] != value) return;
        reached[index] = true;
        pending.Enqueue(index);
    }

    static Bitmap Foreground(Bitmap master, bool[] mask, bool monochrome)
    {
        Bitmap layer = new Bitmap(master.Width, master.Height, PixelFormat.Format32bppArgb);
        for (int y = 216; y <= 1054; y++)
        {
            for (int x = 255; x <= 1020; x++)
            {
                if (!mask[y * master.Width + x]) continue;
                Color color = master.GetPixel(x, y);
                if (!monochrome) layer.SetPixel(x, y, color);
                // Use negative space for the folded corner, document lines and checkmark.
                else if (color.R < 187 || color.R - color.B >= 38)
                    layer.SetPixel(x, y, Color.White);
            }
        }
        return layer;
    }

    static Color SampleCorner(Bitmap master, bool right, bool bottom)
    {
        int red = 0, green = 0, blue = 0;
        int edge = master.Width - 1;
        for (int y = 0; y < 16; y++)
            for (int x = 0; x < 16; x++)
            {
                Color sample = master.GetPixel(right ? edge - x : x, bottom ? edge - y : y);
                red += sample.R; green += sample.G; blue += sample.B;
            }
        return Color.FromArgb(red / 256, green / 256, blue / 256);
    }

    static int Blend(int tl, int tr, int bl, int br, double x, double y)
    {
        return (int)Math.Round((1 - y) * ((1 - x) * tl + x * tr) + y * ((1 - x) * bl + x * br));
    }

    static Bitmap Background(Bitmap master, int size)
    {
        Color tl = SampleCorner(master, false, false);
        Color tr = SampleCorner(master, true, false);
        Color bl = SampleCorner(master, false, true);
        Color br = SampleCorner(master, true, true);
        Bitmap background = new Bitmap(size, size, PixelFormat.Format24bppRgb);
        for (int y = 0; y < size; y++)
            for (int x = 0; x < size; x++)
            {
                double u = x / (double)(size - 1);
                double v = y / (double)(size - 1);
                background.SetPixel(x, y, Color.FromArgb(
                    Blend(tl.R, tr.R, bl.R, br.R, u, v),
                    Blend(tl.G, tr.G, bl.G, br.G, u, v),
                    Blend(tl.B, tr.B, bl.B, br.B, u, v)));
            }
        return background;
    }

    static void Draw(Graphics canvas, Bitmap image, RectangleF destination)
    {
        canvas.InterpolationMode = InterpolationMode.HighQualityBicubic;
        canvas.PixelOffsetMode = PixelOffsetMode.HighQuality;
        using (ImageAttributes edges = new ImageAttributes())
        {
            edges.SetWrapMode(WrapMode.TileFlipXY);
            canvas.DrawImage(image, Rectangle.Round(destination), 0, 0,
                image.Width, image.Height, GraphicsUnit.Pixel, edges);
        }
    }

    static Bitmap Scale(Bitmap image, int size, bool alpha, float extent)
    {
        Bitmap result = new Bitmap(size, size, alpha ? PixelFormat.Format32bppArgb : PixelFormat.Format24bppRgb);
        using (Graphics canvas = Graphics.FromImage(result))
        {
            canvas.Clear(alpha ? Color.Transparent : Color.White);
            canvas.CompositingMode = CompositingMode.SourceCopy;
            float inset = (size - extent) / 2;
            Draw(canvas, image, new RectangleF(inset, inset, extent, extent));
        }
        return result;
    }

    static Bitmap Composite(Bitmap background, Bitmap foreground)
    {
        Bitmap flat = new Bitmap(background.Width, background.Height, PixelFormat.Format24bppRgb);
        using (Graphics canvas = Graphics.FromImage(flat))
        {
            canvas.DrawImageUnscaled(background, 0, 0);
            canvas.DrawImageUnscaled(foreground, 0, 0);
        }
        return flat;
    }

    static void Save(Bitmap bitmap, string root, string relative)
    {
        string path = Path.Combine(root, relative);
        Directory.CreateDirectory(Path.GetDirectoryName(path));
        bitmap.Save(path, ImageFormat.Png);
    }

    static void SaveFlat(Bitmap source, int size, bool alpha, string root, string path)
    {
        using (Bitmap image = Scale(source, size, alpha, size))
            Save(image, root, path);
    }

    static void Panel(Graphics canvas, Bitmap flat, int left, int top, bool circle)
    {
        const int size = 192;
        GraphicsState state = canvas.Save();
        using (GraphicsPath path = new GraphicsPath())
        {
            Rectangle area = new Rectangle(left, top, size, size);
            if (circle) path.AddEllipse(area);
            else
            {
                const int corner = 84;
                path.AddArc(left, top, corner, corner, 180, 90);
                path.AddArc(left + size - corner, top, corner, corner, 270, 90);
                path.AddArc(left + size - corner, top + size - corner, corner, corner, 0, 90);
                path.AddArc(left, top + size - corner, corner, corner, 90, 90);
                path.CloseFigure();
            }
            canvas.SetClip(path);
            Draw(canvas, flat, area);
        }
        canvas.Restore(state);
        using (Bitmap small = Scale(flat, 32, false, 32))
        {
            canvas.DrawImageUnscaled(small, left + 73, top + 205);
        }
    }

    public static void Generate(string masterPath, string root, string previewPath)
    {
        const string android = "apps/android/app/src/main/res/";
        const string harmony = "apps/harmonyos/AppScope/resources/base/media/";
        const string launch = "apps/harmonyos/entry/src/main/resources/base/media/";
        const string ios = "apps/ios/PrivateDocs/Assets.xcassets/AppIcon.appiconset/";
        const string store = "shared/branding/store/";
        using (Bitmap master = new Bitmap(masterPath))
        {
            if (master.Width != 1254 || master.Height != 1254) throw new InvalidDataException("Incorrect master dimensions.");
            bool[] mask = ForegroundMask(master);
            using (Bitmap foreground = Foreground(master, mask, false))
            using (Bitmap monochrome = Foreground(master, mask, true))
            using (Bitmap androidBg = Background(master, 432))
            using (Bitmap androidFg = Scale(foreground, 432, true, 328))
            using (Bitmap androidMono = Scale(monochrome, 432, true, 328))
            using (Bitmap harmonyBg = Background(master, 1024))
            using (Bitmap harmonyFg = Scale(foreground, 1024, true, 1024))
            {
                Save(androidBg, root, android + "drawable-nodpi/ic_launcher_background.png");
                Save(androidFg, root, android + "drawable-nodpi/ic_launcher_foreground.png");
                Save(androidMono, root, android + "drawable-nodpi/ic_launcher_monochrome.png");
                string[] densities = { "mdpi", "hdpi", "xhdpi", "xxhdpi", "xxxhdpi" };
                int[] sizes = { 48, 72, 96, 144, 192 };
                for (int i = 0; i < sizes.Length; i++)
                    SaveFlat(master, sizes[i], false, root, android + "mipmap-" + densities[i] + "/ic_launcher.png");
                Save(harmonyBg, root, harmony + "launcher_background.png");
                Save(harmonyFg, root, harmony + "launcher_foreground.png");
                SaveFlat(master, 216, false, root, launch + "app_icon.png");
                SaveFlat(master, 1024, false, root, ios + "AppIcon.png");
                SaveFlat(master, 512, true, root, store + "google-play-512.png");
                using (Bitmap harmonyFull = Composite(harmonyBg, harmonyFg))
                using (Bitmap adaptiveFull = Composite(androidBg, androidFg))
                {
                    SaveFlat(harmonyFull, 216, false, root, store + "appgallery-216.png");
                    if (String.IsNullOrWhiteSpace(previewPath)) return;
                    using (Bitmap adaptiveViewport = adaptiveFull.Clone(new Rectangle(72, 72, 288, 288), PixelFormat.Format24bppRgb))
                    using (Bitmap preview = new Bitmap(680, 300, PixelFormat.Format24bppRgb))
                    using (Graphics canvas = Graphics.FromImage(preview))
                    using (Font label = new Font("Segoe UI", 11))
                    using (Brush ink = new SolidBrush(Color.FromArgb(34, 46, 61)))
                    {
                        canvas.Clear(Color.FromArgb(246, 248, 251));
                        canvas.DrawString("Android adaptive", label, ink, 24, 12);
                        canvas.DrawString("HarmonyOS layered", label, ink, 244, 12);
                        canvas.DrawString("iOS AppIcon", label, ink, 464, 12);
                        Panel(canvas, adaptiveViewport, 24, 44, true);
                        Panel(canvas, harmonyFull, 244, 44, false);
                        Panel(canvas, master, 464, 44, false);
                        Save(preview, root, previewPath);
                    }
                }
            }
        }
    }
}
'@
[IconRaster]::Generate($master, $root, $PreviewPath)
