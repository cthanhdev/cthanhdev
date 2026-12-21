# Generates Quantum ASCII & Pixel SVG blocks for cthanhdev (Dark + Light themes)
# Pure Windows PowerShell 5.1 — outputs UTF-8 without BOM.

$ErrorActionPreference = "Stop"

$RootDir = Split-Path -Parent $PSScriptRoot
$OutDir  = Join-Path $RootDir "assets"
if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory -Path $OutDir | Out-Null }

$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

# Unicode symbols constructed explicitly so PowerShell 5.1 never mangles encoding
$CH_SHADE1 = [string][char]0x2591  # light shade
$CH_SHADE2 = [string][char]0x2592  # medium shade
$CH_SHADE3 = [string][char]0x2593  # dark shade
$CH_FULL   = [string][char]0x2588  # full block
$CH_MIDDOT = [string][char]0x00B7  # middle dot
$CH_EQ     = [string][char]0x2550  # double horizontal
$CH_OPLUS  = [string][char]0x2295  # circled plus
$CH_BULLET = [string][char]0x25CF  # black circle
$CH_LANG   = [string][char]0x27E8  # angle bracket left
$CH_RANG   = [string][char]0x27E9  # angle bracket right
$CH_PSI    = [string][char]0x03C8  # psi
$CH_THETA  = [string][char]0x03B8  # theta
$CH_PHI    = [string][char]0x03C6  # phi
$CH_UPHI   = [string][char]0x03A6  # Phi
$CH_SQRT   = [string][char]0x221A  # sqrt
$CH_SUB0   = [string][char]0x2080  # subscript 0
$CH_SUB1   = [string][char]0x2081  # subscript 1
$CH_ARROW  = [string][char]0x2192  # right arrow

$DENSITY = " ." + $CH_SHADE1 + $CH_SHADE2 + $CH_SHADE3 + $CH_FULL
$WAVE_LEGEND = $CH_SHADE1 + $CH_SHADE2 + $CH_SHADE3 + $CH_FULL

$Themes = [ordered]@{
    "dark" = @{
        bg      = "#0F172A"
        inset   = "#0B1220"
        card    = "#152033"
        border  = "#2A3A55"
        ink     = "#F8FAFC"
        muted   = "#94A3B8"
        subtle  = "#334766"
        cyan    = "#93C5FD"
        blue    = "#BAE6FD"
        violet  = "#BFDBFE"
        green   = "#7DD3FC"
        amber   = "#E2E8F0"
        red     = "#93C5FD"
        h_flash = "#1E3A5F"
        glow_op = "0.35"
    }
    "light" = @{
        bg      = "#FFFFFF"
        inset   = "#F0F7FF"
        card    = "#FFFFFF"
        border  = "#BFDBFE"
        ink     = "#1E3A5F"
        muted   = "#5B7A9F"
        subtle  = "#CBE0F5"
        cyan    = "#3B82F6"
        blue    = "#60A5FA"
        violet  = "#6B9BD2"
        green   = "#0284C7"
        amber   = "#64748B"
        red     = "#60A5FA"
        h_flash = "#DBEAFE"
        glow_op = "0.0"
    }
}

# Crisp 5-row pixel font for CTHANHDEV (rendered as <rect> elements, zero font dependency)
$PixelGlyphs = @{
    "C" = @("0111","1000","1000","1000","0111")
    "T" = @("11111","00100","00100","00100","00100")
    "H" = @("1001","1001","1111","1001","1001")
    "A" = @("0110","1001","1111","1001","1001")
    "N" = @("10001","11001","10101","10011","10001")
    "D" = @("1110","1001","1001","1001","1110")
    "E" = @("1111","1000","1110","1000","1111")
    "V" = @("10001","10001","10001","01010","00100")
}

function Build-PixelWordmark {
    param(
        [string]$Word,
        [int]$OriginX,
        [int]$OriginY,
        [int]$CellSize,
        [string]$PrimaryColor,
        [string]$AccentColor
    )
    $sb = New-Object System.Text.StringBuilder
    $cursorCol = 0
    $chars = $Word.ToCharArray()
    for ($ci = 0; $ci -lt $chars.Length; $ci++) {
        $ch = [string]$chars[$ci]
        $rows = $PixelGlyphs[$ch]
        $glyphW = $rows[0].Length
        # Highlight "DEV" suffix in cyan accent for crisp brand identity
        $fill = if ($ci -ge ($chars.Length - 3)) { $AccentColor } else { $PrimaryColor }
        for ($r = 0; $r -lt $rows.Length; $r++) {
            for ($c = 0; $c -lt $glyphW; $c++) {
                if ($rows[$r][$c] -eq '1') {
                    $px = $OriginX + ($cursorCol + $c) * $CellSize
                    $py = $OriginY + $r * $CellSize
                    $sz = $CellSize - 1
                    [void]$sb.AppendLine("  <rect x=""$px"" y=""$py"" width=""$sz"" height=""$sz"" rx=""1"" fill=""$fill""/>")
                }
            }
        }
        $cursorCol += $glyphW + 1
    }
    return $sb.ToString().TrimEnd()
}

function Escape-Xml {
    param([string]$Text)
    return [System.Security.SecurityElement]::Escape($Text)
}

function Render-BlochLines {
    param(
        [int]$FrameIdx,
        [int]$TotalFrames,
        [int]$Cols = 35,
        [int]$Rows = 15
    )
    $grid = New-Object 'object[]' $Rows
    $depth = New-Object 'object[]' $Rows
    for ($r = 0; $r -lt $Rows; $r++) {
        $gRow = New-Object 'string[]' $Cols
        $dRow = New-Object 'double[]' $Cols
        for ($c = 0; $c -lt $Cols; $c++) {
            $gRow[$c] = " "
            $dRow[$c] = -9.0
        }
        $grid[$r] = $gRow
        $depth[$r] = $dRow
    }

    $phiRot = 2.0 * [Math]::PI * ($FrameIdx / [double]$TotalFrames)
    $tilt = 0.35
    $cosPhi = [Math]::Cos($phiRot)
    $sinPhi = [Math]::Sin($phiRot)
    $cosTilt = [Math]::Cos($tilt)
    $sinTilt = [Math]::Sin($tilt)

    $Plot = {
        param([double]$px, [double]$py, [double]$pz, [string]$ch)
        $rx = $px * $cosPhi + $pz * $sinPhi
        $rz = -$px * $sinPhi + $pz * $cosPhi
        $ry = $py * $cosTilt - $rz * $sinTilt
        $rz2 = $py * $sinTilt + $rz * $cosTilt
        $cx = [int][Math]::Round(($Cols / 2.0) + $rx * 12.6)
        $cy = [int][Math]::Round(($Rows / 2.0) - $ry * 5.8)
        if ($cx -ge 0 -and $cx -lt $Cols -and $cy -ge 0 -and $cy -lt $Rows) {
            if ($rz2 -ge $depth[$cy][$cx]) {
                $depth[$cy][$cx] = $rz2
                $grid[$cy][$cx] = $ch
            }
        }
    }

    # Latitude rings (equator denser)
    foreach ($latDeg in @(-55, 0, 55)) {
        $lat = $latDeg * [Math]::PI / 180.0
        $rad = [Math]::Cos($lat)
        $yy  = [Math]::Sin($lat)
        $ch  = if ($latDeg -eq 0) { $CH_EQ } else { $CH_MIDDOT }
        for ($s = 0; $s -lt 48; $s++) {
            $a = 2.0 * [Math]::PI * $s / 48.0
            & $Plot ($rad * [Math]::Cos($a)) $yy ($rad * [Math]::Sin($a)) $ch
        }
    }

    # Rotating meridians
    foreach ($lonDeg in @(0, 90)) {
        $lon = $lonDeg * [Math]::PI / 180.0
        $cosLon = [Math]::Cos($lon)
        $sinLon = [Math]::Sin($lon)
        for ($s = 0; $s -lt 38; $s++) {
            $tt = 2.0 * [Math]::PI * $s / 38.0
            & $Plot ([Math]::Cos($tt) * $cosLon) ([Math]::Sin($tt)) ([Math]::Cos($tt) * $sinLon) ":"
        }
    }

    # Z axis and poles |0> / |1>
    for ($k = -10; $k -le 10; $k++) {
        & $Plot 0 ($k / 10.0) 0 "|"
    }
    & $Plot 0 1.15 0 "0"
    & $Plot 0 -1.15 0 "1"

    # Rotating quantum state vector |psi>
    $theta = 0.65 + 0.35 * [Math]::Sin($phiRot)
    $vx = [Math]::Sin($theta) * [Math]::Cos($phiRot * 1.5)
    $vy = [Math]::Cos($theta)
    $vz = [Math]::Sin($theta) * [Math]::Sin($phiRot * 1.5)
    for ($step = 1; $step -le 10; $step++) {
        $f = $step / 10.0
        $pch = if ($step -lt 10) { $CH_SHADE3 } else { $CH_FULL }
        & $Plot ($vx * $f) ($vy * $f) ($vz * $f) $pch
    }

    $lines = New-Object 'string[]' $Rows
    for ($r = 0; $r -lt $Rows; $r++) {
        $lines[$r] = ($grid[$r] -join "")
    }
    return $lines
}

