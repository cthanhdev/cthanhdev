"""Generate Quantum ASCII & Pixel SVG blocks for cthanhdev (Dark + Light themes).

Pure Python 3 standard library only (html, math, pathlib) — ready for GitHub Actions.
Fixes from the original reference PDF:
  1. Uses valid CSS `white-space: pre;` AND `xml:space="preserve"` attribute on `<text>`.
  2. Renders `CTHANHDEV` wordmark as crisp `<rect>` pixel geometry (no font width drift).
  3. Uses subtle glow (`stdDeviation="1.5"`) matching `education_card.svg`.
"""

import html
import math
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT_DIR / "assets"
OUT_DIR.mkdir(parents=True, exist_ok=True)

DENSITY = " .░▒▓█"

THEMES = {
    "dark": {
        "bg": "#0D1117",
        "inset": "#010409",
        "card": "#161B22",
        "border": "#30363D",
        "ink": "#E6EDF3",
        "muted": "#8B949E",
        "subtle": "#30363D",
        "cyan": "#00F2FE",
        "violet": "#A371F7",
        "green": "#3FB950",
        "h_flash": "#003840",
    },
    "light": {
        "bg": "#FFFFFF",
        "inset": "#EFF2F5",
        "card": "#F6F8FA",
        "border": "#D0D7DE",
        "ink": "#1F2328",
        "muted": "#57606A",
        "subtle": "#B6C2CF",
        "cyan": "#006B7D",
        "violet": "#6E40C9",
        "green": "#1A7F37",
        "h_flash": "#D4EEF3",
    },
}

PIXEL_GLYPHS = {
    "C": ["0111", "1000", "1000", "1000", "0111"],
    "T": ["11111", "00100", "00100", "00100", "00100"],
    "H": ["1001", "1001", "1111", "1001", "1001"],
    "A": ["0110", "1001", "1111", "1001", "1001"],
    "N": ["10001", "11001", "10101", "10011", "10001"],
    "D": ["1110", "1001", "1001", "1001", "1110"],
    "E": ["1111", "1000", "1110", "1000", "1111"],
    "V": ["10001", "10001", "10001", "01010", "00100"],
}


def build_pixel_wordmark(word: str, ox: int, oy: int, cell: int, primary: str, accent: str) -> str:
    rects = []
    col = 0
    for idx, ch in enumerate(word):
        rows = PIXEL_GLYPHS[ch]
        fill = accent if idx >= len(word) - 3 else primary
        for r, row in enumerate(rows):
            for c, bit in enumerate(row):
                if bit == "1":
                    px = ox + (col + c) * cell
                    py = oy + r * cell
                    rects.append(
                        f'  <rect x="{px}" y="{py}" width="{cell - 1}" height="{cell - 1}" rx="1" fill="{fill}"/>'
                    )
        col += len(rows[0]) + 1
    return "\n".join(rects)


def render_bloch_lines(frame_idx: int, total_frames: int, cols: int = 35, rows: int = 15) -> list[str]:
    grid = [[" " for _ in range(cols)] for _ in range(rows)]
    depth = [[-9.0 for _ in range(cols)] for _ in range(rows)]
    phi_rot = 2.0 * math.pi * (frame_idx / total_frames)
    tilt = 0.35

    def plot(px: float, py: float, pz: float, ch: str) -> None:
        rx = px * math.cos(phi_rot) + pz * math.sin(phi_rot)
        rz = -px * math.sin(phi_rot) + pz * math.cos(phi_rot)
        ry = py * math.cos(tilt) - rz * math.sin(tilt)
        rz2 = py * math.sin(tilt) + rz * math.cos(tilt)
        cx = int(round(cols / 2 + rx * 12.6))
        cy = int(round(rows / 2 - ry * 5.8))
        if 0 <= cx < cols and 0 <= cy < rows and rz2 >= depth[cy][cx]:
            depth[cy][cx] = rz2
            grid[cy][cx] = ch

    for lat_deg in (-55, 0, 55):
        lat = math.radians(lat_deg)
        rad, yy = math.cos(lat), math.sin(lat)
        ch = "═" if lat_deg == 0 else "·"
        for s in range(48):
            a = 2.0 * math.pi * s / 48
            plot(rad * math.cos(a), yy, rad * math.sin(a), ch)

    for lon_deg in (0, 90):
        lon = math.radians(lon_deg)
        for s in range(38):
            tt = 2.0 * math.pi * s / 38
            plot(math.cos(tt) * math.cos(lon), math.sin(tt), math.cos(tt) * math.sin(lon), ":")

    for k in range(-10, 11):
        plot(0, k / 10.0, 0, "|")
    plot(0, 1.15, 0, "0")
    plot(0, -1.15, 0, "1")

    theta = 0.65 + 0.35 * math.sin(phi_rot)
    vx = math.sin(theta) * math.cos(phi_rot * 1.5)
    vy = math.cos(theta)
    vz = math.sin(theta) * math.sin(phi_rot * 1.5)
    for step in range(1, 11):
        f = step / 10.0
        plot(vx * f, vy * f, vz * f, "▓" if step < 10 else "█")

    return ["".join(row) for row in grid]


