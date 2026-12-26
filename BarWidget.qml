import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// A bar button that opens a keyboard-driven list of notes. The file is the
// only copy: every change is written, then read back, so the panel shows what
// is really saved and the bars on other monitors agree.
Panel {
  id: root
  moduleName: "h0pped.notes"
  ipcTarget: "h0pped.notes"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property string filePath:
    (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/quick-notes/notes.json"

  readonly property var parsed: logic.parse(store.text)
  readonly property bool readable: parsed !== null
  readonly property var all: parsed || []
  readonly property int openNotes: logic.openCount(all)

  // The path of the open folder, "" at the top, and the entries listed there.
  property string folder: ""
  readonly property var notes: logic.level(all, folder)
  readonly property int doneNotes: logic.doneCount(notes)

  // The row the keyboard is on; -1 is the input line.
  property int cursor: -1
  // The row a selection was started from, which goes on to the cursor; else -1.
  property int anchor: -1
  readonly property bool selecting: anchor >= 0
  readonly property int firstSelected: selecting ? Math.min(anchor, cursor) : cursor
  readonly property int lastSelected: selecting ? Math.max(anchor, cursor) : cursor
  // True while notes change rows, for the highlight to go along at once.
  property bool jumping: false
  property int editIndex: -1
  property string editOriginal: ""
  // What is being written in place of a note, kept as the note moves in the list.
  property string editDraft: ""
  // How things were before each change, oldest first: { entries, folder, cursor }.
  // Only good while the file is as this panel left it, in `saved`.
  property var history: []
  property string saved: ""
  // True while the input line takes a new folder's name.
  property bool naming: false
  // What was picked up to go to another folder: { entries, from }.
  property var moving: null
  // The folder that was asked about, deleted when asked for again.
  property string confirming: ""
  // Whether the row the cursor is on shows its whole text.
  property bool expanded: false
  // Where the pointer last was in the window; null until it is seen.
  property var pointer: null
  property string problem: ""

  // Rows are built a page at a time, as the cursor or the scrolling nears the
  // end of those there are, so a long list opens as fast as a short one.
  readonly property int page: 24
  property int limit: page

  // Whether the keys go to the input line. Kept here rather than read from its
  // focus, which comes and goes as the panel opens and closes: the hints would
  // change then, and the panel jump in size.
  property bool typing: true
  function firstPage() {
    if (view) view.toTop()
    limit = page
  }
  function reach(index) { if (index + 8 >= limit && limit < notes.length) limit = index + 8 + page }

  // While searching, the input line takes the query and the list shows what it
  // finds in every folder. The index is only built then.
  property bool searching: false
  property string draft: ""
  property int hit: 0
  readonly property string query: searching && view ? view.input.text : ""
  readonly property var index: searching ? logic.searchIndex(all) : []
  readonly property bool finding: query.trim() !== ""
  readonly property var results: finding ? logic.search(index, query) : ({ hits: [], total: 0 })
  onQueryChanged: { hit = 0; if (view) view.toTop() }
  onResultsChanged: if (hit >= results.hits.length) hit = 0

  readonly property color foreground: bar ? bar.foreground : Commons.Color.foreground
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property Item view: panel.loadedContent

  onAllChanged: {
    if (store.text !== saved) history = []
    // Out to the nearest folder that is still there.
    var there = folder
    while (!logic.find(all, there)) there = logic.parentOf(there)
    folder = there
  }
  onFolderChanged: { anchor = -1; expanded = false; firstPage() }
  onCursorChanged: {
    reach(cursor)
    expanded = false
    if (confirming !== "") { confirming = ""; problem = "" }
  }
  onNotesChanged: {
    anchor = -1
    if (cursor >= notes.length) cursor = notes.length - 1
    if (editIndex >= 0 && (!notes[editIndex] || notes[editIndex].text !== editOriginal)) followEdit()
    if (opened && notes.length === 0) focusInput()
  }

  // The file changed under an edit. Goes on with it where the note is now, or
  // keeps what was written as a new note when that one is gone.
  function followEdit() {
    var index = notes.findIndex(function(n) { return n.text === editOriginal })
    var text = editDraft
    editIndex = index
    if (index >= 0) { cursor = index; return }
    if (text !== editOriginal) Qt.callLater(function() { root.add(text) })
  }

  function startSearch() {
    if (!readable || all.length === 0 || searching) return
    problem = ""
    naming = false
    draft = view.input.text
    view.input.clear()
    searching = true
    focusInput()
  }

  // Puts back whatever was being written before.
  function endSearch() {
    if (!searching) return
    searching = false
    if (view) view.input.text = draft
    draft = ""
  }

  function moveHit(step) {
    hit = Math.max(0, Math.min(results.hits.length - 1, hit + step))
  }

  // Goes to a result where it lives. A folder opens.
  function goTo(number) {
    var item = results.hits[number]
    if (!item) return
    var path = logic.isFolder(item.entry) ? logic.join(item.folder, item.entry.text) : item.folder
    var row = logic.isFolder(item.entry) ? 0 : item.index
    endSearch()
    cursor = -1
    folder = path
    if (notes.length === 0) { focusInput(); return }
    cursor = row
    focusList()
    view.show(row)
  }

  function open() {
    endSearch()
    store.reread()
    folder = ""
    cursor = -1
    firstPage()
    today = new Date()
    typing = true
    pointer = null
    problem = ""
    controller.show()
  }

  // Out of sight first, so that none of the tidying up is seen.
  function close() {
    controller.hide()
    endSearch()
    if (editIndex >= 0) endEdit(editDraft)
    naming = false
    moving = null
  }

  // Saves the open folder's list, or with saveAll the whole file.
  function save(next) { return saveAll(logic.withLevel(all, folder, next)) }

  function saveAll(next) {
    if (!readable) return false
    problem = ""
    var before = { entries: all, folder: folder, cursor: cursor }
    var text = logic.serialize(next)
    writer.setText(text)
    if (problem !== "") return false
    saved = text
    history = history.slice(-49).concat([before])
    var peers = bar && typeof bar.moduleWidgets === "function" ? bar.moduleWidgets(moduleName) : []
    for (var i = 0; i < peers.length; i++)
      if (peers[i] && peers[i] !== root && typeof peers[i].reread === "function") peers[i].reread()
    reread()
    return true
  }

  function reread() { store.reread() }

  function now() { return logic.stamp(new Date()) }

  // The day the panel was opened, which dates are shown by.
  property var today: new Date()
  readonly property var dateLocale: Qt.locale(Commons.I18n.formatLocale)
  function shownDate(updated) {
    if (!updated) return ""
    var date = new Date(updated)
    return isNaN(date.getTime()) ? "" : dateLocale.toString(date, logic.dateFormat(date, today))
  }

  function add(text) {
    var value = logic.clean(text)
    if (value === "") return false
    if (logic.count(all) >= logic.maxNotes) { problem = strings.t("error.full"); return false }
    return save(logic.add(notes, value, now()))
  }

  // Adds the note and goes on writing it on a new line.
  function addLonger(text) {
    if (!add(text)) return false
    cursor = notes.findIndex(function(n) { return !logic.isFolder(n) })
    focusList()
    startEdit(cursor, "\n")
    return true
  }

  function startNaming() {
    if (!readable) return
    problem = ""
    naming = true
    focusInput()
  }

  function addFolder(text) {
    var name = logic.cleanName(text)
    if (name === "") return false
    if (logic.hasFolder(notes, name)) { problem = strings.t("error.folderExists"); return false }
    if (logic.count(all) >= logic.maxNotes) { problem = strings.t("error.full"); return false }
    if (!save(logic.addFolder(notes, name))) return false
    naming = false
    return true
  }

  function enterFolder(index) {
    if (!logic.isFolder(notes[index])) return
    naming = false
    problem = ""
    folder = logic.join(folder, notes[index].text)
    cursor = -1
    if (notes.length > 0) focusList()
    else focusInput()
  }

  function leaveFolder() {
    if (folder === "") return
    var name = logic.lastName(folder)
    editIndex = -1
    problem = ""
    folder = logic.parentOf(folder)
    var index = logic.folderIndex(notes, name)
    cursor = index
    focusList()
    view.show(index)
  }

  // Opens a folder, ticks a note or what is selected.
  function activate(index) {
    if (!selecting && logic.isFolder(notes[index])) enterFolder(index)
    else toggleDone(index)
  }

  // What an action on a row is for: the selection when the row is in it.
  function targets(index) {
    if (selecting && index >= firstSelected && index <= lastSelected) return notes.slice(firstSelected, lastSelected + 1)
    return notes[index] ? [notes[index]] : []
  }

  // The first call picks up what the cursor is on; the next puts it in the
  // folder the cursor is on by then, or else in the open one. It stays where it
  // was until then.
  function moveNote() {
    var entry = notes[cursor]
    if (!moving) {
      var picked = targets(cursor)
      if (picked.length === 0) return
      if (folder === "" && !all.some(function(n) { return logic.isFolder(n) && picked.indexOf(n) < 0 })) {
        problem = strings.t("error.noFolders")
        return
      }
      problem = ""
      moving = { entries: picked, from: folder }
      anchor = -1
      return
    }
    var from = moving.from, to = folder
    // On the folder it came out of, or on what was picked up, M means here: that
    // is where the cursor is after going up.
    if (logic.isFolder(entry) && !isPicked(entry) && !logic.within(from, logic.join(folder, entry.text)))
      to = logic.join(folder, entry.text)
    if (to === from) { moving = null; return }
    // Still picked up after this, to go somewhere else.
    var refusal = logic.refusal(all, moving.entries, from, to)
    if (refusal !== "") { problem = strings.t("error.move." + refusal); return }
    var next = logic.transferAll(all, moving.entries, from, to)
    moving = null
    if (next) saveAll(next)
    else problem = strings.t("error.moved")
  }

  function isPicked(entry) {
    return !!moving && moving.from === folder && moving.entries.some(function(n) { return logic.same(n, entry) })
  }

  // The cursor stays where it is, on the next note, to go on ticking from there.
  function toggleDone(index) {
    var inside = targets(index).length > 1
    var from = inside ? firstSelected : index, to = inside ? lastSelected : index
    if (!targets(index).some(function(n) { return !logic.isFolder(n) }) || !save(logic.toggle(notes, from, to, now()))) return
    expanded = false
    if (cursor >= 0) view.show(cursor)
  }

  function startEdit(index, more) {
    if (!notes[index]) return
    anchor = -1
    cursor = index
    editOriginal = notes[index].text
    editDraft = editOriginal + (more || "")
    editIndex = index
  }

  function endEdit(text) {
    var index = editIndex
    editIndex = -1
    typing = false
    if (view) view.forceActiveFocus()
    if (index < 0 || !notes[index]) return
    var named = logic.isFolder(notes[index])
    var value = named ? logic.cleanName(text) : logic.clean(text)
    if (value === "" || value === notes[index].text) return
    var taken = named ? logic.folderIndex(notes, value) : -1
    if (taken >= 0 && taken !== index) { problem = strings.t("error.folderExists"); return }
    save(logic.rename(notes, index, value, now()))
  }

  // Says so once it is done. The text goes in through stdin, as a big folder is too long for an argument.
  function copy(entries) {
    var text = entries.length > 0 ? logic.copyText(entries) : ""
    if (text === "" || copier.running) return
    problem = ""
    copier.text = text
    copier.stdinEnabled = true
    copier.running = true
  }

  // Omarchy's Super+C arrives as Ctrl+C, or as Ctrl+Shift+C when the window
  // behind the panel is a terminal.
  function isCopy(text, modifiers) {
    return !!(modifiers & Qt.ControlModifier) && (text === "\u0003" || text.toLowerCase() === "c")
  }

  // Whether a key pressed in the input line is Ctrl with this letter.
  function isCtrl(event, key, letter) {
    return !!(event.modifiers & Qt.ControlModifier)
      && (event.key === key || logic.latinKey(event.text, event.nativeScanCode) === letter)
  }

  Process {
    id: copier
    property string text: ""
    command: ["wl-copy", "--type", "text/plain"]
    onStarted: {
      write(text)
      text = ""
      stdinEnabled = false
    }
    onExited: function(code) {
      if (code === 0) root.say(strings.t("copied"))
      else root.problem = strings.t("error.copy")
    }
  }

  // Shown in place of the hints for a moment.
  property string said: ""
  function say(text) { said = text; saying.restart() }
  Timer { id: saying; interval: 1500; onTriggered: root.said = "" }

  // Only web addresses get here, and as an argument, never through a shell.
  function openLink(url) {
    Quickshell.execDetached(["xdg-open", url])
    close()
  }

  function openFirstLink(index) {
    var found = notes[index] && !logic.isFolder(notes[index]) ? logic.links(notes[index].text) : []
    if (found.length > 0) openLink(found[0].url)
  }

  // Opens the default coding agent in a new window with the note, a folder's
  // unfinished notes or the selection as its prompt.
  // Passed as an argument, never through a shell, so a note can't run anything.
  function sendToClaude(index) {
    var entries = targets(index)
    if (entries.length === 0) return
    var prompt = logic.prompt(entries, filePath, folder)
    if (prompt === "") { problem = strings.t("error.nothingOpen"); return }
    Quickshell.execDetached(["omarchy-agent-prompt", prompt])
    close()
  }

  // Asks first when that takes notes along in a folder.
  function deleteAt(index) {
    var gone = targets(index)
    if (gone.length === 0) return
    var inside = logic.count(gone) - gone.length, key = gone.map(function(n) { return n.text }).join("\n")
    if (inside > 0 && confirming !== key) {
      if (!selecting) cursor = index
      confirming = key
      problem = strings.tn(gone.length > 1 ? "confirm.selection" : "confirm.folder", inside).arg(Commons.I18n.formatNumber(inside))
      return
    }
    confirming = ""
    var first = gone.length > 1 ? firstSelected : index
    if (save(notes.filter(function(n, i) { return i < first || i >= first + gone.length })))
      cursor = Math.min(first, notes.length - 1)
  }

  function clearDone() {
    var count = doneNotes
    if (count > 0 && save(notes.filter(function(n) { return logic.isFolder(n) || !n.done })))
      say(strings.tn("cleared", count).arg(Commons.I18n.formatNumber(count)))
  }

  // Takes back the last change, and goes to where it was made.
  function undo() {
    if (history.length === 0) return
    var last = history[history.length - 1], rest = history.slice(0, -1)
    if (!saveAll(last.entries)) return
    history = rest
    moving = null
    folder = last.folder
    say(strings.t("undone"))
    if (notes.length === 0) return
    cursor = Math.max(0, Math.min(notes.length - 1, last.cursor))
    focusList()
    view.show(cursor)
  }

  // Moves the row the cursor is on, or all that is selected, which stays so.
  function reorder(step) {
    var first = firstSelected, last = lastSelected, start = anchor, end = cursor
    if (first < 0 || first + step < 0 || last + step >= notes.length) return
    jumping = true
    // The row on that side goes to the other.
    if (save(step < 0 ? logic.move(notes, first - 1, last) : logic.move(notes, last + 1, first))) {
      cursor = end + step
      if (start >= 0) anchor = start + step
      view.show(step < 0 ? first - 1 : last + 1)
    }
    jumping = false
  }

  // Rows that move under a resting pointer report it too, when a note expands
  // or the list scrolls. Only a pointer that itself moved takes the cursor.
  function pointAt(index, x, y) {
    var moved = pointer !== null && (Math.abs(pointer.x - x) >= 1 || Math.abs(pointer.y - y) >= 1)
    if (pointer === null || moved) pointer = { x: x, y: y }
    if (!moved || editIndex >= 0 || selecting) return
    if (finding) hit = index
    else cursor = index
  }

  // Selects from the row the cursor was on to the one it goes to.
  function select(step) {
    if (cursor < 0 || moving) return
    if (!selecting) anchor = cursor
    cursor = Math.max(0, Math.min(notes.length - 1, cursor + step))
  }

  function moveCursor(step) {
    anchor = -1
    // A note taller than the list scrolls before the cursor moves on.
    if (expanded && view && view.scrollRow(cursor, step)) return
    var next = Math.min(notes.length - 1, cursor + step)
    if (next < 0) focusInput()
    else cursor = next
  }

  function focusInput() {
    anchor = -1
    cursor = -1
    if (view) view.input.forceActiveFocus()
  }

  function focusList() {
    if (notes.length === 0) return
    cursor = Math.max(0, cursor)
    typing = false
    view.forceActiveFocus()
  }

  // Installing a plugin only copies it, so the "notes" command and its skill for
  // coding agents are put in place from here. It does nothing once they are.
  Component.onCompleted: Quickshell.execDetached([decodeURIComponent(String(Qt.resolvedUrl("bin/link")).replace(/^file:\/\//, ""))])

  Logic { id: logic }
  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  Commons.WatchedFile { id: store; path: root.filePath }

  FileView {
    id: writer
    path: root.filePath
    preload: false
    atomicWrites: true
    blockWrites: true
    printErrors: false
    onSaveFailed: root.problem = strings.t("error.save").arg(root.filePath)
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.openNotes > 0 ? "󱇗" : "󰎛"
    tooltipText: root.openNotes > 0
      ? strings.tn("tooltip.open", root.openNotes).arg(Commons.I18n.formatNumber(root.openNotes))
      : strings.t("tooltip.empty")
    onPressed: root.toggle()
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent ? panel.loadedContent.input : null
    contentWidth: panel.fittedContentWidth(Style.space(400))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    // Opens, closes and resizes at once. The kit fades its card in and out and
    // eases its height; this panel is opened too often to wait for that. If the
    // card can't be found, it animates like the others.
    onHeightLiveChanged: if (heightLive) heightLive = false
    onLoadedContentChanged: {
      var card = loadedContent
      while (card && card.shown === undefined) card = card.parent
      if (!card) return
      card.opacity = Qt.binding(function() { return root.opened ? 1 : 0 })
      card.transform = []
    }

    content: PanelKeyCatcher {
      id: keys
      property alias input: input
      implicitHeight: column.implicitHeight
      blocked: input.activeFocus || root.editIndex >= 0

      // Sees keys first, and takes those that typed a Cyrillic letter.
      Keys.forwardTo: [cyrillic]
      Item {
        id: cyrillic
        Keys.onPressed: function(event) {
          var key = keys.blocked ? "" : logic.latinKey(event.text, event.nativeScanCode)
          if (key === "") return
          event.accepted = true
          if (key === "x") keys.deleteRequested()
          else if (key === "j" || key === "k") keys.moveRequested(0, key === "j" ? 1 : -1)
          else if (key === "h" || key === "l") keys.moveRequested(key === "l" ? 1 : -1, 0)
          else keys.textKey(key, event.modifiers)
        }
      }

      function canExpand(index) {
        var row = rows.itemAt(index)
        return !!row && (row.truncated || row.expanded)
      }

      // Scrolls within a row that doesn't fit; false once its end is in view.
      function scrollRow(index, step) {
        var row = rows.itemAt(index)
        if (!row || row.height <= flick.height) return false
        var end = step > 0 ? row.y + row.height - flick.height : row.y
        if (step > 0 ? flick.contentY >= end - 1 : flick.contentY <= end + 1) return false
        var next = flick.contentY + step * Style.space(80)
        flick.contentY = step > 0 ? Math.min(end, next) : Math.max(end, next)
        return true
      }

      function toTop() { flick.contentY = 0 }

      // One slot for each row. Spare rows are hidden and used again, as going
      // in and out of a folder would otherwise build the list each time.
      ListModel { id: slots }
      ListModel { id: foundSlots }
      function fit(model, count) { while (model.count < count) model.append({ slot: 0 }) }
      readonly property int rowCount: Math.min(root.notes.length, root.limit)
      readonly property int foundCount: root.results.hits.length
      onRowCountChanged: fit(slots, rowCount)
      onFoundCountChanged: fit(foundSlots, foundCount)
      // Later, once the list has settled, since it may be resizing now.
      function growSoon() { Qt.callLater(grow) }
      function grow() {
        if (!root.finding && flick.contentY > 0 && flick.contentY + flick.height * 2 > flick.contentHeight)
          root.reach(root.limit)
      }
      Component.onCompleted: { fit(slots, rowCount); fit(foundSlots, foundCount) }

      // Brings a row into view when the list has only just been filled.
      function show(index) {
        list.forceLayout()
        var row = rows.itemAt(index)
        if (row) flick.reveal(row)
      }

      readonly property var selected: root.notes[root.cursor] || null
      readonly property bool hasMore: !!selected && slots.count > root.cursor && canExpand(root.cursor)

      // The keys worth knowing now, short enough for two lines.
      function hints() {
        var top = root.folder === ""
        if (root.editIndex >= 0) return logic.isFolder(root.notes[root.editIndex]) ? ["save", "cancel"] : ["save", "newLine", "cancel"]
        if (root.searching) return ["choose", "goTo", "escBack"]
        if (root.naming) return ["create", "cancel"]
        if (root.moving) return ["moving", "cancel"]
        if (root.typing) return ["add", "addLonger", "search", "list"].concat(top ? [] : ["back"], ["ctrlFolder", "close"])
        if (root.selecting) return ["copyList", "claude", "done", "move", "delete", "deselect"]
        if (logic.isFolder(selected)) return (top ? [] : ["back"]).concat(["open", "claude", "copy", "rename", "move", "delete", "select"], undoing(), ["folder"], top ? ["search"] : [])
        var linked = !!selected && logic.links(selected.text).length > 0
        return (top ? [] : ["back"]).concat(hasMore ? ["read"] : [], linked ? ["link"] : [],
          ["done", "claude", "copy", "edit", "move", "delete"], hasMore || linked ? [] : ["select"], undoing(), root.doneNotes > 0 ? ["clear"] : [],
          hasMore || linked || root.history.length > 0 || root.doneNotes > 0 ? [] : ["order"], (top || root.history.length === 0) && !(hasMore && linked) ? ["folder"] : [])
      }
      function undoing() { return root.history.length > 0 ? ["undo"] : [] }

      // How full a note is, once that is worth knowing.
      function room() {
        if (root.editIndex < 0 || root.editDraft.length < logic.maxLength * 0.9) return []
        return [strings.t("room").arg(Commons.I18n.formatNumber(root.editDraft.length)).arg(Commons.I18n.formatNumber(logic.maxLength))]
      }

      reorderable: true

      onMoveRequested: function(dx, dy) {
        if (dy !== 0 && keys.shiftHeld) root.select(dy)
        else if (dy !== 0) root.moveCursor(dy)
        else if (dx > 0) {
          if (logic.isFolder(root.notes[root.cursor])) root.enterFolder(root.cursor)
          else root.expanded = keys.canExpand(root.cursor)
        } else if (root.expanded) root.expanded = false
        else root.leaveFolder()
      }
      onReorderRequested: function(dy) { root.reorder(dy) }
      onActivateRequested: root.activate(root.cursor)
      onDeleteRequested: root.deleteAt(root.cursor)
      onCloseRequested: {
        if (root.moving) root.moving = null
        else if (root.selecting) root.anchor = -1
        else root.close()
      }
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(t, modifiers) {
        if (root.isCopy(t, modifiers)) root.copy(root.targets(root.cursor))
        if (modifiers & Qt.ControlModifier) return
        var key = t.toLowerCase()
        if (key === "e") root.startEdit(root.cursor)
        else if (key === "c") root.sendToClaude(root.cursor)
        else if (key === "m") root.moveNote()
        else if (key === "f") root.startNaming()
        else if (key === "u") root.undo()
        else if (key === "o") root.openFirstLink(root.cursor)
        else if (key === "d") root.clearDone()
        else if (key === "/") root.startSearch()
        else if (key === "n") root.focusInput()
      }

      Column {
        id: column
        width: parent.width
        spacing: Style.space(10)

        Item {
          width: parent.width
          height: Math.max(title.implicitHeight, tools.implicitHeight)

          PanelActionButton {
            id: backButton
            visible: root.folder !== "" && !root.searching
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            iconText: Commons.I18n.rightToLeft ? "󰅂" : "󰅁"
            tooltipText: strings.t("back")
            foreground: root.foreground
            fontFamily: root.fontFamily
            onClicked: root.leaveFolder()
          }

          Text {
            id: title
            textFormat: Text.PlainText
            anchors.left: backButton.visible ? backButton.right : parent.left
            anchors.leftMargin: backButton.visible ? Style.space(6) : 0
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, parent.width - tools.width - counter.implicitWidth
              - (backButton.visible ? backButton.width : 0) - Style.space(30))
            // The open folder's own name comes last, so it is what stays.
            elide: root.folder === "" ? Text.ElideRight : Text.ElideLeft
            // What is being done follows the place it is done in.
            readonly property string action: root.searching ? "search"
              : (root.naming ? "newFolder" : (root.moving ? "moveNote" : ""))
            readonly property string place: root.folder === "" || root.searching ? strings.t("title") : logic.shownPath(root.folder)
            text: action === "" ? place
              : strings.t(Commons.I18n.rightToLeft ? "title.actionRtl" : "title.action").arg(place).arg(strings.t(action))
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.title
            font.bold: true
          }

          Text {
            id: counter
            readonly property int open: logic.openCount(root.notes)
            readonly property int selected: root.lastSelected - root.firstSelected + 1
            textFormat: Text.PlainText
            visible: root.searching ? root.finding : title.action === "" && root.notes.length > 0
            anchors.left: title.right
            anchors.leftMargin: Style.space(10)
            anchors.baseline: title.baseline
            text: root.searching
              ? strings.tn("count.found", root.results.total).arg(Commons.I18n.formatNumber(root.results.total))
              : (root.selecting ? strings.tn("count.selected", selected).arg(Commons.I18n.formatNumber(selected))
              : strings.tn("count.open", open).arg(Commons.I18n.formatNumber(open)))
            color: Qt.darker(root.foreground, 1.4)
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
          }

          Row {
            id: tools
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)

            // Holds the header's height while every button is hidden.
            Item { width: 1; height: clearButton.implicitHeight }

            PanelActionButton {
              visible: !root.searching && root.all.length > 0
              iconText: "󰍉"
              tooltipText: strings.t("searchTip")
              foreground: root.foreground
              fontFamily: root.fontFamily
              onClicked: root.startSearch()
            }
            PanelActionButton {
              visible: root.readable && !root.searching
              iconText: "󰉗"
              tooltipText: strings.t("newFolder")
              foreground: root.foreground
              fontFamily: root.fontFamily
              onClicked: root.startNaming()
            }
            PanelActionButton {
              visible: root.history.length > 0 && !root.searching
              iconText: "󰕌"
              tooltipText: strings.t("undo")
              foreground: root.foreground
              fontFamily: root.fontFamily
              onClicked: root.undo()
            }
            PanelActionButton {
              id: clearButton
              visible: root.doneNotes > 0 && !root.searching
              iconText: "󰗩"
              tooltipText: strings.t("clearDone")
              foreground: root.foreground
              hoverColor: Commons.Color.urgent
              fontFamily: root.fontFamily
              onClicked: root.clearDone()
            }
          }
        }

        TextField {
          id: input
          width: parent.width
          enabled: root.readable
          maximumLength: root.naming ? logic.maxName : logic.maxLength
          placeholderText: strings.t(root.searching ? "placeholder.search" : (root.naming ? "placeholder.folder" : "placeholder"))
          foreground: root.foreground
          font.family: root.fontFamily
          onActiveFocusChanged: if (activeFocus) { root.typing = true; root.cursor = -1 }
          // The pointer may have marked a row; hovering never takes the
          // keyboard, so typing can't turn into list commands.
          onTextEdited: root.cursor = -1
          Keys.onPressed: function(event) {
            if (root.searching) {
              if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.goTo(root.hit)
              else if (event.key === Qt.Key_Escape || (event.key === Qt.Key_Backspace && text === "")) root.endSearch()
              else if (root.isCtrl(event, Qt.Key_C, "c") && selectedText === "")
                root.copy(root.results.hits[root.hit] ? [root.results.hits[root.hit].entry] : [])
              else if (event.key === Qt.Key_Down) root.moveHit(1)
              else if (event.key === Qt.Key_Up) root.moveHit(-1)
              else if (event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab) return
              event.accepted = true
              return
            }
            if (event.text === "/" && text === "" && !root.naming && root.all.length > 0) root.startSearch()
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
              var added = root.naming ? root.addFolder(text)
                : ((event.modifiers & Qt.ShiftModifier) ? root.addLonger(text) : root.add(text))
              if (added) { clear(); flick.contentY = 0 }
            } else if (event.key === Qt.Key_Escape) {
              if (root.naming) { root.naming = false; root.problem = "" }
              else if (root.moving) root.moving = null
              else root.close()
            } else if (root.isCtrl(event, Qt.Key_F, "f")) root.startNaming()
            // With nothing typed, the arrow has no text to move through.
            else if (event.key === (LayoutMirroring.enabled ? Qt.Key_Right : Qt.Key_Left)
              && text === "" && root.folder !== "") root.leaveFolder()
            else if (event.key === Qt.Key_Down) root.focusList()
            else if (event.key === Qt.Key_Tab) root.switchPanel(1)
            else if (event.key === Qt.Key_Backtab) root.switchPanel(-1)
            else return
            event.accepted = true
          }
        }

        Text {
          textFormat: Text.PlainText
          visible: text !== ""
          width: parent.width
          wrapMode: Text.Wrap
          horizontalAlignment: Text.AlignLeft
          text: root.readable ? root.problem : strings.t("error.read").arg(root.filePath)
          color: Commons.Color.urgent
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall
        }

        Text {
          textFormat: Text.PlainText
          visible: root.readable && (root.finding ? root.results.total === 0 : root.notes.length === 0)
          width: parent.width
          topPadding: Style.space(14)
          bottomPadding: Style.space(14)
          horizontalAlignment: Text.AlignHCenter
          text: strings.t(root.finding ? "empty.search" : (root.folder === "" ? "empty" : "empty.folder"))
          color: Qt.darker(root.foreground, 1.4)
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
        }

        Flickable {
          id: flick
          visible: root.finding ? root.results.hits.length > 0 : root.notes.length > 0
          width: parent.width
          height: Math.min(contentHeight, Style.space(400))
          contentWidth: width
          contentHeight: root.finding ? foundList.implicitHeight : list.implicitHeight
          clip: true
          boundsBehavior: Flickable.StopAtBounds
          interactive: contentHeight > height
          onContentYChanged: keys.growSoon()
          Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }

          // Keeps the text cursor in view, once the row has taken its new size.
          function followSoon(item, top, bottom) { Qt.callLater(follow, item, top, bottom) }
          function follow(item, top, bottom) {
            if (!item.editing) return
            list.forceLayout()
            if (item.y + top < contentY) contentY = Math.max(0, item.y + top)
            else if (item.y + bottom > contentY + height) contentY = item.y + bottom - height
          }

          function reveal(item) {
            if (item.y < contentY || item.height > height) contentY = item.y
            else if (item.y + item.height > contentY + height) contentY = item.y + item.height - height
          }

          Column {
            id: list
            visible: !root.finding
            width: flick.width
            spacing: Style.space(2)

            Repeater {
              id: rows
              model: slots

              NoteRow {
                required property int index
                visible: index < keys.rowCount
                width: list.width
                note: root.notes[index] || ({ text: "", done: false })
                folder: logic.isFolder(note)
                openNotes: folder ? logic.openCount(note.notes) : 0
                picked: root.isPicked(note)
                hasCursor: root.cursor === index
                current: root.selecting && index >= root.firstSelected && index <= root.lastSelected
                jumping: root.jumping
                editing: root.editIndex === index
                draft: root.editDraft
                maxLength: folder ? logic.maxName : logic.maxLength
                updated: folder ? "" : root.shownDate(note.updated)
                linked: folder ? "" : logic.linked(note.text)
                foreground: root.foreground
                fontFamily: root.fontFamily
                expanded: hasCursor && root.expanded
                expandTip: strings.t("expand")
                collapseTip: strings.t("collapse")
                sendTip: strings.t("send")
                editTip: strings.t("edit")
                deleteTip: strings.t("delete")
                onHasCursorChanged: if (hasCursor) flick.reveal(this)
                onHeightChanged: if (expanded) flick.reveal(this)
                onExpandRequested: { root.anchor = -1; root.cursor = index; root.expanded = !root.expanded }
                onPointed: function(x, y) { root.pointAt(index, x, y) }
                onToggled: { root.anchor = -1; root.cursor = index; root.activate(index) }
                onLinkClicked: function(url) { root.openLink(url) }
                onSendRequested: root.sendToClaude(index)
                onEditRequested: root.startEdit(index)
                onDeleteRequested: root.deleteAt(index)
                onDrafted: function(text) { if (editing) root.editDraft = text }
                onCaretMoved: function(top, bottom) { flick.followSoon(this, top, bottom) }
                onEditingChanged: if (!editing && hasCursor) Qt.callLater(keys.show, index)
                onCommitted: function(text) { root.endEdit(text) }
                onCanceled: root.endEdit("")
              }
            }
          }

          // Search results, apart from the list so that it needn't be rebuilt.
          Column {
            id: foundList
            visible: root.finding
            width: flick.width
            spacing: Style.space(2)

            Repeater {
              model: foundSlots

              NoteRow {
                required property int index
                readonly property var found: root.results.hits[index] || null
                visible: index < keys.foundCount
                width: foundList.width
                result: true
                note: found ? found.entry : ({ text: "", done: false })
                markup: found ? logic.marked(found, root.query, String(root.foreground)) : ""
                place: found ? logic.lastName(found.folder) : ""
                folder: logic.isFolder(note)
                openNotes: folder ? logic.openCount(note.notes) : 0
                hasCursor: root.hit === index
                foreground: root.foreground
                fontFamily: root.fontFamily
                onHasCursorChanged: if (hasCursor) flick.reveal(this)
                onPointed: function(x, y) { root.pointAt(index, x, y) }
                onToggled: root.goTo(index)
              }
            }
          }
        }

        Text {
          textFormat: Text.PlainText
          // Always room for two lines, so a shorter hint doesn't move anything.
          height: Math.max(implicitHeight, implicitHeight / Math.max(1, lineCount) * 2)
          width: parent.width
          wrapMode: Text.Wrap
          horizontalAlignment: Text.AlignLeft
          text: root.said !== "" ? root.said
            : keys.hints().map(function(key) { return strings.t("hint." + key) }).concat(keys.room())
              .map(function(hint) { return hint.replace(/ /g, "\u00a0") }).join("\u00a0· ")
          color: Qt.darker(root.foreground, 1.6)
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
        }
      }
    }
  }
}
