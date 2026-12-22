# Precision edge flood-fill + all annotated enclosed-pocket removals
# + ground-line cleanup + crisp Unsharp Mask edge sharpening.

param(
    [string]$InputPath = "C:\Users\CThanhDev\.gemini\antigravity\brain\7b03035b-1707-407b-aa19-7f2db6b1f101\.user_uploaded\media_1797909595040_691399f7.jpg",
    [string]$OutPng    = "assets\witch_character_clean.png",
    [string]$OutSvg    = "assets\witch_character_clean.svg",
    [int]$TargetHeight = 897
)

$ErrorActionPreference = "Stop"

Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class PrecisionBgRemover {
    public static void Process(string srcPath, string dstPath, int targetHeight) {
        using (var orig = new Bitmap(srcPath)) {
            int w = (int)Math.Round(orig.Width * (targetHeight / (double)orig.Height));
            int h = targetHeight;

            using (var bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb)) {
                using (var g = Graphics.FromImage(bmp)) {
                    g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                    g.SmoothingMode = SmoothingMode.HighQuality;
                    g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                    g.DrawImage(orig, 0, 0, w, h);
                }

                var rect = new Rectangle(0, 0, w, h);
                var data = bmp.LockBits(rect, ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
                int bytes = Math.Abs(data.Stride) * h;
                byte[] src = new byte[bytes];
                Marshal.Copy(data.Scan0, src, 0, bytes);
                int stride = data.Stride;

                bool[] isBg = new bool[w * h];
                var q = new Queue<int>();

                // Tight exterior threshold: keeps faint outlines (staff tip & hand) 100% solid.
                Func<int, int, bool> isBgWhite = (x, y) => {
                    int idx = y * stride + x * 4;
                    int b = src[idx], gr = src[idx + 1], r = src[idx + 2];
                    int minC = Math.Min(r, Math.Min(gr, b));
                    int maxC = Math.Max(r, Math.Max(gr, b));
                    return minC >= 244 && (maxC - minC) <= 12;
                };

                // Slightly softer threshold for bounded enclosed background pockets
                Func<int, int, bool> isPocketWhite = (x, y) => {
                    int idx = y * stride + x * 4;
                    int b = src[idx], gr = src[idx + 1], r = src[idx + 2];
                    int minC = Math.Min(r, Math.Min(gr, b));
                    int maxC = Math.Max(r, Math.Max(gr, b));
                    return minC >= 234 && (maxC - minC) <= 18;
                };

                // 1. Seed all 4 outer edges (4-connected BFS)
                for (int x = 0; x < w; x++) {
                    if (!isBg[x] && isBgWhite(x, 0)) { isBg[x] = true; q.Enqueue(x); }
                    int bi = (h - 1) * w + x;
                    if (!isBg[bi] && isBgWhite(x, h - 1)) { isBg[bi] = true; q.Enqueue(bi); }
                }
                for (int y = 0; y < h; y++) {
                    int li = y * w;
                    if (!isBg[li] && isBgWhite(0, y)) { isBg[li] = true; q.Enqueue(li); }
                    int ri = y * w + (w - 1);
                    if (!isBg[ri] && isBgWhite(w - 1, y)) { isBg[ri] = true; q.Enqueue(ri); }
                }

                int[] dx = { -1, 1, 0, 0 };
                int[] dy = { 0, 0, -1, 1 };
                while (q.Count > 0) {
                    int p = q.Dequeue();
                    int px = p % w, py = p / w;
                    for (int k = 0; k < 4; k++) {
                        int nx = px + dx[k], ny = py + dy[k];
                        if (nx >= 0 && nx < w && ny >= 0 && ny < h) {
                            int np = ny * w + nx;
                            if (!isBg[np] && isBgWhite(nx, ny)) {
                                isBg[np] = true;
                                q.Enqueue(np);
                            }
                        }
                    }
                }

                // 2. Remove all verified enclosed exterior background pockets (bounded boxes):
                int[,] pockets = {
                    // {seedX, seedY, minX, minY, maxX, maxY}
                    { 160, 369, 108, 355, 180, 475 }, // left of braid / black ribbon / coat
                    { 194, 396, 170, 388, 222, 442 }, // between braid & coat/ribbon
                    { 254, 614, 200, 602, 268, 696 }, // big triangle between staff & leg
                    { 123, 505, 105, 498, 134, 532 }, // left coat hem / skirt gap
                    {  88, 506,  65, 490, 104, 528 }, // Image 6: far-left coat tip wedge
                    { 106, 472,  90, 466, 114, 484 }, // Image 6: tiny upper coat hem wedge
                    { 467, 548, 458, 542, 488, 570 }, // lower-right ribbon loop
                    { 465, 563, 456, 558, 476, 576 }, // lower-right ribbon notch
                    { 165, 300, 158, 294, 176, 318 }, // hair strand loop left of braid
                    { 389, 281, 376, 268, 412, 298 }, // Image 1/4: upper-right bow loop 1
                    { 392, 303, 376, 294, 404, 336 }  // Image 1/4: upper-right bow loop 2
                };
                for (int pi = 0; pi < pockets.GetLength(0); pi++) {
                    int sx = pockets[pi, 0], sy = pockets[pi, 1];
                    int x0 = pockets[pi, 2], y0 = pockets[pi, 3];
                    int x1 = pockets[pi, 4], y1 = pockets[pi, 5];
                    int sp = sy * w + sx;
                    if (isBg[sp] || !isPocketWhite(sx, sy)) continue;
                    var pq = new Queue<int>();
                    isBg[sp] = true;
                    pq.Enqueue(sp);
                    while (pq.Count > 0) {
                        int p = pq.Dequeue();
                        int px = p % w, py = p / w;
                        for (int k = 0; k < 4; k++) {
                            int nx = px + dx[k], ny = py + dy[k];
                            if (nx >= x0 && nx <= x1 && ny >= y0 && ny <= y1) {
                                int np = ny * w + nx;
                                if (!isBg[np] && isPocketWhite(nx, ny)) {
                                    isBg[np] = true;
                                    pq.Enqueue(np);
                                }
                            }
                        }
                    }
                }

                // 2b. Remove ALL tiny remaining pure-white background specks inside the upper-right bow & left coat hem boxes
                int[,] cleanupBoxes = {
                    { 376, 266, 416, 340 }, // Image 1/4: upper-right black bow loops
                    {  68, 470, 114, 526 }  // Image 6: left coat hem corner
                };
                for (int bi = 0; bi < cleanupBoxes.GetLength(0); bi++) {
                    for (int y = cleanupBoxes[bi, 1]; y <= cleanupBoxes[bi, 3]; y++) {
                        for (int x = cleanupBoxes[bi, 0]; x <= cleanupBoxes[bi, 2]; x++) {
                            int p = y * w + x;
                            if (isBg[p]) continue;
                            int idx = y * stride + x * 4;
                            int b = src[idx], gr = src[idx + 1], r = src[idx + 2];
                            int minC = Math.Min(r, Math.Min(gr, b));
                            int maxC = Math.Max(r, Math.Max(gr, b));
                            if (minC >= 242 && (maxC - minC) <= 12) isBg[p] = true;
                        }
                    }
                }

                // 3. Image 0 & 7: Remove ALL ground shadow streaks cleanly below boot soles (keep soles intact!)
                for (int y = 818; y < h; y++) {
                    for (int x = 0; x < w; x++) {
                        int p = y * w + x;
                        if (isBg[p]) continue;
                        if (y >= 829 || x < 185 || x > 348) {
                            isBg[p] = true;
                        }
                    }
                }

                // 3b. Despeckle: remove tiny isolated floating dust pixels (area <= 14) far from main body
                bool[] seenComp = new bool[w * h];
                for (int y = 0; y < h; y++) {
                    for (int x = 0; x < w; x++) {
                        int start = y * w + x;
                        if (isBg[start] || seenComp[start]) continue;
                        var comp = new List<int>();
                        var cq = new Queue<int>();
                        seenComp[start] = true;
                        cq.Enqueue(start);
                        while (cq.Count > 0) {
                            int p = cq.Dequeue();
                            comp.Add(p);
                            int px = p % w, py = p / w;
                            for (int k = 0; k < 4; k++) {
                                int nx = px + dx[k], ny = py + dy[k];
                                if (nx >= 0 && nx < w && ny >= 0 && ny < h) {
                                    int np = ny * w + nx;
                                    if (!isBg[np] && !seenComp[np]) {
                                        seenComp[np] = true;
                                        cq.Enqueue(np);
                                    }
                                }
                            }
                        }
                        if (comp.Count <= 14) {
                            foreach (int cp in comp) isBg[cp] = true;
                        }
                    }
                }

                // 4. Image 2: Keep staff-tip curved base, white cloth & left hand 100% solid opaque
                Func<int, int, bool> isProtected = (x, y) => {
                    bool inStaffTip = (x >= 415 && x <= 592 && y >= 195 && y <= 355);
                    bool inLeftHand = (x >= 80 && x <= 145 && y >= 315 && y <= 380);
                    return inStaffTip || inLeftHand;
                };

                // 5. Build sharpened RGB buffer (crisp Unsharp Mask: amount = 0.72)
                byte[] outBuf = new byte[bytes];
                Array.Copy(src, outBuf, bytes);
                double amount = 0.72;

                for (int y = 1; y < h - 1; y++) {
                    for (int x = 1; x < w - 1; x++) {
                        int p = y * w + x;
                        int idx = y * stride + x * 4;
                        if (isBg[p]) {
                            outBuf[idx + 3] = 0;
                            continue;
                        }

                        // Subtle 3x3 unsharp mask for razor-sharp linework
                        for (int c = 0; c < 3; c++) {
                            double center = src[idx + c];
                            double blur = (
                                src[(y - 1) * stride + (x - 1) * 4 + c] + src[(y - 1) * stride + x * 4 + c] * 2 + src[(y - 1) * stride + (x + 1) * 4 + c] +
                                src[y * stride + (x - 1) * 4 + c] * 2       + center * 4                            + src[y * stride + (x + 1) * 4 + c] * 2 +
                                src[(y + 1) * stride + (x - 1) * 4 + c] + src[(y + 1) * stride + x * 4 + c] * 2 + src[(y + 1) * stride + (x + 1) * 4 + c]
                            ) / 16.0;
                            double sharp = center + amount * (center - blur);
                            outBuf[idx + c] = (byte)Math.Max(0, Math.Min(255, Math.Round(sharp)));
                        }

                        // Crisp outer edge: only trim very bright near-white fringe pixels outside protected zones
                        if (!isProtected(x, y)) {
                            bool adjBg = false;
                            for (int k = 0; k < 4; k++) {
                                int nx = x + dx[k], ny = y + dy[k];
                                if (nx >= 0 && nx < w && ny >= 0 && ny < h && isBg[ny * w + nx]) {
                                    adjBg = true; break;
                                }
                            }
                            if (adjBg) {
                                int b = src[idx], gr = src[idx + 1], r = src[idx + 2];
                                double lum = 0.299 * r + 0.587 * gr + 0.114 * b;
                                if (lum > 228) {
                                    double a = Math.Max(0.0, Math.Min(1.0, (255.0 - lum) / 27.0));
                                    outBuf[idx + 3] = (byte)Math.Round(a * 255.0);
                                } else {
                                    outBuf[idx + 3] = 255;
                                }
                            } else {
                                outBuf[idx + 3] = 255;
                            }
                        } else {
                            outBuf[idx + 3] = 255;
                        }
                    }
                }

                // Ensure border row/col bg transparency
                for (int x = 0; x < w; x++) {
                    if (isBg[x]) outBuf[x * 4 + 3] = 0;
                    if (isBg[(h - 1) * w + x]) outBuf[((h - 1) * stride) + x * 4 + 3] = 0;
                }
                for (int y = 0; y < h; y++) {
                    if (isBg[y * w]) outBuf[y * stride + 3] = 0;
                    if (isBg[y * w + (w - 1)]) outBuf[y * stride + (w - 1) * 4 + 3] = 0;
                }

                Marshal.Copy(outBuf, 0, data.Scan0, bytes);
                bmp.UnlockBits(data);
                bmp.Save(dstPath, ImageFormat.Png);
            }
        }
    }
}
"@

$rootDir = Split-Path -Parent $PSScriptRoot
$outPngFull = Join-Path $rootDir $OutPng
$outSvgFull = Join-Path $rootDir $OutSvg

[PrecisionBgRemover]::Process($InputPath, $outPngFull, $TargetHeight)

Add-Type -AssemblyName System.Drawing
$chk = [System.Drawing.Image]::FromFile($outPngFull)
$w = $chk.Width; $h = $chk.Height
$chk.Dispose()

$pngBytes = [System.IO.File]::ReadAllBytes($outPngFull)
$b64 = [Convert]::ToBase64String($pngBytes)
$svg = @"
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $w $h" width="$w" height="$h" role="img" aria-label="Witch Character">
  <image width="$w" height="$h" href="data:image/png;base64,$b64"/>
</svg>
"@
[System.IO.File]::WriteAllText($outSvgFull, $svg, (New-Object System.Text.UTF8Encoding($false)))

Write-Output "Clean PNG: $outPngFull ($w x $h, $([math]::Round((Get-Item $outPngFull).Length/1KB,2)) KB)"
Write-Output "Clean SVG: $outSvgFull ($([math]::Round((Get-Item $outSvgFull).Length/1KB,2)) KB)"