def render_wave_lines(frame_idx: int, total_frames: int, cols: int = 104, offsets: tuple[float, ...] = (-0.7, 0.7)) -> list[str]:
    phase = 2.0 * math.pi * (frame_idx / total_frames)
    rows = []
    for y_off in offsets:
        line = []
        for x in range(cols):
            dx1 = (x - cols * 0.28) * 0.26
            dx2 = (x - cols * 0.72) * 0.26
            r1 = math.hypot(dx1, y_off)
            r2 = math.hypot(dx2, y_off)
            amp = 0.5 * (math.sin(r1 - phase) + math.sin(r2 - phase))
            norm = max(0.0, min(1.0, (amp + 1.0) / 2.0))
            idx = min(len(DENSITY) - 1, int(norm * len(DENSITY)))
            line.append(DENSITY[idx])
        rows.append("".join(line))
    return rows


def build_hero_svg(theme_name: str, frames: int = 24, duration_s: float = 2.0) -> str:
    t = THEMES[theme_name]
    dt = duration_s / frames
    pct_off = 100.0 / frames
    wordmark_xml = build_pixel_wordmark("CTHANHDEV", 318, 68, 11, t["ink"], t["cyan"])

    frame_groups = []
    for i in range(frames):
        delay = -((frames - i) % frames) * dt
        bloch = render_bloch_lines(i, frames)
        waves = render_wave_lines(i, frames, cols=104)
        bloch_xml = "\n".join(
            f'    <text class="ascii-cyan" xml:space="preserve" x="26" y="{62 + r * 12}">{html.escape(line)}</text>'
            for r, line in enumerate(bloch)
        )
        wave_xml = "\n".join(
            f'    <text class="wave" xml:space="preserve" x="24" y="{260 + r * 14}">{html.escape(line)}</text>'
            for r, line in enumerate(waves)
        )
        frame_groups.append(
            f'  <g class="frame" style="animation-delay:{delay:.3f}s;">\n{bloch_xml}\n{wave_xml}\n  </g>'
        )

    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 880 288" width="880" height="288" role="img" aria-label="cthanhdev Quantum ASCII Bloch Sphere Hero ({theme_name})">
  <defs>
    <style>
      .bg {{ fill: {t['inset']}; }}
      .frame-border {{ fill: none; stroke: {t['border']}; stroke-width: 1; }}
      .corner {{ fill: none; stroke: {t['cyan']}; stroke-width: 2; }}
      .divider {{ stroke: {t['border']}; stroke-width: 1; stroke-dasharray: 4 4; }}
      .meta {{ font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 10px; fill: {t['muted']}; letter-spacing: 0.04em; }}
      .ascii-cyan {{ font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 10.5px; fill: {t['cyan']}; white-space: pre; }}
      .tag {{ font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 11.5px; fill: {t['violet']}; font-weight: 600; letter-spacing: 0.03em; }}
      .sub {{ font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 11px; fill: {t['muted']}; }}
      .status {{ font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 11px; fill: {t['green']}; font-weight: 500; }}
      .wave {{ font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 13px; fill: {t['cyan']}; opacity: 0.85; white-space: pre; }}
      .pill-bg {{ fill: {t['card']}; stroke: {t['border']}; stroke-width: 1; }}
      .frame {{ opacity: 0; animation: showFrame {duration_s:.2f}s steps(1, end) infinite; }}
      @keyframes showFrame {{
        0% {{ opacity: 1; }}
        {pct_off:.4f}% {{ opacity: 0; }}
        100% {{ opacity: 0; }}
      }}
      @media (prefers-reduced-motion: reduce) {{
        .frame {{ animation: none; opacity: 0; }}
        .frame:first-of-type {{ opacity: 1; }}
      }}
    </style>
  </defs>

  <rect class="bg" width="880" height="288" rx="4"/>
  <rect class="frame-border" x="0.5" y="0.5" width="879" height="287" rx="4"/>
  <path class="corner" d="M12 2 H2 V12 M868 2 H878 V12 M2 276 V286 H12 M878 276 V286 H868"/>

  <text class="meta" x="24" y="24">SYS://BLOCH_SPHERE_3D.SVG · |ψ⟩ = cos(θ/2)|0⟩ + e^(iφ)sin(θ/2)|1⟩</text>
  <text class="meta" x="856" y="24" text-anchor="end">THEME: {theme_name.upper()} · {frames}F / {duration_s:.1f}s</text>

  <line class="divider" x1="286" y1="38" x2="286" y2="236"/>
  <line class="divider" x1="24" y1="242" x2="856" y2="242"/>

