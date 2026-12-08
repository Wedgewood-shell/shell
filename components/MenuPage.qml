import QtQuick
import Quickshell
import ".."

Item {
    id: page
    property string query: ""
    property string title: ""
    property string glyph: ""
    property bool tiles: false
    property bool inputReadOnly: tiles
    property bool password: false
    // Text the input starts with (selected) when the page opens.
    property string initialText: ""
    property bool showHeader: true
    // Opens in place over the island instead of growing into a centred menu: it keeps
    // the island's position, compact scale and corner radius (until it grows for
    // results), and its input row uses the island's text metrics.
    property bool inPlace: false
    property color glyphColor: Theme.highlight
    // Rule under the input row.
    property bool showDivider: true
    property bool showResults: true
    property int maxRows: 7
    property real listY: 50
    property real tileY: 54
    property var results: []
    // Optional surface shown below the menu pill (not clipped by it), e.g. a preview.
    // `detailHeight` reserves room for it in the layer surface.
    property Component detail: null
    property real detailHeight: 0
    property alias currentIndex: list.currentIndex
    readonly property real tilesWidth: results.length * 104 + Math.max(0, results.length - 1) * 12
    property real contentWidth: tiles ? Math.max(340, tilesWidth + 44) : 620
    property real contentHeight: tiles ? 172 : 56 + Math.min(results.length, maxRows) * 46 + (results.length ? 6 : 0)
    // Inline autocompletion: text the input shows selected after what was typed (the
    // query), as browser address bars do. Tab, Right or End accepts it; Backspace,
    // Delete or Escape removes it (dismissCompletion).
    property string completion: ""
    function dismissCompletion() {
    }
    // Text the input shows while result `index` is highlighted ("" = what was typed).
    function previewFor(index) {
        return ""
    }
    // Set by the menu window: a layer over the whole pill that is not faded with the
    // page (for an element that morphs out of the island, like the media player's art),
    // and the pill's morph progress (0 = the island's shape, 1 = open).
    property Item overlay: null
    property real morph: 1
    signal clearQuery
    // Replaces the field's text (e.g. restoring a query after a submenu).
    signal setQuery(string text)
    function filter(q) {
        return []
    }
    function initialIndex() {
        return 0
    }
    function refresh() {
        results = filter(query)
        currentIndex = initialIndex()
    }
    function activate(item) {
    }
    function handleKey(key) {
        return false
    }
    function submit() {
        activate(results[currentIndex])
    }
    function navigate(delta) {
        if (delta > 0)
            list.incrementCurrentIndex()
        else
            list.decrementCurrentIndex()
    }
    onQueryChanged: refresh()
    Component.onCompleted: refresh()
    ResultList {
        id: list
        // On whole device pixels, or the highlight's 1px edges smear (or vanish).
        readonly property real dpr: Window.window ? Window.window.devicePixelRatio : 1
        x: Theme.px(page.tiles ? (parent.width - page.tilesWidth) / 2 : 8, dpr)
        y: Theme.px(page.tiles ? page.tileY : page.listY, dpr)
        width: page.tiles ? page.tilesWidth : parent.width - 16
        height: page.tiles ? 104 : Math.min(page.results.length, page.maxRows) * 46
        visible: page.showResults
        results: page.results
        tileMode: page.tiles
        onActivated: item => page.activate(item)
    }
}