function Render-WaveLines {
    param(
        [int]$FrameIdx,
        [int]$TotalFrames,
        [int]$Cols = 104,
        [double[]]$Offsets = @(-0.7, 0.7)
    )
    $phase = 2.0 * [Math]::PI * ($FrameIdx / [double]$TotalFrames)
    $len = $DENSITY.Length
    $rows = @()
    foreach ($yOff in $Offsets) {
        $sb = New-Object System.Text.StringBuilder
        for ($x = 0; $x -lt $Cols; $x++) {
            $dx1 = ($x - $Cols * 0.28) * 0.26
            $dx2 = ($x - $Cols * 0.72) * 0.26
            $r1  = [Math]::Sqrt($dx1 * $dx1 + $yOff * $yOff)
            $r2  = [Math]::Sqrt($dx2 * $dx2 + $yOff * $yOff)
            $amp = 0.5 * ([Math]::Sin($r1 - $phase) + [Math]::Sin($r2 - $phase))
            $norm = [Math]::Max(0.0, [Math]::Min(1.0, ($amp + 1.0) / 2.0))
            $idx = [int][Math]::Min($len - 1, [Math]::Floor($norm * $len))
            [void]$sb.Append($DENSITY[$idx])
        }
        $rows += $sb.ToString()
    }
    return $rows
}

function Build-HeroSvg {
    param([string]$ThemeName, [int]$Frames = 24, [double]$DurationS = 2.0)
    $t = $Themes[$ThemeName]
    $dt = $DurationS / [double]$Frames
    $pctOff = 100.0 / [double]$Frames
    $themeUpper = $ThemeName.ToUpper()
    $inv = [System.Globalization.CultureInfo]::InvariantCulture

    $frameSb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $Frames; $i++) {
        $delay = -((($Frames - $i) % $Frames) * $dt)
        $delayStr = $delay.ToString("0.000", $inv)
        $bloch = Render-BlochLines -FrameIdx $i -TotalFrames $Frames
        $waves = Render-WaveLines  -FrameIdx $i -TotalFrames $Frames -Cols 104

        [void]$frameSb.AppendLine("  <g class=""frame"" style=""animation-delay:${delayStr}s;"">")
        for ($r = 0; $r -lt $bloch.Length; $r++) {
            $yy = 62 + $r * 12
            $esc = Escape-Xml $bloch[$r]
            [void]$frameSb.AppendLine("    <text class=""ascii-cyan"" xml:space=""preserve"" x=""26"" y=""$yy"">$esc</text>")
        }
        for ($r = 0; $r -lt $waves.Length; $r++) {
            $yy = 260 + $r * 14
            $esc = Escape-Xml $waves[$r]
            [void]$frameSb.AppendLine("    <text class=""wave"" xml:space=""preserve"" x=""24"" y=""$yy"">$esc</text>")
        }
        [void]$frameSb.AppendLine("  </g>")
    }

    $wordmarkXml = Build-PixelWordmark -Word "CTHANHDEV" -OriginX 318 -OriginY 68 -CellSize 11 -PrimaryColor $t.ink -AccentColor $t.cyan
    $pctStr = $pctOff.ToString("0.0000", $inv)
    $durStr = $DurationS.ToString("0.00", $inv)
    $durLabel = $DurationS.ToString("0.0", $inv)
    $metaLeft = Escape-Xml "SYS://BLOCH_SPHERE_3D.SVG $CH_MIDDOT |$CH_PSI$CH_RANG = cos($CH_THETA/2)|0$CH_RANG + e^(i$CH_PHI)sin($CH_THETA/2)|1$CH_RANG"
    $metaRight = Escape-Xml "THEME: $themeUpper $CH_MIDDOT ${Frames}F / ${durLabel}s"
    $tagText = Escape-Xml "[ JAVA $CH_OPLUS SPRING BOOT $CH_OPLUS SQL $CH_OPLUS DATA ]"
    $statusText = Escape-Xml "$CH_BULLET PULSE: ONLINE  |  WAVE: $WAVE_LEGEND INTERFERENCE"

    return @"
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 880 288" width="880" height="288" role="img" aria-label="cthanhdev Quantum ASCII Bloch Sphere Hero ($ThemeName)">
  <defs>
    <style>
      .bg { fill: $($t.inset); }
      .frame-border { fill: none; stroke: $($t.border); stroke-width: 1; }
      .corner { fill: none; stroke: $($t.cyan); stroke-width: 2; }
      .divider { stroke: $($t.border); stroke-width: 1; stroke-dasharray: 4 4; }
      .meta { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 10px; fill: $($t.muted); letter-spacing: 0.04em; }
      .ascii-cyan { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 10.5px; fill: $($t.cyan); white-space: pre; }
      .tag { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 11.5px; fill: $($t.violet); font-weight: 600; letter-spacing: 0.03em; }
      .sub { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 11px; fill: $($t.muted); }
      .status { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 11px; fill: $($t.green); font-weight: 500; }
      .wave { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 13px; fill: $($t.cyan); opacity: 0.85; white-space: pre; }
      .pill-bg { fill: $($t.card); stroke: $($t.border); stroke-width: 1; }
      .frame { opacity: 0; animation: showFrame ${durStr}s steps(1, end) infinite; }
      @keyframes showFrame {
        0% { opacity: 1; }
        ${pctStr}% { opacity: 0; }
        100% { opacity: 0; }
      }
      @media (prefers-reduced-motion: reduce) {
        .frame { animation: none; opacity: 0; }
        .frame:first-of-type { opacity: 1; }
      }
    </style>
  </defs>

  <rect class="bg" width="880" height="288" rx="4"/>
  <rect class="frame-border" x="0.5" y="0.5" width="879" height="287" rx="4"/>
  <path class="corner" d="M12 2 H2 V12 M868 2 H878 V12 M2 276 V286 H12 M878 276 V286 H868"/>

  <text class="meta" x="24" y="24">$metaLeft</text>
  <text class="meta" x="856" y="24" text-anchor="end">$metaRight</text>

  <line class="divider" x1="286" y1="38" x2="286" y2="236"/>
  <line class="divider" x1="24" y1="242" x2="856" y2="242"/>

$wordmarkXml

  <text class="tag" x="318" y="156">$tagText</text>
  <text class="sub" x="318" y="180">cthanhdev // Backend &amp; Data Engineer $CH_MIDDOT HCMCOU</text>

  <rect class="pill-bg" x="318" y="198" width="328" height="26" rx="2"/>
  <text class="status" x="330" y="215">$statusText</text>

$($frameSb.ToString().TrimEnd())
</svg>
"@
}

