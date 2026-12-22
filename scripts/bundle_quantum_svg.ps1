# Bundles all Quantum ASCII SVG blocks + roxy_character.svg into a single unified SVG
# per theme (dark & light) with zero CSS class / @keyframes / ID collisions.

$ErrorActionPreference = "Stop"

$RootDir = Split-Path -Parent $PSScriptRoot
$AssetsDir = Join-Path $RootDir "assets"
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Scope-SvgBlock {
    param(
        [string]$FilePath,
        [string]$Prefix,
        [double]$X,
        [double]$Y,
        [double]$Width,
        [double]$Height
    )
    $raw = [System.IO.File]::ReadAllText($FilePath, [System.Text.Encoding]::UTF8)

    # Extract viewBox from source SVG
    $vbMatch = [regex]::Match($raw, 'viewBox="([^"]+)"')
    $viewBox = if ($vbMatch.Success) { $vbMatch.Groups[1].Value } else { "0 0 $Width $Height" }

    # Strip XML declaration / comments and outer <svg ...> / </svg>
    $inner = [regex]::Replace($raw, '^\s*<\?xml[^>]*\?>\s*', '')
    $inner = [regex]::Replace($inner, '^\s*<svg[^>]*>', '')
    $inner = [regex]::Replace($inner, '</svg>\s*$', '')

    # 1. Namespace all id="..." and matching url(#...) / href="#..."
    $idSet = @{}
    foreach ($m in [regex]::Matches($inner, 'id="([^"]+)"')) {
        $oldId = $m.Groups[1].Value
        if (-not $idSet.ContainsKey($oldId)) {
            $idSet[$oldId] = $true
            $newId = "${Prefix}_${oldId}"
            $esc = [regex]::Escape($oldId)
            $inner = [regex]::Replace($inner, "id=""$esc""", "id=""$newId""")
            $inner = [regex]::Replace($inner, "url\(#$esc\)", "url(#$newId)")
            $inner = [regex]::Replace($inner, "href=""#$esc""", "href=""#$newId""")
        }
    }

    # 2. Scope CSS <style> block: class names (.foo -> .Prefix_foo) and @keyframes names
    $styleMatch = [regex]::Match($inner, '(?s)<style>(.*?)</style>')
    if ($styleMatch.Success) {
        $css = $styleMatch.Groups[1].Value

        # Collect @keyframes names
        $kfSet = @{}
        foreach ($m in [regex]::Matches($css, '@keyframes\s+([A-Za-z_][A-Za-z0-9_-]*)')) {
            $kf = $m.Groups[1].Value
            if (-not $kfSet.ContainsKey($kf)) { $kfSet[$kf] = $true }
        }

        # Collect CSS class selectors (avoid matching decimal numbers like 0.5 or .45s)
        $clsSet = @{}
        foreach ($m in [regex]::Matches($css, '(?<![0-9A-Za-z_-])\.([A-Za-z_][A-Za-z0-9_-]*)')) {
            $cls = $m.Groups[1].Value
            if (-not $clsSet.ContainsKey($cls)) { $clsSet[$cls] = $true }
        }

        # Prefix @keyframes definitions and animation references
        foreach ($kf in ($kfSet.Keys | Sort-Object Length -Descending)) {
            $esc = [regex]::Escape($kf)
            $css = [regex]::Replace($css, "\b$esc\b", "${Prefix}_${kf}")
        }

        # Prefix CSS class selectors
        foreach ($cls in ($clsSet.Keys | Sort-Object Length -Descending)) {
            $esc = [regex]::Escape($cls)
            $css = [regex]::Replace($css, "(?<![0-9A-Za-z_-])\.$esc(?![0-9A-Za-z_-])", ".${Prefix}_${cls}")
        }

        # Replace <style> content safely
        $inner = $inner.Substring(0, $styleMatch.Groups[1].Index) + $css + $inner.Substring($styleMatch.Groups[1].Index + $styleMatch.Groups[1].Length)

        # Prefix matching class="" attributes in the markup
        $inner = [regex]::Replace($inner, 'class="([^"]+)"', {
            param($cm)
            $tokens = $cm.Groups[1].Value -split '\s+'
            $newTokens = foreach ($tok in $tokens) {
                if ($clsSet.ContainsKey($tok)) { "${Prefix}_${tok}" } else { $tok }
            }
            return 'class="' + ($newTokens -join ' ') + '"'
        })
    }

    return "  <svg x=""$X"" y=""$Y"" width=""$Width"" height=""$Height"" viewBox=""$viewBox"" preserveAspectRatio=""xMidYMid meet"">`n$inner`n  </svg>"
}

function Build-UnifiedSvg {
    param([string]$ThemeName)

    $canvasBg = if ($ThemeName -eq "dark") { "#0F172A" } else { "#FFFFFF" }
    $roxyPath = Join-Path $AssetsDir "witch_character_clean.svg"

    $sections = @(
        @{ name = "hero";      file = "quantum-hero-$ThemeName.svg";      x = 0;   y = 0;    w = 880; h = 288 }
        @{ name = "wave1";     file = "quantum-wave-$ThemeName.svg";      x = 0;   y = 298;  w = 880; h = 42  }
        @{ name = "whoami";    file = "quantum-whoami-$ThemeName.svg";    x = 0;   y = 350;  w = 576; h = 282 }
        @{ name = "circuit";   file = "quantum-circuit-$ThemeName.svg";   x = 0;   y = 642;  w = 880; h = 140 }
        @{ name = "techstack"; file = "quantum-techstack-$ThemeName.svg"; x = 0;   y = 792;  w = 880; h = 270 }
        @{ name = "education"; file = "quantum-education-$ThemeName.svg"; x = 0;   y = 1072; w = 880; h = 250 }
        @{ name = "projects";  file = "quantum-projects-$ThemeName.svg";  x = 0;   y = 1332; w = 880; h = 330 }
        @{ name = "wave2";     file = "quantum-wave-$ThemeName.svg";      x = 0;   y = 1672; w = 880; h = 42  }
    )

    $sb = New-Object System.Text.StringBuilder
    foreach ($s in $sections) {
        $p = Join-Path $AssetsDir $s.file
        $block = Scope-SvgBlock -FilePath $p -Prefix $s.name -X $s.x -Y $s.y -Width $s.w -Height $s.h
        [void]$sb.AppendLine("  <!-- SECTION: $($s.name) -->")
        [void]$sb.AppendLine($block)
        [void]$sb.AppendLine("")
    }

    # Embed Roxy Migurdia pixel vector art seamlessly beside the Git Log Terminal
    $roxyBlock = Scope-SvgBlock -FilePath $roxyPath -Prefix "roxy" -X 602 -Y 350 -Width 258 -Height 282
    [void]$sb.AppendLine("  <!-- SECTION: roxy_character -->")
    [void]$sb.AppendLine($roxyBlock)

    $svg = @"
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 880 1714" width="880" height="1714" role="img" aria-label="cthanhdev — Unified Quantum ASCII Profile ($ThemeName)">
  <rect width="880" height="1714" fill="$canvasBg" rx="6"/>
$($sb.ToString().TrimEnd())
</svg>
"@

    $outPath = Join-Path $AssetsDir "cthanhdev-profile-$ThemeName.svg"
    [System.IO.File]::WriteAllText($outPath, $svg, $Utf8NoBom)
    $kb = [math]::Round((Get-Item $outPath).Length / 1KB, 2)
    Write-Output "Bundled $outPath -> $kb KB"
}

Build-UnifiedSvg -ThemeName "dark"
Build-UnifiedSvg -ThemeName "light"
