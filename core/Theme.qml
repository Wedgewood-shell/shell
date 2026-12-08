pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import ".."

Singleton {
    id: root

    // A terminal look to match the ASCII wallpaper: one pixel monospace font, square
    // corners, and text glyphs (Theme.g) instead of icon-font icons. The hand-drawn
    // wifi, volume and battery icons (NetIcon, VolumeIcon, BatteryIndicator) stay.
    readonly property string fontFamily: "Departure Mono"
    // Monospace already; kept for the call sites that ask for steady digits.
    readonly property var tabularFigures: ({
            "tnum": 1
        })
    // Departure Mono is drawn on an 11 px grid, which at the 1.25 output scale is
    // 8.8 logical px. Text sizes snap to multiples of it so the font's pixels land on
    // device pixels (anything else smears). font.pixelSize is an int, so this returns
    // a point size (96 dpi: px = pt * 4/3). Use: font.pointSize: Theme.pt(18).
    readonly property real fontGrid: 8.8
    function pt(px) {
        return Math.max(1, Math.round(px / fontGrid)) * fontGrid * 0.75
    }
    // Width of one character cell at a snapped size (advance 7 of the 11 px grid).
    function cell(px) {
        return Math.max(1, Math.round(px / fontGrid)) * fontGrid * 7 / 11
    }
    // Text glyphs standing in for icons. All are in Departure Mono, at most two cells.
    readonly property var g: ({
            "search": ">",
            "apps": ">",
            "command": "$",
            "calc": "=",
            "actions": "»",
            "window": "□",
            "windows": "▚",
            "display": "▀",
            "laptop": "▁",
            "left": "←",
            "right": "→",
            "up": "↑",
            "down": "↓",
            "mirror": "◁▷",
            "rotate": "↱",
            "extend": "▀▀",
            "lock": "#",
            "unlock": "_",
            "secure": "#",
            "web": "@",
            "history": "~",
            "bookmark": "★",
            "warning": "!",
            "power": "(|)",
            "reboot": "↰",
            "sleep": "zZ",
            "logout": "←]",
            "hibernate": "▁z",
            "firmware": "√",
            "refresh": "↰",
            "unlink": "╳",
            "bolt": "▲",
            "balanced": "≈",
            "saver": "▼",
            "speaker": "◄)",
            "mic": "Ψ",
            "play": "►",
            "pause": "▌▌",
            "stop": "■",
            "prev": "◄◄",
            "next": "►►",
            "record": "▪",
            "note": "♪",
            "stream": "♫",
            "back": "←",
            "camera": "[o]",
            "screenshot": "[■]",
            "video": "[►]",
            "region": "┌┘",
            "bluetooth": "ß",
            "gamepad": "♦",
            "headset": "Ω",
            "phone": "▐",
            "keyboard": "⌘",
            "mouse": "◊",
            "device": "∙",
            "wifi": "≈",
            "ethernet": "╬",
            "offline": "×",
            "hotspot": "▐",
            "memory": "mem",
            "temp": "t",
            "hot": "t!",
            "brightness": "✦",
            "listen": "▪",
            "say": "◄)",
            "notice": "i",
            "done": "√",
            "check": "√",
            "plus": "+",
            "scan": "◌"
        })
    // Character meter, e.g. "█████░░░░░": `cells` wide, `frac` filled.
    function meter(frac, cells) {
        const n = Math.max(0, Math.min(cells, Math.round(frac * cells)))
        return "█".repeat(n) + "░".repeat(cells - n)
    }
    // Text spinner frames (Spinner.qml).
    readonly property var spinnerFrames: ["▖", "▘", "▝", "▗"]

    // Elapsed seconds as mm:ss (h:mm:ss from an hour).
    function clockTime(secs) {
        const s = Math.max(0, Math.floor(secs)), p = n => (n < 10 ? "0" : "") + n
        return s >= 3600 ? Math.floor(s / 3600) + ":" + p(Math.floor(s / 60) % 60) + ":" + p(s % 60) : p(Math.floor(s / 60)) + ":" + p(s % 60)
    }

    // Track time as m:ss (h:mm:ss from an hour), like music players.
    function trackTime(secs) {
        const s = Math.max(0, Math.floor(secs)), p = n => (n < 10 ? "0" : "") + n
        return s >= 3600 ? Math.floor(s / 3600) + ":" + p(Math.floor(s / 60) % 60) + ":" + p(s % 60) : Math.floor(s / 60) + ":" + p(s % 60)
    }

    // ---- Kitty palette snapshot ----
    // Copied from ~/.config/kitty/{colors,kitty}.conf; regenerate with
    // `python3 scripts/sync-kitty-theme.py` after changing the Kitty colours.
    // BEGIN kitty palette
    readonly property color kittyBackground: "#0e1017"
    readonly property color kittyForeground: "#787c99"
    readonly property color color0: "#24283b"
    readonly property color color1: "#f7768e"
    readonly property color color2: "#41a6b5"
    readonly property color color3: "#e0af68"
    readonly property color color4: "#8698df"
    readonly property color color5: "#bb9af7"
    readonly property color color6: "#8698df"
    readonly property color color8: "#444b6a"
    readonly property color color15: "#d5d6db"
    readonly property real kittyOpacity: 0.85
    // END kitty palette

    // ---- Roles (same mapping as the GTK theme in gtk-theme-wedgewood/build.py) ----
    readonly property color background: kittyBackground     // pills, island, menus
    readonly property color raised: color0                  // tiles, cards, tracks, dividers
    readonly property color raisedHover: mix(color0, color8, 0.5)   // hovered/selected tiles and rows
    readonly property color raisedActive: mix(color0, color4, 0.25) // active (connected) tiles
    readonly property color border: color8
    readonly property color borderSubtle: alpha(color8, 0.6)
    readonly property color text: color15
    readonly property color foreground: color15             // icons and status text
    readonly property color muted: kittyForeground          // secondary text
    readonly property color highlight: color4               // accent
    readonly property color purple: color5
    readonly property color cyan: color6
    readonly property color success: color2
    readonly property color warning: color3
    readonly property color danger: color1
    readonly property color surface: alpha(background, 0.97)     // island and menu pill
    readonly property color pill: alpha(background, 0.94)        // other bar pills
    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a)
    }
    function mix(a, b, p) {
        return Qt.rgba(a.r + (b.r - a.r) * p, a.g + (b.g - a.g) * p, a.b + (b.b - a.b) * p, a.a + (b.a - a.a) * p)
    }
    // [fill, border, text] for a tinted badge.
    function badge(c) {
        return [mix(background, c, 0.2), c, mix(c, text, 0.5)]
    }
    readonly property int islandBaseWidth: 300
    readonly property int islandAddressWidth: islandBaseWidth * 2
    readonly property int islandMediaWidth: 420
    readonly property int islandPromptWidth: 400
    // Between the island and a chip beside it (the collapsed media chip).
    readonly property int chipGap: 8
    readonly property int windowTitleMaxWidth: 400
    readonly property real workspacePreviewScale: 0.4
    readonly property real workspaceIconScale: 1.5
    readonly property int islandFadeDuration: 120
    readonly property int barHeight: 42
    readonly property int topMargin: 8
    // Bar text size. Apple's proportions (13pt in a 24pt bar) would be 24 here, but that
    // looks oversized beside our smaller icons, so this is a compromise (16.2 when compact).
    readonly property int barFontSize: 18
    // Compact bar, while a window spans the output width (maximized/fullscreen):
    // a flush full-width strip with modules scaled down.
    readonly property real compactScale: 0.9
    readonly property int compactBarHeight: 40
    // The bar's exclusive zone, always (so ordinary windows never resize). Expanded
    // full-width windows reach under it via niri's full-width-to-edges-top, which must
    // match: layout 40 (= compactBarHeight), and 0 for smart-fullscreen apps.
    readonly property int barZone: topMargin + 50
    readonly property int compactPadding: 0
    readonly property color compactBackground: alpha(background, kittyOpacity)
    readonly property int compactDuration: 260
    // Compact sizes of bordered pills, kept on whole device pixels: each axis gets
    // its own scale (xScale = compactLengthEven(w) / w, ...), within 0.5% of compactScale.
    function compactLength(v, dpr) {
        return px(v * compactScale, dpr)
    }
    function compactLengthEven(v, dpr) {
        return pxEven(v * compactScale, dpr)
    }
    // Top of a compact pill of (unscaled) height h, centred in the strip.
    function compactTopFor(h, dpr) {
        return px((compactBarHeight - compactLength(h, dpr)) / 2, dpr)
    }
    // Square corners: terminal boxes. (The morph code still interpolates radii.)
    readonly property int closedRadius: 0
    readonly property int openRadius: 0
    readonly property int fadeDuration: 180
    readonly property int morphDuration: 400
    // Snap to the physical pixel grid. dpr must be the window's devicePixelRatio
    // (1.25 here), not Screen's (niri's integer output scale, 2). With fractional
    // scaling a 1px border on a fractional edge smears over two dim pixels.
    function px(v, dpr) {
        return Math.round(v * dpr) / dpr
    }
    // A width whose edges both land on whole pixels when centred on a whole pixel.
    function pxEven(v, dpr) {
        return Math.round(v * dpr / 2) * 2 / dpr
    }
    // Smallest whole logical surface size >= v that is also whole in device pixels.
    // Otherwise the compositor rescales the buffer (62.5px tall) and blurs it all.
    function surfaceSize(v, dpr) {
        for (let s = Math.ceil(v - 1e-6); s < Math.ceil(v) + 16; s++)
            if (Math.abs(s * dpr - Math.round(s * dpr)) < 1e-6)
                return s
        return Math.ceil(v)
    }
    function cp(n) {
        return String.fromCodePoint(n)
    }
}