function Build-CircuitSvg {
    param([string]$ThemeName)
    $t = $Themes[$ThemeName]
    $themeUpper = $ThemeName.ToUpper()
    $titleText = Escape-Xml "BELL_STATE_CIRCUIT // |${CH_UPHI}+${CH_RANG} = (|00${CH_RANG} + |11${CH_RANG}) / ${CH_SQRT}2"
    $q0 = Escape-Xml "q$CH_SUB0 |0$CH_RANG"
    $q1 = Escape-Xml "q$CH_SUB1 |0$CH_RANG"
    $ketOut = Escape-Xml "|0$CH_RANG / |1$CH_RANG"
    $glowDef = if ($ThemeName -eq "dark") {
@"
    <filter id="glowCyan" x="-60%" y="-60%" width="220%" height="220%">
      <feGaussianBlur stdDeviation="1.5" result="blur"/>
      <feMerge><feMergeNode in="blur"/><feMergeNode in="SourceGraphic"/></feMerge>
    </filter>
    <filter id="glowViolet" x="-60%" y="-60%" width="220%" height="220%">
      <feGaussianBlur stdDeviation="1.5" result="blur"/>
      <feMerge><feMergeNode in="blur"/><feMergeNode in="SourceGraphic"/></feMerge>
    </filter>
"@
    } else { "" }
    $cFilter = if ($ThemeName -eq "dark") { ' filter="url(#glowCyan)"' } else { "" }
    $vFilter = if ($ThemeName -eq "dark") { ' filter="url(#glowViolet)"' } else { "" }

    return @"
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 880 140" width="880" height="140" role="img" aria-label="Animated Bell-state Quantum Circuit ($ThemeName)">
  <defs>
$glowDef
    <style>
      .bg { fill: $($t.inset); }
      .frame { fill: none; stroke: $($t.border); stroke-width: 1; }
      .corner { fill: none; stroke: $($t.cyan); stroke-width: 2; }
      .wire { fill: none; stroke: $($t.subtle); stroke-width: 1.5; }
      .wire-active { fill: none; stroke: $($t.cyan); stroke-width: 2; stroke-dasharray: 28 720; stroke-linecap: square; animation: wirePulse 1.6s linear infinite; }
      .wire-q1 { stroke: $($t.violet); animation-delay: -0.45s; }
      .cnot-line { stroke: $($t.violet); stroke-width: 2; opacity: 0.45; }
      .cnot-pulse { stroke: $($t.violet); stroke-width: 2.5; stroke-dasharray: 10 48; animation: verticalPulse 0.9s linear infinite; }
      .lbl { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 12px; fill: $($t.ink); }
      .sub { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 10px; fill: $($t.muted); letter-spacing: 0.04em; }
      .gate-h { fill: $($t.card); stroke: $($t.cyan); stroke-width: 1.5; animation: gateFlash 1.6s ease-in-out infinite; }
      .gate-m { fill: $($t.card); stroke: $($t.green); stroke-width: 1.5; }
      .photon0 { fill: $($t.cyan); animation: travelX 1.6s cubic-bezier(0.35, 0, 0.65, 1) infinite; }
      .photon1 { fill: $($t.violet); animation: travelX 1.6s cubic-bezier(0.35, 0, 0.65, 1) infinite; animation-delay: -0.45s; }
      @keyframes wirePulse {
        from { stroke-dashoffset: 748; }
        to { stroke-dashoffset: 0; }
      }
      @keyframes verticalPulse {
        from { stroke-dashoffset: 58; opacity: 0.25; }
        50% { opacity: 1; }
        to { stroke-dashoffset: 0; opacity: 0.25; }
      }
      @keyframes gateFlash {
        0%, 24%, 44%, 100% { fill: $($t.card); }
        32% { fill: $($t.h_flash); }
      }
      @keyframes travelX {
        0% { transform: translateX(0px); opacity: 0; }
        8% { opacity: 1; }
        90% { opacity: 1; }
        100% { transform: translateX(650px); opacity: 0; }
      }
      @media (prefers-reduced-motion: reduce) {
        .wire-active, .cnot-pulse, .gate-h, .photon0, .photon1 { animation: none; }
        .photon0 { transform: translateX(260px); opacity: 1; }
        .photon1 { transform: translateX(420px); opacity: 1; }
      }
    </style>
  </defs>

  <rect class="bg" width="880" height="140" rx="4"/>
  <rect class="frame" x="0.5" y="0.5" width="879" height="139" rx="4"/>
  <path class="corner" d="M10 2 H2 V10 M870 2 H878 V10 M2 130 V138 H10 M878 130 V138 H870"/>

  <text class="sub" x="20" y="21">$titleText</text>
  <text class="sub" x="860" y="21" text-anchor="end">PULSE: 1.6s FAST $CH_MIDDOT $themeUpper</text>

  <text class="lbl" x="24" y="59">$q0</text>
  <line class="wire" x1="88" y1="55" x2="738" y2="55"/>
  <line class="wire-active" x1="88" y1="55" x2="738" y2="55"/>

  <text class="lbl" x="24" y="105">$q1</text>
  <line class="wire" x1="88" y1="101" x2="738" y2="101"/>
  <line class="wire-active wire-q1" x1="88" y1="101" x2="738" y2="101"/>

  <rect class="gate-h" x="218" y="37" width="36" height="36" rx="2"/>
  <text class="lbl" x="236" y="60" text-anchor="middle" fill="$($t.cyan)" font-weight="700">H</text>
  <text class="sub" x="236" y="86" text-anchor="middle" fill="$($t.cyan)">SUPERPOS</text>

  <line class="cnot-line" x1="398" y1="55" x2="398" y2="101"/>
  <line class="cnot-pulse" x1="398" y1="55" x2="398" y2="101"/>
  <circle cx="398" cy="55" r="5" fill="$($t.violet)"$vFilter/>
  <circle cx="398" cy="101" r="13" fill="$($t.card)" stroke="$($t.violet)" stroke-width="1.8"/>
  <line x1="398" y1="90" x2="398" y2="112" stroke="$($t.violet)" stroke-width="1.8"/>
  <line x1="387" y1="101" x2="409" y2="101" stroke="$($t.violet)" stroke-width="1.8"/>
  <text class="sub" x="398" y="128" text-anchor="middle" fill="$($t.violet)">CNOT</text>

  <rect class="gate-m" x="598" y="37" width="36" height="36" rx="2"/>
  <path d="M607 62 A9 9 0 0 1 625 62" fill="none" stroke="$($t.green)" stroke-width="1.5"/>
  <line x1="616" y1="62" x2="623" y2="48" stroke="$($t.green)" stroke-width="1.5"/>

  <rect class="gate-m" x="652" y="83" width="36" height="36" rx="2"/>
  <path d="M661 108 A9 9 0 0 1 679 108" fill="none" stroke="$($t.green)" stroke-width="1.5"/>
  <line x1="670" y1="108" x2="677" y2="94" stroke="$($t.green)" stroke-width="1.5"/>

  <text class="lbl" x="752" y="59" fill="$($t.green)">$ketOut</text>
  <text class="lbl" x="752" y="105" fill="$($t.green)">SYNC</text>

  <rect class="photon0" x="88" y="51" width="8" height="8" rx="1"$cFilter/>
  <rect class="photon1" x="88" y="97" width="8" height="8" rx="1"$vFilter/>
</svg>
"@
}

function Build-WaveDividerSvg {
    param([string]$ThemeName, [int]$Frames = 24, [double]$DurationS = 2.2)
    $t = $Themes[$ThemeName]
    $dt = $DurationS / [double]$Frames
    $pctOff = 100.0 / [double]$Frames
    $inv = [System.Globalization.CultureInfo]::InvariantCulture

    $frameSb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $Frames; $i++) {
        $delay = -((($Frames - $i) % $Frames) * $dt)
        $delayStr = $delay.ToString("0.000", $inv)
        $waves = Render-WaveLines -FrameIdx $i -TotalFrames $Frames -Cols 108 -Offsets @(-0.85, 0.85)
        [void]$frameSb.AppendLine("  <g class=""frame"" style=""animation-delay:${delayStr}s;"">")
        $esc0 = Escape-Xml $waves[0]
        $esc1 = Escape-Xml $waves[1]
        [void]$frameSb.AppendLine("    <text class=""wave-c"" xml:space=""preserve"" x=""12"" y=""18"">$esc0</text>")
        [void]$frameSb.AppendLine("    <text class=""wave-v"" xml:space=""preserve"" x=""12"" y=""33"">$esc1</text>")
        [void]$frameSb.AppendLine("  </g>")
    }

    $pctStr = $pctOff.ToString("0.0000", $inv)
    $durStr = $DurationS.ToString("0.00", $inv)

    return @"
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 880 42" width="880" height="42" role="img" aria-label="Quantum Interference Wave Divider ($ThemeName)">
  <defs>
    <style>
      .bg { fill: $($t.inset); }
      .border { fill: none; stroke: $($t.border); stroke-width: 1; }
      .wave-c { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 13px; fill: $($t.cyan); opacity: 0.9; white-space: pre; }
      .wave-v { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 13px; fill: $($t.violet); opacity: 0.72; white-space: pre; }
      .frame { opacity: 0; animation: showFrame ${durStr}s steps(1, end) infinite; }
      @keyframes showFrame {
        0% { opacity: 1; }
        ${pctStr}% { opacity: 0; }
        100% { opacity: 0; }
      }
      @media (prefers-reduced-motion: reduce) {
        .frame { animation: none; opacity: 0; }
        .frame:first-of-type { opacity: 1; }
      }
    </style>
  </defs>
  <rect class="bg" width="880" height="42" rx="3"/>
  <rect class="border" x="0.5" y="0.5" width="879" height="41" rx="3"/>
$($frameSb.ToString().TrimEnd())
</svg>
"@
}