{wordmark_xml}

  <text class="tag" x="318" y="156">[ JAVA ⊕ SPRING BOOT ⊕ SQL ⊕ DATA ]</text>
  <text class="sub" x="318" y="180">cthanhdev // Backend &amp; Data Engineer · HCMCOU</text>

  <rect class="pill-bg" x="318" y="198" width="328" height="26" rx="2"/>
  <text class="status" x="330" y="215">● PULSE: ONLINE  |  WAVE: ░▒▓█ INTERFERENCE</text>

{chr(10).join(frame_groups)}
</svg>
"""


def build_circuit_svg(theme_name: str) -> str:
    t = THEMES[theme_name]
    glow_def = (
        """    <filter id="glowCyan" x="-60%" y="-60%" width="220%" height="220%">
      <feGaussianBlur stdDeviation="1.5" result="blur"/>
      <feMerge><feMergeNode in="blur"/><feMergeNode in="SourceGraphic"/></feMerge>
    </filter>
    <filter id="glowViolet" x="-60%" y="-60%" width="220%" height="220%">
      <feGaussianBlur stdDeviation="1.5" result="blur"/>
      <feMerge><feMergeNode in="blur"/><feMergeNode in="SourceGraphic"/></feMerge>
    </filter>"""
        if theme_name == "dark"
        else ""
    )
    cf = ' filter="url(#glowCyan)"' if theme_name == "dark" else ""
    vf = ' filter="url(#glowViolet)"' if theme_name == "dark" else ""

    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 880 140" width="880" height="140" role="img" aria-label="Animated Bell-state Quantum Circuit ({theme_name})">
  <defs>
{glow_def}
    <style>
      .bg {{ fill: {t['inset']}; }}
      .frame {{ fill: none; stroke: {t['border']}; stroke-width: 1; }}
      .corner {{ fill: none; stroke: {t['cyan']}; stroke-width: 2; }}
      .wire {{ fill: none; stroke: {t['subtle']}; stroke-width: 1.5; }}
      .wire-active {{ fill: none; stroke: {t['cyan']}; stroke-width: 2; stroke-dasharray: 28 720; stroke-linecap: square; animation: wirePulse 1.6s linear infinite; }}
      .wire-q1 {{ stroke: {t['violet']}; animation-delay: -0.45s; }}
      .cnot-line {{ stroke: {t['violet']}; stroke-width: 2; opacity: 0.45; }}
      .cnot-pulse {{ stroke: {t['violet']}; stroke-width: 2.5; stroke-dasharray: 10 48; animation: verticalPulse 0.9s linear infinite; }}
      .lbl {{ font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 12px; fill: {t['ink']}; }}
      .sub {{ font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 10px; fill: {t['muted']}; letter-spacing: 0.04em; }}
      .gate-h {{ fill: {t['card']}; stroke: {t['cyan']}; stroke-width: 1.5; animation: gateFlash 1.6s ease-in-out infinite; }}
      .gate-m {{ fill: {t['card']}; stroke: {t['green']}; stroke-width: 1.5; }}
      .photon0 {{ fill: {t['cyan']}; animation: travelX 1.6s cubic-bezier(0.35, 0, 0.65, 1) infinite; }}
      .photon1 {{ fill: {t['violet']}; animation: travelX 1.6s cubic-bezier(0.35, 0, 0.65, 1) infinite; animation-delay: -0.45s; }}
      @keyframes wirePulse {{ from {{ stroke-dashoffset: 748; }} to {{ stroke-dashoffset: 0; }} }}
      @keyframes verticalPulse {{ from {{ stroke-dashoffset: 58; opacity: 0.25; }} 50% {{ opacity: 1; }} to {{ stroke-dashoffset: 0; opacity: 0.25; }} }}
      @keyframes gateFlash {{ 0%, 24%, 44%, 100% {{ fill: {t['card']}; }} 32% {{ fill: {t['h_flash']}; }} }}
      @keyframes travelX {{ 0% {{ transform: translateX(0px); opacity: 0; }} 8% {{ opacity: 1; }} 90% {{ opacity: 1; }} 100% {{ transform: translateX(650px); opacity: 0; }} }}
      @media (prefers-reduced-motion: reduce) {{
        .wire-active, .cnot-pulse, .gate-h, .photon0, .photon1 {{ animation: none; }}
        .photon0 {{ transform: translateX(260px); opacity: 1; }}
        .photon1 {{ transform: translateX(420px); opacity: 1; }}
      }}
    </style>
  </defs>
  <rect class="bg" width="880" height="140" rx="4"/>
  <rect class="frame" x="0.5" y="0.5" width="879" height="139" rx="4"/>
  <path class="corner" d="M10 2 H2 V10 M870 2 H878 V10 M2 130 V138 H10 M878 130 V138 H870"/>
  <text class="sub" x="20" y="21">BELL_STATE_CIRCUIT // |Φ+⟩ = (|00⟩ + |11⟩) / √2</text>
  <text class="sub" x="860" y="21" text-anchor="end">PULSE: 1.6s FAST · {theme_name.upper()}</text>
  <text class="lbl" x="24" y="59">q₀ |0⟩</text>
  <line class="wire" x1="88" y1="55" x2="738" y2="55"/>
  <line class="wire-active" x1="88" y1="55" x2="738" y2="55"/>
  <text class="lbl" x="24" y="105">q₁ |0⟩</text>
  <line class="wire" x1="88" y1="101" x2="738" y2="101"/>
  <line class="wire-active wire-q1" x1="88" y1="101" x2="738" y2="101"/>
  <rect class="gate-h" x="218" y="37" width="36" height="36" rx="2"/>
  <text class="lbl" x="236" y="60" text-anchor="middle" fill="{t['cyan']}" font-weight="700">H</text>
  <text class="sub" x="236" y="29" text-anchor="middle" fill="{t['cyan']}">SUPERPOS</text>
  <line class="cnot-line" x1="398" y1="55" x2="398" y2="101"/>
  <line class="cnot-pulse" x1="398" y1="55" x2="398" y2="101"/>
  <circle cx="398" cy="55" r="5" fill="{t['violet']}"{vf}/>
  <circle cx="398" cy="101" r="13" fill="{t['card']}" stroke="{t['violet']}" stroke-width="1.8"/>
  <line x1="398" y1="90" x2="398" y2="112" stroke="{t['violet']}" stroke-width="1.8"/>
  <line x1="387" y1="101" x2="409" y2="101" stroke="{t['violet']}" stroke-width="1.8"/>
  <text class="sub" x="398" y="128" text-anchor="middle" fill="{t['violet']}">CNOT</text>
  <rect class="gate-m" x="598" y="37" width="36" height="36" rx="2"/>
  <path d="M607 62 A9 9 0 0 1 625 62" fill="none" stroke="{t['green']}" stroke-width="1.5"/>
  <line x1="616" y1="62" x2="623" y2="48" stroke="{t['green']}" stroke-width="1.5"/>
  <rect class="gate-m" x="652" y="83" width="36" height="36" rx="2"/>
  <path d="M661 108 A9 9 0 0 1 679 108" fill="none" stroke="{t['green']}" stroke-width="1.5"/>
  <line x1="670" y1="108" x2="677" y2="94" stroke="{t['green']}" stroke-width="1.5"/>
  <text class="lbl" x="752" y="59" fill="{t['green']}">|0⟩ / |1⟩</text>
  <text class="lbl" x="752" y="105" fill="{t['green']}">SYNC</text>
  <rect class="photon0" x="88" y="51" width="8" height="8" rx="1"{cf}/>
  <rect class="photon1" x="88" y="97" width="8" height="8" rx="1"{vf}/>
</svg>
"""


