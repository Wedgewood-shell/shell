import QtQuick
import Quickshell
import ".."

// Edits the focused Helium window's address bar, with its suggestions.
MenuPage {
    id: page
    title: "Search or enter address"
    // Opens over the island's address bar, looking the same (see HeliumView).
    inPlace: true
    readonly property bool secure: HeliumService.url.startsWith("https://") && query === initialText
    glyph: secure ? Theme.cp(0xF033E) : Theme.cp(0xF059F)
    glyphColor: secure ? Theme.highlight : Theme.muted
    showDivider: results.length > 0
    // Same footprint as the closed island until there are suggestions to show.
    contentWidth: Theme.islandHeliumWidth
    contentHeight: results.length ? 56 + Math.min(results.length, maxRows) * 46 + 6 : Theme.barHeight
    initialText: HeliumService.url
    property string lastQuery: "\u0000"
    readonly property var glyphs: ({
            "search-what-you-typed": Theme.cp(0xF0349),
            "search-suggest": Theme.cp(0xF0349),
            "search-history": Theme.cp(0xF0150),
            "history-url": Theme.cp(0xF0150),
            "history-title": Theme.cp(0xF0150),
            "bookmark-title": Theme.cp(0xF04CE),
            "url-what-you-typed": Theme.cp(0xF059F)
        })
    function filter(q) {
        if (q.trim() === "" || q === initialText)
            return []
        return HeliumService.suggestions.map(s => ({
                    name: s.contents || s.url,
                    sub: s.description || "",
                    glyph: page.glyphs[s.type] || Theme.cp(0xF059F),
                    fill: s.fill || s.url || s.contents,
                    type: s.type || "",
                    url: s.url || "",
                    isDefault: !!s.default
                }))
    }

    // Inline autocompletion, as in the browser: the top suggestion, when it is an
    // address that can be the default and starts with what was typed. Enter goes to it
    // (it is the selected row). Off after deleting, until something is typed again.
    readonly property var addressTypes: ["history-url", "url-what-you-typed", "bookmark-title", "history-title", "navsuggest"]
    property bool inlineOff: false
    property int typedLength: 0
    onQueryChanged: {
        if (query.length !== typedLength)
            inlineOff = query.length < typedLength
        typedLength = query.length
    }
    function dismissCompletion() {
        inlineOff = true
    }
    // Below the top row, the input shows the highlighted suggestion. The top row is
    // what was typed (plus its inline completion).
    function previewFor(index) {
        const m = results[index]
        return index > 0 && m && m.type !== "search-other-engine" ? m.name : ""
    }
    completion: {
        const q = query
        if (inlineOff || !results.length || currentIndex !== 0 || !q.trim() || /\s/.test(q))
            return ""
        const m = results[0]
        if (!m.isDefault || !addressTypes.includes(m.type))
            return ""
        const lower = q.toLowerCase()
        const bare = m.url.replace(/^[a-z][a-z0-9+.-]*:\/\//i, "")
        for (const c of [m.name, bare, bare.replace(/^www\./i, ""), m.url])
            if (c && c.length > q.length && c.toLowerCase().startsWith(lower))
                return c.slice(q.length)
        return ""
    }
    function refresh() {
        const fresh = query !== lastQuery
        if (fresh) {
            lastQuery = query
            HeliumService.complete(query === initialText ? "" : query)
        }
        const keep = currentIndex
        results = filter(query)
        currentIndex = fresh ? 0 : Math.max(0, Math.min(keep, results.length - 1))
    }
    Connections {
        target: HeliumService
        function onSuggestionsChanged() {
            page.refresh()
        }
    }
    // The browser's tab shortcuts work while typing here.
    function handleEvent(event) {
        if (!(event.modifiers & Qt.ControlModifier) || (event.modifiers & (Qt.AltModifier | Qt.MetaModifier)))
            return false
        if (event.key === Qt.Key_T && !(event.modifiers & Qt.ShiftModifier)) {
            HeliumService.newTab()        // the new tab page asks for the editor again
            return true
        }
        if (event.key === Qt.Key_W && !(event.modifiers & Qt.ShiftModifier)) {
            OverlayController.launcherOpen = false
            HeliumService.closeTab()
            return true
        }
        return false
    }
    function activate(item) {
        OverlayController.launcherOpen = false
        HeliumService.navigate(item.fill)
    }
    function submit() {
        const item = results[currentIndex]
        if (item)
            return activate(item)
        if (query.trim() !== "") {
            OverlayController.launcherOpen = false
            HeliumService.navigate(query)
        }
    }
}