function Build-WhoamiSvg {
    param([string]$ThemeName)
    $t = $Themes[$ThemeName]
    $themeUpper = $ThemeName.ToUpper()
    $amber = $t.amber
    $red   = $t.red

    # 6 git commit entries styled like `git log --graph --oneline --decorate`
    # Using SVG lines + circles for a razor-sharp git graph rail (zero font jitter)
    $commits = @(
        @{ hash = "a1f9c2e"; ref = "(HEAD -> main)"; type = "feat:";     msg = "Backend & Data Engineer @ HCMCOU";     y = 74;  col = 0; dot = $t.cyan;   msgCol = $t.ink },
        @{ hash = "8b3d40a"; ref = "";               type = "stack:";    msg = "Java $CH_MIDDOT Spring Boot $CH_MIDDOT SQL $CH_MIDDOT PostgreSQL"; y = 102; col = 0; dot = $t.blue;   msgCol = $t.ink },
        @{ hash = "5e72a19"; ref = "(data)";         type = "pipeline:"; msg = "Python ETL/ELT $CH_MIDDOT Airflow $CH_MIDDOT Kafka";     y = 130; col = 0; dot = $t.violet; msgCol = $t.ink },
        @{ hash = "3c19f04"; ref = "";               type = "devops:";   msg = "Docker $CH_MIDDOT GitHub Actions $CH_MIDDOT Linux";        y = 158; col = 1; dot = $t.green;  msgCol = $t.muted },
        @{ hash = "2d84e1b"; ref = "";               type = "focus:";    msg = "Clean arch & query optimization";      y = 186; col = 0; dot = $t.cyan;   msgCol = $t.muted },
        @{ hash = "0c61b90"; ref = "(init)";         type = "motto:";    msg = """Clean systems, sharp pixels.""";       y = 214; col = 0; dot = $amber;    msgCol = $t.green }
    )

    $rowSb = New-Object System.Text.StringBuilder
    foreach ($c in $commits) {
        $cx = 28 + ($c.col * 16)
        $cy = $c.y - 4
        $tx = 60
        $hashEsc = Escape-Xml $c.hash
        $typeEsc = Escape-Xml $c.type
        $msgEsc  = Escape-Xml $c.msg
        $pulseClass = if ($c.ref -match "HEAD") { ' class="head-dot"' } else { "" }

        [void]$rowSb.AppendLine("  <circle$pulseClass cx=""$cx"" cy=""$cy"" r=""3.5"" fill=""$($c.dot)""/>")
        [void]$rowSb.AppendLine("  <text class=""mono"" x=""$tx"" y=""$($c.y)"" fill=""$amber"">$hashEsc</text>")

        if ($c.ref) {
            $refEsc = Escape-Xml $c.ref
            $msgX = $tx + 60
            $refColor = if ($c.ref -match "HEAD") { $t.green } elseif ($c.ref -match "data") { $t.violet } else { $t.cyan }
            if ($c.ref -match "HEAD") {
                [void]$rowSb.AppendLine("  <text class=""mono"" x=""$msgX"" y=""$($c.y)"" fill=""$refColor"" font-weight=""600"">$refEsc</text>")
                $bodyX = $msgX + 106
                [void]$rowSb.AppendLine("  <text class=""mono"" x=""$bodyX"" y=""$($c.y)"" fill=""$($c.msgCol)"">$msgEsc</text>")
            } else {
                [void]$rowSb.AppendLine("  <text class=""mono"" x=""$msgX"" y=""$($c.y)"" fill=""$refColor"" font-weight=""600"">$refEsc</text>")
                $bodyX = $msgX + 52
                [void]$rowSb.AppendLine("  <text class=""mono"" x=""$bodyX"" y=""$($c.y)"" fill=""$($c.dot)"" font-weight=""600"">$typeEsc</text>")
                $valX = $bodyX + 66
                [void]$rowSb.AppendLine("  <text class=""mono"" x=""$valX"" y=""$($c.y)"" fill=""$($c.msgCol)"">$msgEsc</text>")
            }
        } else {
            $typeX = $tx + 60
            $valX  = $typeX + 58
            [void]$rowSb.AppendLine("  <text class=""mono"" x=""$typeX"" y=""$($c.y)"" fill=""$($c.dot)"" font-weight=""600"">$typeEsc</text>")
            [void]$rowSb.AppendLine("  <text class=""mono"" x=""$valX"" y=""$($c.y)"" fill=""$($c.msgCol)"">$msgEsc</text>")
        }
    }

    return @"
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 540 265" width="540" height="265" role="img" aria-label="cthanhdev Git Log Terminal Card ($ThemeName)">
  <defs>
    <style>
      .bg { fill: $($t.inset); }
      .bar { fill: $($t.card); }
      .border { fill: none; stroke: $($t.border); stroke-width: 1; }
      .sep-line { stroke: $($t.border); stroke-width: 1; }
      .corner { fill: none; stroke: $($t.cyan); stroke-width: 2; }
      .title { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 11px; fill: $($t.muted); }
      .mono { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 11px; }
      .rail-main { fill: none; stroke: $($t.cyan); stroke-width: 1.5; opacity: 0.7; }
      .rail-branch { fill: none; stroke: $($t.green); stroke-width: 1.5; opacity: 0.75; }
      .prompt { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 11.5px; fill: $($t.green); font-weight: 600; }
      .cmd { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 11.5px; fill: $($t.muted); }
      .cursor { fill: $($t.cyan); animation: blink 1.05s steps(1, end) infinite; }
      .head-dot { animation: headPulse 1.8s ease-in-out infinite; }
      @keyframes blink {
        0%, 49% { opacity: 1; }
        50%, 100% { opacity: 0; }
      }
      @keyframes headPulse {
        0%, 100% { opacity: 1; }
        50% { opacity: 0.35; }
      }
      @media (prefers-reduced-motion: reduce) {
        .cursor, .head-dot { animation: none; opacity: 1; }
      }
    </style>
  </defs>

  <rect class="bg" width="540" height="265" rx="4"/>
  <rect class="bar" x="0.5" y="0.5" width="539" height="36" rx="4"/>
  <rect class="bar" x="0.5" y="20" width="539" height="16"/>
  <line class="sep-line" x1="0" y1="36" x2="540" y2="36"/>
  <rect class="border" x="0.5" y="0.5" width="539" height="264" rx="4"/>
  <path class="corner" d="M12 2 H2 V12 M528 2 H538 V12 M2 253 V263 H12 M538 253 V263 H528"/>

  <!-- 3 crisp square pixel dots -->
  <rect x="16" y="14" width="7" height="7" rx="1" fill="$red"/>
  <rect x="28" y="14" width="7" height="7" rx="1" fill="$amber"/>
  <rect x="40" y="14" width="7" height="7" rx="1" fill="$($t.green)"/>

  <text class="title" x="62" y="22">cthanhdev@quantum:~$ git log --oneline --graph</text>
  <text class="title" x="520" y="22" text-anchor="end">$themeUpper</text>

  <!-- Git commit graph rails -->
  <line class="rail-main" x1="28" y1="70" x2="28" y2="210"/>
  <path class="rail-branch" d="M28 126 C28 140 44 138 44 154 C44 170 28 168 28 182"/>

$($rowSb.ToString().TrimEnd())

  <line class="sep-line" x1="20" y1="231" x2="520" y2="231" stroke-dasharray="4 4"/>
  <text class="prompt" x="20" y="250">cthanhdev@quantum:~$</text>
  <text class="cmd" x="168" y="250">git status -s</text>
  <rect class="cursor" x="266" y="239" width="8" height="13" rx="0"/>
</svg>
"@
}