def build_wave_divider_svg(theme_name: str, frames: int = 24, duration_s: float = 2.2) -> str:
    t = THEMES[theme_name]
    dt = duration_s / frames
    pct_off = 100.0 / frames
    frame_groups = []
    for i in range(frames):
        delay = -((frames - i) % frames) * dt
        w0, w1 = render_wave_lines(i, frames, cols=108, offsets=(-0.85, 0.85))
        frame_groups.append(
            f'  <g class="frame" style="animation-delay:{delay:.3f}s;">\n'
            f'    <text class="wave-c" xml:space="preserve" x="12" y="18">{html.escape(w0)}</text>\n'
            f'    <text class="wave-v" xml:space="preserve" x="12" y="33">{html.escape(w1)}</text>\n'
            f'  </g>'
        )
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 880 42" width="880" height="42" role="img" aria-label="Quantum Interference Wave Divider ({theme_name})">
  <defs>
    <style>
      .bg {{ fill: {t['inset']}; }}
      .border {{ fill: none; stroke: {t['border']}; stroke-width: 1; }}
      .wave-c {{ font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 13px; fill: {t['cyan']}; opacity: 0.9; white-space: pre; }}
      .wave-v {{ font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 13px; fill: {t['violet']}; opacity: 0.72; white-space: pre; }}
      .frame {{ opacity: 0; animation: showFrame {duration_s:.2f}s steps(1, end) infinite; }}
      @keyframes showFrame {{ 0% {{ opacity: 1; }} {pct_off:.4f}% {{ opacity: 0; }} 100% {{ opacity: 0; }} }}
      @media (prefers-reduced-motion: reduce) {{
        .frame {{ animation: none; opacity: 0; }}
        .frame:first-of-type {{ opacity: 1; }}
      }}
    </style>
  </defs>
  <rect class="bg" width="880" height="42" rx="3"/>
  <rect class="border" x="0.5" y="0.5" width="879" height="41" rx="3"/>
{chr(10).join(frame_groups)}
</svg>
"""


def build_whoami_svg(theme_name: str) -> str:
    t = THEMES[theme_name]
    amber = "#D29922" if theme_name == "dark" else "#9A6700"
    red = "#F85149" if theme_name == "dark" else "#CF222E"
    commits = [
        ("a1f9c2e", "(HEAD -> main)", "", "Backend & Data Engineer @ HCMCOU", 74, 0, t["cyan"], t["ink"]),
        ("8b3d40a", "", "stack:", "Java · Spring Boot · SQL · PostgreSQL", 102, 0, "#38BDF8" if theme_name == "dark" else "#0969DA", t["ink"]),
        ("5e72a19", "(data)", "pipeline:", "Python ETL/ELT · Airflow · Kafka", 130, 0, t["violet"], t["ink"]),
        ("3c19f04", "", "devops:", "Docker · GitHub Actions · Linux", 158, 1, t["green"], t["muted"]),
        ("2d84e1b", "", "focus:", "Clean arch & query optimization", 186, 0, t["cyan"], t["muted"]),
        ("0c61b90", "(init)", "motto:", '"Clean systems, sharp pixels."', 214, 0, amber, t["green"]),
    ]
    rows_xml = []
    for h, ref, ctype, msg, y, col, dot, msg_col in commits:
        cx = 28 + col * 16
        cy = y - 4
        cls = ' class="head-dot"' if "HEAD" in ref else ""
        rows_xml.append(f'  <circle{cls} cx="{cx}" cy="{cy}" r="3.5" fill="{dot}"/>')
        rows_xml.append(f'  <text class="mono" x="60" y="{y}" fill="{amber}">{html.escape(h)}</text>')
        if ref:
            ref_color = t["green"] if "HEAD" in ref else (t["violet"] if "data" in ref else t["cyan"])
            rows_xml.append(f'  <text class="mono" x="120" y="{y}" fill="{ref_color}" font-weight="600">{html.escape(ref)}</text>')
            if "HEAD" in ref:
                rows_xml.append(f'  <text class="mono" x="226" y="{y}" fill="{msg_col}">{html.escape(msg)}</text>')
            else:
                rows_xml.append(f'  <text class="mono" x="172" y="{y}" fill="{dot}" font-weight="600">{html.escape(ctype)}</text>')
                rows_xml.append(f'  <text class="mono" x="238" y="{y}" fill="{msg_col}">{html.escape(msg)}</text>')
        else:
            rows_xml.append(f'  <text class="mono" x="120" y="{y}" fill="{dot}" font-weight="600">{html.escape(ctype)}</text>')
            rows_xml.append(f'  <text class="mono" x="178" y="{y}" fill="{msg_col}">{html.escape(msg)}</text>')

    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 540 265" width="540" height="265" role="img" aria-label="cthanhdev Git Log Terminal Card ({theme_name})">
  <defs>
    <style>
      .bg {{ fill: {t['inset']}; }}
      .bar {{ fill: {t['card']}; }}
      .border {{ fill: none; stroke: {t['border']}; stroke-width: 1; }}
      .sep-line {{ stroke: {t['border']}; stroke-width: 1; }}
      .corner {{ fill: none; stroke: {t['cyan']}; stroke-width: 2; }}
      .title {{ font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 11px; fill: {t['muted']}; }}
      .mono {{ font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 11px; }}
      .rail-main {{ fill: none; stroke: {t['cyan']}; stroke-width: 1.5; opacity: 0.7; }}
      .rail-branch {{ fill: none; stroke: {t['green']}; stroke-width: 1.5; opacity: 0.75; }}
      .prompt {{ font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 11.5px; fill: {t['green']}; font-weight: 600; }}
      .cmd {{ font-family: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 11.5px; fill: {t['muted']}; }}
      .cursor {{ fill: {t['cyan']}; animation: blink 1.05s steps(1, end) infinite; }}
      .head-dot {{ animation: headPulse 1.8s ease-in-out infinite; }}
      @keyframes blink {{ 0%, 49% {{ opacity: 1; }} 50%, 100% {{ opacity: 0; }} }}
      @keyframes headPulse {{ 0%, 100% {{ opacity: 1; }} 50% {{ opacity: 0.35; }} }}
      @media (prefers-reduced-motion: reduce) {{ .cursor, .head-dot {{ animation: none; opacity: 1; }} }}
    </style>
  </defs>
  <rect class="bg" width="540" height="265" rx="4"/>
  <rect class="bar" x="0.5" y="0.5" width="539" height="36" rx="4"/>
  <rect class="bar" x="0.5" y="20" width="539" height="16"/>
  <line class="sep-line" x1="0" y1="36" x2="540" y2="36"/>
  <rect class="border" x="0.5" y="0.5" width="539" height="264" rx="4"/>
  <path class="corner" d="M12 2 H2 V12 M528 2 H538 V12 M2 253 V263 H12 M538 253 V263 H528"/>
  <rect x="16" y="14" width="7" height="7" rx="1" fill="{red}"/>
  <rect x="28" y="14" width="7" height="7" rx="1" fill="{amber}"/>
  <rect x="40" y="14" width="7" height="7" rx="1" fill="{t['green']}"/>
  <text class="title" x="62" y="22">cthanhdev@quantum:~$ git log --oneline --graph</text>
  <text class="title" x="520" y="22" text-anchor="end">{theme_name.upper()}</text>
  <line class="rail-main" x1="28" y1="70" x2="28" y2="210"/>
  <path class="rail-branch" d="M28 126 C28 140 44 138 44 154 C44 170 28 168 28 182"/>
{chr(10).join(rows_xml)}
  <line class="sep-line" x1="20" y1="231" x2="520" y2="231" stroke-dasharray="4 4"/>
  <text class="prompt" x="20" y="250">cthanhdev@quantum:~$</text>
  <text class="cmd" x="168" y="250">git status -s</text>
  <rect class="cursor" x="266" y="239" width="8" height="13" rx="0"/>
</svg>
"""


def main() -> None:
    for name in ("dark", "light"):
        (OUT_DIR / f"quantum-hero-{name}.svg").write_text(build_hero_svg(name), encoding="utf-8")
        (OUT_DIR / f"quantum-circuit-{name}.svg").write_text(build_circuit_svg(name), encoding="utf-8")
        (OUT_DIR / f"quantum-wave-{name}.svg").write_text(build_wave_divider_svg(name), encoding="utf-8")
        (OUT_DIR / f"quantum-whoami-{name}.svg").write_text(build_whoami_svg(name), encoding="utf-8")
    print(f"Generated 8 Quantum SVG blocks in {OUT_DIR}")


if __name__ == "__main__":
    main()