function Build-EducationSvg {
    param([string]$ThemeName)
    $t = $Themes[$ThemeName]
    $themeUpper = $ThemeName.ToUpper()
    $amber = $t.amber
    $red   = $t.red
    $trackEmpty = if ($ThemeName -eq "dark") { "#1C2128" } else { "#D8DEE4" }

    # Reuse the exact official HCMCOU logo path from the original education_card.svg
    $origEduPath = Join-Path $OutDir "education_card.svg"
    $origEduRaw  = [System.IO.File]::ReadAllText($origEduPath, [System.Text.Encoding]::UTF8)
    $logoMatch   = [regex]::Match($origEduRaw, '(<path fill="#003cd6" d="[^"]+"/>)')
    $logoPathXml = if ($logoMatch.Success) { $logoMatch.Groups[1].Value } else { "" }

    # Build 20-segment discrete pixel GPA bar (2.67 / 4.0 = 66.75% -> 13 full + 1 cyan active block)
    $segSb = New-Object System.Text.StringBuilder
    $segCount = 20
    $segW = 11
    $segGap = 3
    $barX = 20
    $barY = 96
    for ($s = 0; $s -lt $segCount; $s++) {
        $sx = $barX + $s * ($segW + $segGap)
        if ($s -lt 13) {
            $fill = if ($s -lt 9) { $t.cyan } else { $t.blue }
            [void]$segSb.AppendLine("    <rect x=""$sx"" y=""$barY"" width=""$segW"" height=""14"" rx=""1"" fill=""$fill""/>")
        } elseif ($s -eq 13) {
            [void]$segSb.AppendLine("    <rect class=""gpa-active"" x=""$sx"" y=""$barY"" width=""$segW"" height=""14"" rx=""1"" fill=""$($t.violet)""/>")
        } else {
            [void]$segSb.AppendLine("    <rect x=""$sx"" y=""$barY"" width=""$segW"" height=""14"" rx=""1"" fill=""$trackEmpty""/>")
        }
    }

    return @"
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 880 250" width="880" height="250" role="img" aria-label="cthanhdev HCMCOU Education Card ($ThemeName)">
  <defs>
    <style>
      .bg { fill: $($t.inset); }
      .bar { fill: $($t.card); }
      .subcard { fill: $($t.card); stroke: $($t.border); stroke-width: 1; }
      .border { fill: none; stroke: $($t.border); stroke-width: 1; }
      .sep-line { stroke: $($t.border); stroke-width: 1; }
      .corner { fill: none; stroke: $($t.cyan); stroke-width: 2; }
      .title { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 10.5px; fill: $($t.muted); letter-spacing: 0.04em; }
      .name { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 20px; font-weight: 700; fill: $($t.ink); letter-spacing: -0.02em; }
      .lbl { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 9.5px; font-weight: 700; fill: $($t.cyan); letter-spacing: 0.08em; }
      .val { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 12.5px; fill: $($t.ink); }
      .muted { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 11px; fill: $($t.muted); }
      .gpa-num { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 36px; font-weight: 700; fill: $($t.ink); }
      .chip-text { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 10px; font-weight: 600; letter-spacing: 0.04em; }
      .status-dot { animation: pulseDot 1.8s ease-in-out infinite; }
      .gpa-active { animation: pulseBar 1.6s ease-in-out infinite; }
      @keyframes pulseDot {
        0%, 100% { opacity: 1; }
        50% { opacity: 0.35; }
      }
      @keyframes pulseBar {
        0%, 100% { opacity: 1; }
        50% { opacity: 0.3; }
      }
      @media (prefers-reduced-motion: reduce) {
        .status-dot, .gpa-active { animation: none; opacity: 1; }
      }
    </style>
  </defs>

  <!-- Outer sharp technical frame -->
  <rect class="bg" width="880" height="250" rx="4"/>
  <rect class="bar" x="0.5" y="0.5" width="879" height="34" rx="4"/>
  <rect class="bar" x="0.5" y="18" width="879" height="16"/>
  <line class="sep-line" x1="0" y1="34" x2="880" y2="34"/>
  <rect class="border" x="0.5" y="0.5" width="879" height="249" rx="4"/>
  <path class="corner" d="M12 2 H2 V12 M868 2 H878 V12 M2 238 V248 H12 M878 238 V248 H868"/>

  <!-- Header bar -->
  <rect class="status-dot" x="16" y="13" width="7" height="7" rx="1" fill="$($t.green)"/>
  <text class="title" x="30" y="21">SYS://EDUCATION_RECORD.SVG $CH_MIDDOT HCMCOU $CH_MIDDOT STATUS: ENROLLED</text>
  <text class="title" x="860" y="21" text-anchor="end">THEME: $themeUpper</text>

  <!-- ================= LEFT COLUMN: PROFILE & ACADEMIC SPEC ================= -->
  <g transform="translate(24, 52)">
    <!-- Official HCMCOU logo in sharp square pixel tile -->
    <rect x="0" y="0" width="54" height="54" rx="3" fill="#FFFFFF" stroke="$($t.cyan)" stroke-width="1.5"/>
    <g transform="translate(8, 13.8) scale(0.030794)">
      $logoPathXml
    </g>

    <!-- Student Name & Affiliation -->
    <text class="name" x="70" y="24">Phi Cong Thanh</text>
    <text class="muted" x="70" y="44">IT Undergraduate @ HCMCOU $CH_MIDDOT Class DH25IT02</text>

    <line class="sep-line" x1="0" y1="68" x2="496" y2="68" stroke-dasharray="4 4"/>

    <!-- Structured Key-Value Grid -->
    <text class="lbl" x="0" y="92">UNIVERSITY</text>
    <text class="val" x="116" y="92">Ho Chi Minh City Open University</text>

    <text class="lbl" x="0" y="118">MAJOR</text>
    <text class="val" x="116" y="118">Information Technology $CH_MIDDOT Regular</text>

    <text class="lbl" x="0" y="144">COHORT</text>
    <text class="val" x="116" y="144">2025 - 2029 $CH_MIDDOT Credits: 42</text>

    <!-- Career Goals Pixel Chips -->
    <text class="lbl" x="0" y="175">FOCUS</text>
    <g transform="translate(116, 160)">
      <rect width="84" height="22" rx="2" fill="$($t.card)" stroke="$($t.cyan)" stroke-width="1"/>
      <rect x="8" y="8" width="6" height="6" rx="1" fill="$($t.cyan)"/>
      <text class="chip-text" x="20" y="15" fill="$($t.ink)">BACKEND</text>

      <g transform="translate(92, 0)">
        <rect width="122" height="22" rx="2" fill="$($t.card)" stroke="$($t.green)" stroke-width="1"/>
        <rect x="8" y="8" width="6" height="6" rx="1" fill="$($t.green)"/>
        <text class="chip-text" x="20" y="15" fill="$($t.ink)">DATA ENGINEER</text>
      </g>

      <g transform="translate(222, 0)">
        <rect width="78" height="22" rx="2" fill="$($t.card)" stroke="$($t.violet)" stroke-width="1"/>
        <rect x="8" y="8" width="6" height="6" rx="1" fill="$($t.violet)"/>
        <text class="chip-text" x="20" y="15" fill="$($t.ink)">DEVOPS</text>
      </g>
    </g>
  </g>

  <!-- Vertical dashed separator -->
  <line class="sep-line" x1="538" y1="50" x2="538" y2="232" stroke-dasharray="4 4"/>

  <!-- ================= RIGHT COLUMN: GPA TELEMETRY SUB-CARD ================= -->
  <g transform="translate(556, 54)">
    <rect class="subcard" width="300" height="176" rx="3"/>
    <path class="corner" d="M8 1 H1 V8 M292 1 H299 V8 M1 168 V175 H8 M299 168 V175 H292" stroke-width="1.5"/>

    <text class="lbl" x="20" y="24">CURRENT_GPA</text>
    <text class="title" x="280" y="24" text-anchor="end">SCALE: 4.0</text>

    <text class="gpa-num" x="20" y="74">2.70</text>
    <text class="muted" x="116" y="70" font-size="14">/ 4.0</text>
    <text class="val" x="280" y="70" text-anchor="end" fill="$($t.cyan)" font-weight="700" font-size="14">67.00%</text>

    <!-- 20-block segmented pixel GPA bar -->
$($segSb.ToString().TrimEnd())

    <text class="title" x="20" y="128">0.0</text>
    <text class="title" x="150" y="128" text-anchor="middle">[13/20 SEG]</text>
    <text class="title" x="280" y="128" text-anchor="end">4.0</text>

    <line class="sep-line" x1="20" y1="142" x2="280" y2="142" stroke-dasharray="3 3"/>
    <text class="title" x="150" y="162" text-anchor="middle" fill="$($t.green)">$CH_BULLET CREDITS: 42 $CH_MIDDOT REGULAR PROGRAM</text>
  </g>
</svg>
"@
}

function Build-ProjectsSvg {
    param([string]$ThemeName)
    $t = $Themes[$ThemeName]
    $themeUpper = $ThemeName.ToUpper()
    $amber = $t.amber
    $red   = $t.red
    $orange = if ($ThemeName -eq "dark") { "#BAE6FD" } else { "#2563EB" }

    $projects = @(
        @{
            x = 20; y = 74; dashed = $false; active = $true
            perm = "drwxr-xr-x"; name = "quantum-ascii-readme"
            branch = "main"; branchCol = $t.green
            status = "ACTIVE"; statusCol = $t.green
            desc1 = "Procedural 3D Bloch Sphere, Bell-state circuit"
            desc2 = "and ASCII/pixel SVG pack (zero JS)."
            lang = "SVG / PS1"; langCol = $t.cyan
            tag1 = "ASCII"; tag2 = "SVG"; accent = $t.cyan
        },
        @{
            x = 448; y = 74; dashed = $false; active = $false
            perm = "drwxr-xr-x"; name = "spring-backend-api"
            branch = "feat/api"; branchCol = $t.cyan
            status = "BUILDING"; statusCol = $amber
            desc1 = "RESTful backend service built with Spring Boot,"
            desc2 = "PostgreSQL schema design & Docker Compose."
            lang = "Java"; langCol = $orange
            tag1 = "SPRING"; tag2 = "DOCKER"; accent = $t.blue
        },
        @{
            x = 20; y = 186; dashed = $false; active = $false
            perm = "drwxr-xr-x"; name = "python-etl-pipeline"
            branch = "data/etl"; branchCol = $t.violet
            status = "LAB"; statusCol = $t.violet
            desc1 = "Batch ETL/ELT workflow automating extraction,"
            desc2 = "transformation & loading into PostgreSQL."
            lang = "Python"; langCol = $t.blue
            tag1 = "ETL"; tag2 = "AIRFLOW"; accent = $t.violet
        },
        @{
            x = 448; y = 186; dashed = $true; active = $false
            perm = "drwx------"; name = "[ADD_PROJECT_SLOT]"
            branch = "planned"; branchCol = $t.muted
            status = "OPEN"; statusCol = $t.muted
            desc1 = "Reserved slot for your next open-source repo,"
            desc2 = "Kafka/Spark lab or Backend case study."
            lang = "TBD"; langCol = $t.muted
            tag1 = "EDIT"; tag2 = "SLOT"; accent = $t.border
        }
    )

    $cardSb = New-Object System.Text.StringBuilder
    foreach ($p in $projects) {
        $cx = $p.x; $cy = $p.y
        $nameEsc = Escape-Xml $p.name
        $desc1Esc = Escape-Xml $p.desc1
        $desc2Esc = Escape-Xml $p.desc2
        $branchEsc = Escape-Xml $p.branch
        $langEsc = Escape-Xml $p.lang
        $permEsc = Escape-Xml $p.perm

        [void]$cardSb.AppendLine("  <g transform=""translate($cx, $cy)"">")
        if ($p.dashed) {
            [void]$cardSb.AppendLine("    <rect width=""412"" height=""100"" rx=""3"" fill=""$($t.inset)"" stroke=""$($t.border)"" stroke-width=""1"" stroke-dasharray=""5 4""/>")
            [void]$cardSb.AppendLine("    <text class=""perm"" x=""14"" y=""21"">$permEsc</text>")
            [void]$cardSb.AppendLine("    <text class=""status-lbl"" x=""398"" y=""21"" text-anchor=""end"" fill=""$($p.statusCol)"">$($p.status)</text>")
            [void]$cardSb.AppendLine("    <text class=""repo-name"" x=""14"" y=""42"" fill=""$($t.muted)"">+ $nameEsc</text>")
            [void]$cardSb.AppendLine("    <text class=""desc"" x=""14"" y=""60"">$desc1Esc</text>")
            [void]$cardSb.AppendLine("    <text class=""desc"" x=""14"" y=""74"">$desc2Esc</text>")
            [void]$cardSb.AppendLine("    <text class=""meta"" x=""14"" y=""91"" fill=""$($t.muted)"">git checkout -b next-project</text>")
        } else {
            $dotCls = if ($p.active) { ' class="live-dot"' } else { "" }
            [void]$cardSb.AppendLine("    <rect width=""412"" height=""100"" rx=""3"" fill=""$($t.card)"" stroke=""$($t.border)"" stroke-width=""1""/>")
            [void]$cardSb.AppendLine("    <path d=""M8 1 H1 V8 M404 1 H411 V8 M1 92 V99 H8 M411 92 V99 H404"" fill=""none"" stroke=""$($p.accent)"" stroke-width=""1.5""/>")
            [void]$cardSb.AppendLine("    <text class=""perm"" x=""14"" y=""20"">$permEsc</text>")
            [void]$cardSb.AppendLine("    <rect$dotCls x=""332"" y=""13"" width=""6"" height=""6"" rx=""1"" fill=""$($p.statusCol)""/>")
            [void]$cardSb.AppendLine("    <text class=""status-lbl"" x=""398"" y=""20"" text-anchor=""end"" fill=""$($p.statusCol)"">$($p.status)</text>")
            [void]$cardSb.AppendLine("    <text class=""repo-name"" x=""14"" y=""40"" fill=""$($t.ink)"">./$nameEsc</text>")
            [void]$cardSb.AppendLine("    <text class=""desc"" x=""14"" y=""57"">$desc1Esc</text>")
            [void]$cardSb.AppendLine("    <text class=""desc"" x=""14"" y=""71"">$desc2Esc</text>")
            # Bottom metadata row: language square + branch + mini tags
            [void]$cardSb.AppendLine("    <rect x=""14"" y=""83"" width=""7"" height=""7"" rx=""1"" fill=""$($p.langCol)""/>")
            [void]$cardSb.AppendLine("    <text class=""meta"" x=""26"" y=""90"" fill=""$($t.ink)"">$langEsc</text>")
            [void]$cardSb.AppendLine("    <text class=""meta"" x=""112"" y=""90"" fill=""$($p.branchCol)"">git:$branchEsc</text>")
            [void]$cardSb.AppendLine("    <rect x=""288"" y=""79"" width=""52"" height=""15"" rx=""2"" fill=""$($t.inset)"" stroke=""$($t.border)"" stroke-width=""1""/>")
            [void]$cardSb.AppendLine("    <text class=""tag-txt"" x=""314"" y=""90"" text-anchor=""middle"" fill=""$($p.accent)"">$($p.tag1)</text>")
            [void]$cardSb.AppendLine("    <rect x=""345"" y=""79"" width=""53"" height=""15"" rx=""2"" fill=""$($t.inset)"" stroke=""$($t.border)"" stroke-width=""1""/>")
            [void]$cardSb.AppendLine("    <text class=""tag-txt"" x=""371"" y=""90"" text-anchor=""middle"" fill=""$($t.muted)"">$($p.tag2)</text>")
        }
        [void]$cardSb.AppendLine("  </g>")
    }

    return @"
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 880 330" width="880" height="330" role="img" aria-label="cthanhdev Featured Projects Linux Git Terminal ($ThemeName)">
  <defs>
    <style>
      .bg { fill: $($t.inset); }
      .bar { fill: $($t.card); }
      .border { fill: none; stroke: $($t.border); stroke-width: 1; }
      .sep-line { stroke: $($t.border); stroke-width: 1; }
      .corner { fill: none; stroke: $($t.cyan); stroke-width: 2; }
      .title { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 11px; fill: $($t.muted); }
      .sub-cmd { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 10px; fill: $($t.muted); letter-spacing: 0.03em; }
      .perm { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 9.5px; fill: $($t.muted); }
      .status-lbl { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 9.5px; font-weight: 700; letter-spacing: 0.05em; }
      .repo-name { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 13px; font-weight: 700; }
      .desc { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 10.5px; fill: $($t.muted); }
      .meta { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 10px; }
      .tag-txt { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 8.5px; font-weight: 700; letter-spacing: 0.05em; }
      .prompt { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 11.5px; fill: $($t.green); font-weight: 600; }
      .cmd { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 11.5px; fill: $($t.muted); }
      .cursor { fill: $($t.cyan); animation: blink 1.05s steps(1, end) infinite; }
      .live-dot { animation: pulseDot 1.6s ease-in-out infinite; }
      @keyframes blink { 0%, 49% { opacity: 1; } 50%, 100% { opacity: 0; } }
      @keyframes pulseDot { 0%, 100% { opacity: 1; } 50% { opacity: 0.3; } }
      @media (prefers-reduced-motion: reduce) {
        .cursor, .live-dot { animation: none; opacity: 1; }
      }
    </style>
  </defs>

  <rect class="bg" width="880" height="330" rx="4"/>
  <rect class="bar" x="0.5" y="0.5" width="879" height="34" rx="4"/>
  <rect class="bar" x="0.5" y="18" width="879" height="16"/>
  <line class="sep-line" x1="0" y1="34" x2="880" y2="34"/>
  <rect class="border" x="0.5" y="0.5" width="879" height="329" rx="4"/>
  <path class="corner" d="M12 2 H2 V12 M868 2 H878 V12 M2 318 V328 H12 M878 318 V328 H868"/>

  <!-- 3 square pixel dots -->
  <rect x="16" y="13" width="7" height="7" rx="1" fill="$red"/>
  <rect x="28" y="13" width="7" height="7" rx="1" fill="$amber"/>
  <rect x="40" y="13" width="7" height="7" rx="1" fill="$($t.green)"/>

  <text class="title" x="62" y="21">cthanhdev@quantum:~/projects$ ls -la &amp;&amp; git branch -v</text>
  <text class="title" x="860" y="21" text-anchor="end">THEME: $themeUpper</text>

  <!-- Linux directory summary line -->
  <text class="sub-cmd" x="22" y="57">total 4 $CH_MIDDOT // FEATURED_PROJECTS $CH_MIDDOT HEAD $CH_ARROW main [ACTIVE: 3 | OPEN_SLOT: 1]</text>
  <text class="sub-cmd" x="858" y="57" text-anchor="end" fill="$($t.cyan)">[EDIT PLACEHOLDERS IN GENERATOR]</text>

$($cardSb.ToString().TrimEnd())

  <line class="sep-line" x1="20" y1="298" x2="860" y2="298" stroke-dasharray="4 4"/>
  <text class="prompt" x="20" y="317">cthanhdev@quantum:~/projects$</text>
  <text class="cmd" x="232" y="317">git status --short</text>
  <rect class="cursor" x="366" y="306" width="8" height="13" rx="0"/>
  <text class="sub-cmd" x="860" y="317" text-anchor="end">branch: main $CH_MIDDOT clean</text>
</svg>
"@
}

function Get-ColouredIconSvg {
    param(
        [string]$FileName,
        [string]$Prefix,
        [int]$Size,
        [string]$FallbackViewBox = "0 0 100 100"
    )
    $path = Join-Path (Join-Path $PSScriptRoot "coloured-icons") $FileName
    $raw = [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8)
    # Remove XML declaration / comments if present
    $raw = [regex]::Replace($raw, '^\s*<\?xml[^>]*\?>', '')
    $raw = [regex]::Replace($raw, '<!--.*?-->', '', [System.Text.RegularExpressions.RegexOptions]::Singleline)
    $vbMatch = [regex]::Match($raw, 'viewBox="([^"]+)"')
    $vb = if ($vbMatch.Success) { $vbMatch.Groups[1].Value } else { $FallbackViewBox }

    $inner = [regex]::Replace($raw, '^\s*<svg[^>]*>', '')
    $inner = [regex]::Replace($inner, '</svg>\s*$', '')

    # Strip Inkscape / Sodipodi editor metadata & undeclared namespace attributes
    $inner = [regex]::Replace($inner, '(?s)<metadata\b[^>]*>.*?</metadata>', '')
    $inner = [regex]::Replace($inner, '(?s)<sodipodi:namedview\b[^>]*/>', '')
    $inner = [regex]::Replace($inner, '(?s)<sodipodi:namedview\b[^>]*>.*?</sodipodi:namedview>', '')
    $inner = [regex]::Replace($inner, '\s+(?:sodipodi|inkscape|dc|cc|rdf|xlink):[A-Za-z0-9_-]+="[^"]*"', '')

    # Namespace all IDs / url(#...) / href="#..." to prevent collisions
    $idMatches = [regex]::Matches($inner, 'id="([^"]+)"')
    $seen = @{}
    foreach ($m in $idMatches) {
        $oldId = $m.Groups[1].Value
        if (-not $seen.ContainsKey($oldId)) {
            $seen[$oldId] = $true
            $newId = "${Prefix}_${oldId}"
            $escOld = [regex]::Escape($oldId)
            $inner = [regex]::Replace($inner, "id=""$escOld""", "id=""$newId""")
            $inner = [regex]::Replace($inner, "url\(#$escOld\)", "url(#$newId)")
            $inner = [regex]::Replace($inner, "href=""#$escOld""", "href=""#$newId""")
        }
    }
    return "<svg x=""6"" y=""6"" width=""$Size"" height=""$Size"" viewBox=""$vb"" preserveAspectRatio=""xMidYMid meet"">$inner</svg>"
}

function Build-TechStackSvg {
    param([string]$ThemeName)
    $t = $Themes[$ThemeName]
    $themeUpper = $ThemeName.ToUpper()
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    $badgeBg = if ($ThemeName -eq "dark") { "#F8FAFC" } else { "#FFFFFF" }
    $badgeBorder = if ($ThemeName -eq "dark") { "#93C5FD" } else { "#60A5FA" }
    $starCol = if ($ThemeName -eq "dark") { "#BAE6FD" } else { "#93C5FD" }
    $shipBody = if ($ThemeName -eq "dark") { "#F8FAFC" } else { "#1E3A5F" }
    $shipWing = $t.cyan
    $laserCol = if ($ThemeName -eq "dark") { "#F8FAFC" } else { "#2563EB" }
    $laserGlow = $t.cyan

    # 9 icons sourced directly from https://github.com/dheereshag/coloured-icons
    $items = @(
        @{ id = "java";     label = "JAVA";   file = "java.svg";       vb = "0 0 256 346" }
        @{ id = "spring";   label = "SPRING"; file = "spring.svg";     vb = "0 0 767.8 768" }
        @{ id = "python";   label = "PYTHON"; file = "python.svg";     vb = "0 0 256 255" }
        @{ id = "postgres"; label = "PSQL";   file = "postgresql.svg"; vb = "0 0 256 264" }
        @{ id = "docker";   label = "DOCKER"; file = "docker.svg";     vb = "20.7 244.9 600.3 154.7" }
        @{ id = "github";   label = "GITHUB"; file = "github.svg";     vb = "0 0 98 96" }
        @{ id = "linux";    label = "ARCH";   file = "archlinux.svg";  vb = "0 0 100 100" }
        @{ id = "bash";     label = "BASH";   file = "bash.svg";       vb = "0 0 100 100" }
        @{ id = "vscode";   label = "VSCODE"; file = "vscode.svg";     vb = "0 0 128 128" }
    )

    $count = $items.Count
    $durS = 9.9
    $laneSpacing = 88
    $startCenterX = 88
    $badgeSize = 46
    $iconSize = 34
    $targetBaseY = 58
    $halfBadge = $badgeSize / 2

    # Crisp pixel starfield background
    $stars = @(
        @(42,58,2), @(118,84,2), @(204,52,2), @(290,96,2), @(378,60,2),
        @(464,88,2), @(548,54,2), @(638,94,2), @(724,62,2), @(812,86,2),
        @(74,148,2), @(162,172,2), @(248,136,2), @(342,168,2), @(428,142,2),
        @(518,176,2), @(604,138,2), @(692,166,2), @(784,144,2), @(842,188,2)
    )
    $starsSb = New-Object System.Text.StringBuilder
    for ($si = 0; $si -lt $stars.Count; $si++) {
        $st = $stars[$si]
        $sd = (($si % 5) * 0.45).ToString("0.00", $inv)
        [void]$starsSb.AppendLine("  <rect class=""star"" style=""animation-delay:${sd}s;"" x=""$($st[0])"" y=""$($st[1])"" width=""$($st[2])"" height=""$($st[2])"" fill=""$starCol""/>")
    }

    # Build ship keyframe path sweeping smoothly across all 9 lanes (0..8)
    $shipKfSb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $count; $i++) {
        $cx = $startCenterX + $i * $laneSpacing
        $pArrive = ((($i * 1.0 + 0.30) / $durS) * 100.0).ToString("0.00", $inv)
        $pHold   = ((($i * 1.0 + 0.72) / $durS) * 100.0).ToString("0.00", $inv)
        [void]$shipKfSb.AppendLine("        ${pArrive}% { transform: translateX(${cx}px); }")
        [void]$shipKfSb.AppendLine("        ${pHold}% { transform: translateX(${cx}px); }")
    }

    # Build 9 falling target icons + pixel explosion bursts synced with ship hits
    $targetsSb = New-Object System.Text.StringBuilder
    $cssAnimSb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $count; $i++) {
        $item = $items[$i]
        $cx = $startCenterX + $i * $laneSpacing
        $bx = $cx - $halfBadge
        $iconXml = Get-ColouredIconSvg -FileName $item.file -Prefix "ci_${ThemeName}_$($item.id)" -Size $iconSize -FallbackViewBox $item.vb

        # Timing: target i falls continuously and gets HIT right at tHit = i*1.0 + 0.56s
        $tHit    = $i * 1.0 + 0.56
        $pPre    = ([Math]::Max(0.0, (($tHit - 0.12) / $durS) * 100.0)).ToString("0.00", $inv)
        $pHit    = (($tHit / $durS) * 100.0).ToString("0.00", $inv)
        $pBoom   = ((($tHit + 0.24) / $durS) * 100.0).ToString("0.00", $inv)
        $pReset  = ([Math]::Min(99.5, (($tHit + 0.32) / $durS) * 100.0)).ToString("0.00", $inv)
        $pBack   = ([Math]::Min(99.9, (($tHit + 0.65) / $durS) * 100.0)).ToString("0.00", $inv)

        [void]$cssAnimSb.AppendLine(@"
      @keyframes targetFall_$i {
        0%       { transform: translateY(0px) scale(1); opacity: 1; }
        ${pPre}% { transform: translateY(56px) scale(1); opacity: 1; }
        ${pHit}% { transform: translateY(62px) scale(1.16); opacity: 1; }
        ${pBoom}% { transform: translateY(62px) scale(0.05); opacity: 0; }
        ${pReset}% { transform: translateY(-10px) scale(0.9); opacity: 0; }
        ${pBack}% { transform: translateY(0px) scale(1); opacity: 1; }
        100%     { transform: translateY(0px) scale(1); opacity: 1; }
      }
      @keyframes sparkPop_$i {
        0%, ${pPre}% { opacity: 0; transform: scale(0.2); }
        ${pHit}%     { opacity: 1; transform: scale(1); }
        ${pBoom}%    { opacity: 0; transform: scale(2.2); }
        100%         { opacity: 0; transform: scale(0.2); }
      }
      .t-drop-$i { transform-box: fill-box; transform-origin: center; animation: targetFall_$i ${durS}s linear infinite; }
      .t-boom-$i { transform-box: fill-box; transform-origin: center; animation: sparkPop_$i ${durS}s ease-out infinite; }
"@)

        $boomY = $targetBaseY + 62 + $halfBadge
        [void]$targetsSb.AppendLine("  <g transform=""translate($bx, $targetBaseY)"">")
        [void]$targetsSb.AppendLine("    <g class=""t-drop-$i"">")
        [void]$targetsSb.AppendLine("      <rect width=""$badgeSize"" height=""$badgeSize"" rx=""8"" fill=""$badgeBg"" stroke=""$badgeBorder"" stroke-width=""1.2""/>")
        [void]$targetsSb.AppendLine("      $iconXml")
        [void]$targetsSb.AppendLine("      <text class=""t-lbl"" x=""$halfBadge"" y=""57"" text-anchor=""middle"">$($item.label)</text>")
        [void]$targetsSb.AppendLine("    </g>")
        [void]$targetsSb.AppendLine("  </g>")
        # 4-pixel pastel explosion burst at hit point
        [void]$targetsSb.AppendLine("  <g transform=""translate($cx, $boomY)"">")
        [void]$targetsSb.AppendLine("    <g class=""t-boom-$i"">")
        [void]$targetsSb.AppendLine("      <rect x=""-14"" y=""-14"" width=""5"" height=""5"" fill=""$($t.cyan)""/>")
        [void]$targetsSb.AppendLine("      <rect x=""9"" y=""-14"" width=""5"" height=""5"" fill=""$($t.ink)""/>")
        [void]$targetsSb.AppendLine("      <rect x=""-14"" y=""9"" width=""5"" height=""5"" fill=""$($t.blue)""/>")
        [void]$targetsSb.AppendLine("      <rect x=""9"" y=""9"" width=""5"" height=""5"" fill=""$($t.cyan)""/>")
        [void]$targetsSb.AppendLine("    </g>")
        [void]$targetsSb.AppendLine("  </g>")
    }

    return @"
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 880 270" width="880" height="270" role="img" aria-label="cthanhdev Tech Stack Space Shooter ($ThemeName)">
  <defs>
    <style>
      .bg { fill: $($t.inset); }
      .bar { fill: $($t.card); }
      .border { fill: none; stroke: $($t.border); stroke-width: 1; }
      .sep-line { stroke: $($t.border); stroke-width: 1; }
      .corner { fill: none; stroke: $($t.cyan); stroke-width: 2; }
      .title { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 10.5px; fill: $($t.muted); letter-spacing: 0.04em; }
      .hud { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 9.5px; fill: $($t.cyan); font-weight: 700; letter-spacing: 0.06em; }
      .t-lbl { font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 8.5px; font-weight: 700; fill: $($t.muted); letter-spacing: 0.06em; }
      .star { opacity: 0.3; animation: twinkle 2.4s ease-in-out infinite; }
      .ship-lane { animation: shipMove ${durS}s ease-in-out infinite; }
      .laser-bolt { animation: laserFire 1.0s linear infinite; }
      .thruster { animation: thrust 0.28s steps(2, end) infinite; }
      @keyframes twinkle {
        0%, 100% { opacity: 0.18; }
        50% { opacity: 0.72; }
      }
      @keyframes shipMove {
        0% { transform: translateX(88px); }
$($shipKfSb.ToString().TrimEnd())
        100% { transform: translateX(88px); }
      }
      @keyframes laserFire {
        0%, 36% { transform: translateY(0px); opacity: 0; }
        40%     { transform: translateY(0px); opacity: 1; }
        60%     { transform: translateY(-96px); opacity: 1; }
        64%, 100% { transform: translateY(-102px); opacity: 0; }
      }
      @keyframes thrust {
        0% { transform: scaleY(0.7); opacity: 0.65; }
        100% { transform: scaleY(1.25); opacity: 1; }
      }
$($cssAnimSb.ToString().TrimEnd())
      @media (prefers-reduced-motion: reduce) {
        .ship-lane { animation: none; transform: translateX(440px); }
        .laser-bolt, .star, .thruster { animation: none; opacity: 0; }
        .star { opacity: 0.3; }
        .t-drop-0, .t-drop-1, .t-drop-2, .t-drop-3, .t-drop-4, .t-drop-5, .t-drop-6, .t-drop-7, .t-drop-8 { animation: none; transform: translateY(20px); opacity: 1; }
        .t-boom-0, .t-boom-1, .t-boom-2, .t-boom-3, .t-boom-4, .t-boom-5, .t-boom-6, .t-boom-7, .t-boom-8 { animation: none; opacity: 0; }
      }
    </style>
  </defs>

  <rect class="bg" width="880" height="270" rx="4"/>
  <rect class="bar" x="0.5" y="0.5" width="879" height="34" rx="4"/>
  <rect class="bar" x="0.5" y="18" width="879" height="16"/>
  <line class="sep-line" x1="0" y1="34" x2="880" y2="34"/>
  <rect class="border" x="0.5" y="0.5" width="879" height="269" rx="4"/>
  <path class="corner" d="M12 2 H2 V12 M868 2 H878 V12 M2 258 V268 H12 M878 258 V268 H868"/>

  <!-- Header bar -->
  <rect x="16" y="13" width="7" height="7" rx="1" fill="$($t.red)"/>
  <rect x="28" y="13" width="7" height="7" rx="1" fill="$($t.amber)"/>
  <rect x="40" y="13" width="7" height="7" rx="1" fill="$($t.green)"/>
  <text class="title" x="62" y="21">cthanhdev@quantum:~/arcade$ ./stack_invaders --source=coloured-icons</text>
  <text class="hud" x="760" y="21" text-anchor="end">WAVE: 01 $CH_MIDDOT SCORE: 0900</text>
  <text class="title" x="860" y="21" text-anchor="end">$themeUpper</text>

  <!-- Twinkling pixel stars -->
$($starsSb.ToString().TrimEnd())

  <!-- Subtle bottom floor guide line -->
  <line class="sep-line" x1="28" y1="252" x2="852" y2="252" stroke-dasharray="4 6" opacity="0.5"/>

  <!-- Falling coloured-icons targets + pixel bursts -->
$($targetsSb.ToString().TrimEnd())

  <!-- Player pixel fighter ship + synced nose laser -->
  <g transform="translate(0, 224)">
    <g class="ship-lane">
      <!-- Laser bolt firing straight from nose cannon -->
      <rect class="laser-bolt" x="-2" y="-14" width="4" height="16" rx="1" fill="$laserCol" stroke="$laserGlow" stroke-width="0.8"/>
      <!-- Fighter ship sprite (pixel art, pastel sky-blue & white) -->
      <rect x="-2" y="-12" width="4" height="8" fill="$shipBody"/>
      <rect x="-6" y="-6" width="12" height="10" fill="$shipBody"/>
      <rect x="-14" y="0" width="28" height="8" fill="$shipWing"/>
      <rect x="-18" y="4" width="6" height="8" fill="$shipBody"/>
      <rect x="12" y="4" width="6" height="8" fill="$shipBody"/>
      <rect x="-3" y="-2" width="6" height="5" fill="$($t.inset)"/>
      <!-- Engine thruster flame -->
      <rect class="thruster" x="-4" y="10" width="8" height="9" rx="1" fill="$($t.cyan)"/>
    </g>
  </g>
</svg>
"@
}

foreach ($name in @("dark", "light")) {
    $heroPath      = Join-Path $OutDir "quantum-hero-$name.svg"
    $circuitPath   = Join-Path $OutDir "quantum-circuit-$name.svg"
    $wavePath      = Join-Path $OutDir "quantum-wave-$name.svg"
    $whoamiPath    = Join-Path $OutDir "quantum-whoami-$name.svg"
    $eduPath       = Join-Path $OutDir "quantum-education-$name.svg"
    $projectsPath  = Join-Path $OutDir "quantum-projects-$name.svg"
    $techstackPath = Join-Path $OutDir "quantum-techstack-$name.svg"

    [System.IO.File]::WriteAllText($heroPath,      (Build-HeroSvg -ThemeName $name), $Utf8NoBom)
    [System.IO.File]::WriteAllText($circuitPath,   (Build-CircuitSvg -ThemeName $name), $Utf8NoBom)
    [System.IO.File]::WriteAllText($wavePath,      (Build-WaveDividerSvg -ThemeName $name), $Utf8NoBom)
    [System.IO.File]::WriteAllText($whoamiPath,    (Build-WhoamiSvg -ThemeName $name), $Utf8NoBom)
    [System.IO.File]::WriteAllText($eduPath,       (Build-EducationSvg -ThemeName $name), $Utf8NoBom)
    [System.IO.File]::WriteAllText($projectsPath,  (Build-ProjectsSvg -ThemeName $name), $Utf8NoBom)
    [System.IO.File]::WriteAllText($techstackPath, (Build-TechStackSvg -ThemeName $name), $Utf8NoBom)
}

Write-Output "Generated 14 Quantum SVG blocks in $OutDir"
