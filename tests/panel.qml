import QtQuick
import QtTest
import Quickshell
import Quickshell.Io

// Drives the real panel with key presses. tests/run copies this beside links to
// Omarchy's shell, starts it on an invisible screen and reads what it logs.
ShellRoot {
  id: shell

  property var w
  property var events
  property var card
  property int step: 0
  property var heights: []

  function key(k, modifiers) { events.keyClick(k, modifiers || 0, -1) }
  function type(text) { for (var i = 0; i < text.length; i++) events.keyClickChar(text[i], 0, -1) }
  // Presses a key by its place, whatever the layout makes of it.
  readonly property var places: ({ e: 18, u: 22, x: 45, c: 46, n: 49, m: 50, f: 33, j: 36, k: 37, "/": 53,
    esc: 1, enter: 28, space: 57, up: 103, left: 105, right: 106, down: 108 })
  function press(name) { keyboard.write((name.indexOf("ctrl ") === 0 ? "ctrl " + places[name.slice(5)] : places[name]) + "\n") }
  function check(name, actual, expected) {
    var a = JSON.stringify(actual), e = JSON.stringify(expected)
    console.log(a === e ? "PASS " + name : "FAIL " + name + ": got " + a + ", expected " + e)
  }
  function under(name, ms, limit) { console.log((ms <= limit ? "PASS " : "FAIL ") + name + ": " + ms.toFixed(1) + " ms, limit " + limit) }
  function time(name, limit, count, action) {
    var start = Date.now()
    for (var i = 0; i < count; i++) action(i)
    under(name, (Date.now() - start) / count, limit)
  }
  function shot(name) {
    card.grabToImage(function(image) { check("picture " + name, image.saveToFile(Quickshell.env("SHOTS") + "/" + name + ".png"), true) },
      Qt.size(card.width * 2, card.height * 2))
  }
  function flick(item) {
    for (var i = 0; i < item.children.length; i++) {
      var found = item.children[i].reveal ? item.children[i] : flick(item.children[i])
      if (found) return found
    }
    return null
  }
  function rows() { return Array.from(flick(w.view).contentItem.children[0].children).filter(function(c) { return !!c.note && c.visible }) }
  function selected() {
    var list = flick(w.view), row = rows().filter(function(c) { return c.hasCursor })[0]
    return row ? { text: row.note.text, inView: row.y >= list.contentY - 1 && row.y + row.height <= list.contentY + list.height + 1 } : null
  }
  function names() { return w.notes.map(function(n) { return n.text }) }
  function seen() { if (card.opacity > 0) heights.push(Math.round(card.height)) }

  Connections { target: shell.card; function onHeightChanged() { shell.seen() } }

  property var suites: ({
    keys: [
      function() { type("dra/"); check("a slash inside a note is typed", w.view.input.text, "dra/"); key(Qt.Key_Backspace); key(Qt.Key_Down); type("/") },
      function() { check("/ searches", w.searching, true); type("ha") },
      function() { check("results in order", w.results.hits.map(function(h) { return h.entry.text.slice(0, 7) }), ["Habit t", "Weekend", "Pomodor"]); key(Qt.Key_Down); check("down chooses", w.hit, 1); key(Qt.Key_Up); key(Qt.Key_Return) },
      function() { check("Enter goes to the note", [w.folder, w.cursor, w.searching], ["Lab ideas", 0, false]); check("the draft is put back", w.view.input.text, "dra"); type("/zzz"); check("nothing found", w.results.total, 0); key(Qt.Key_Escape); check("Esc leaves the search only", [w.searching, w.opened], [false, true]) },
      function() { w.view.input.clear(); key(Qt.Key_Left); check("left leaves the folder", w.folder, ""); w.cursor = 3; key(Qt.Key_Right); check("right shows a long note", w.expanded, true); key(Qt.Key_Left); check("left folds it", w.expanded, false) },
      function() { type("f"); check("F names a folder", w.naming, true); type("Books"); key(Qt.Key_Return); check("the folder is made", names()[0], "Books"); key(Qt.Key_Down); key(Qt.Key_Right); check("right opens it", w.folder, "Books") },
      function() { type("Dune"); key(Qt.Key_Return); check("a note goes in the open folder", names(), ["Dune"]); key(Qt.Key_Down); key(Qt.Key_Space); check("Space ticks", w.notes[0].done, true); key(Qt.Key_Left) },
      function() { w.cursor = 0; type("x"); check("X asks about a full folder", names()[0], "Books"); type("x"); check("X again deletes it", names()[0], "Lab ideas"); type("u"); check("U brings it back", w.all[0].notes.length, 1) },
      function() { w.cursor = 3; type("m"); w.cursor = 2; type("m"); check("M moves a note", w.all[2].notes.length, 3); key(Qt.Key_Escape); check("Esc closes", w.opened, false) }
    ],
    // Real layouts, through a keyboard of its own. The clipboard is read after.
    layout: [
      function() { press("down") },
      function() { check("down goes to the list", w.cursor, 0); press("j") },
      function() { check("J goes down", w.cursor, 1); press("k") },
      function() { check("K goes up", w.cursor, 0); w.cursor = 2; press("e") },
      function() { check("E edits", w.editIndex, 2); press("esc") },
      function() { press("m") },
      function() { check("M picks a note up", !!w.moving, true); press("esc") },
      function() { press("x") },
      function() { check("X deletes", names()[2].slice(0, 7), "Weekend"); press("u") },
      function() { check("U brings it back", names()[2], "Try the new terminal font"); press("f") },
      function() { check("F names a folder", w.naming, true); press("esc") },
      function() { press("down") }, function() { press("/") },
      function() { check("/ searches", w.searching, true); press("esc") },
      function() { press("down") }, function() { press("n") },
      function() { check("N goes to the typing line", w.view.input.activeFocus, true); press("e") },
      function() { check("letters are still typed there", [w.view.input.text.length, w.editIndex], [1, -1]); w.view.input.clear(); press("ctrl f") },
      function() { check("Ctrl+F names a folder", w.naming, true); press("esc") },
      function() { w.focusList(); w.cursor = 2; press("ctrl c") },
      function() { check("Ctrl+C doesn't start Claude", w.opened, true) }
    ],
    // The clipboard is read by tests/run afterwards.
    copy: [ function() { w.focusList(); w.cursor = 2; key(Qt.Key_C, Qt.ControlModifier); check("Ctrl+C doesn't start Claude", w.opened, true) } ],
    copyterminal: [ function() { w.focusList(); w.cursor = 1; key(Qt.Key_C, Qt.ControlModifier | Qt.ShiftModifier); check("Ctrl+Shift+C doesn't start Claude", w.opened, true) } ],
    // More than fits in one argument to a command.
    copybig: [ function() { w.focusList(); w.cursor = 0; key(Qt.Key_C, Qt.ControlModifier) } ],
    copysearch: [ function() { type("/habit") }, function() { key(Qt.Key_C, Qt.ControlModifier); check("copying keeps the search", w.searching, true) } ],
    // The size must not change while the panel can be seen, or it flickers.
    steady: [
      function() { heights = []; w.close(); w.view.input.focus = false; check("closing hides it at once", card.opacity, 0) },
      function() { check("nothing moves while closing", heights, []); w.open(); check("opening shows it at once", card.opacity, 1); w.view.input.forceActiveFocus() },
      function() { heights = []; w.focusList() },
      function() { check("nothing moves from typing to the list", heights, []) },
      function() { type("/ha") }, function() { heights = []; w.close(); w.view.input.focus = false },
      function() { check("nothing moves while closing a search", heights, []) }
    ],
    long: [
      function() { w.focusList(); check("only a page of rows is built", rows().length, 24); for (var i = 0; i < 60; i++) key(Qt.Key_Down) },
      function() { check("down goes past the page", selected(), { text: "Sample note number 60", inView: true }); type("/number 480"); key(Qt.Key_Return) },
      function() { check("a search goes far down", selected(), { text: "Sample note number 480", inView: true }); w.deleteAt(480); w.undo() },
      function() { check("undo keeps its place", selected(), { text: "Sample note number 480", inView: true }); w.close(); w.open() },
      function() { var list = flick(w.view); check("it opens at the top", [list.contentY, rows().length], [0, 24]); list.contentY = list.contentHeight - list.height },
      function() { check("scrolling builds more", rows().length > 24, true) }
    ],
    // With 500 notes. Limits are several times what an M1 Air takes.
    speed: [
      function() {
        w.focusList()
        time("move the cursor", 16, 20, function() { key(Qt.Key_Down) })
        time("tick", 16, 10, function() { key(Qt.Key_Space) })
        time("delete", 16, 10, function() { w.deleteAt(5) })
        time("reorder", 16, 10, function(i) { w.cursor = 5; w.reorder(i % 2 ? 1 : -1) })
        w.startSearch()
        time("each letter of a search", 30, 9, function(i) { type("number 48"[i]) })
      }
    ],
    screenshots: [
      function() { w.focusList(); w.cursor = 2 }, function() { shot("notes") },
      function() { w.cursor = 0; key(Qt.Key_Right) }, function() { shot("folder") },
      function() { key(Qt.Key_Left); type("/ha") }, function() { shot("search") },
      function() { key(Qt.Key_Escape); key(Qt.Key_Down); type("f"); type("Reading list") }, function() { shot("new-folder") },
      function() { w.view.input.clear(); key(Qt.Key_Escape); key(Qt.Key_Down); w.cursor = 3; key(Qt.Key_Right) }, function() { shot("long-note") },
      function() { key(Qt.Key_Left); w.cursor = 2; type("m"); w.cursor = 0 }, function() { shot("move") }
    ]
  })

  property var steps: [
    function() {
      var component = Qt.createComponent("file://" + Quickshell.env("PLUGIN") + "/BarWidget.qml")
      if (component.status !== Component.Ready) throw new Error(component.errorString())
      w = component.createObject(host, {})
    },
    function() { var start = Date.now(); w.open(); w.view; under("open", Date.now() - start, 60) },
    function() {
      events = eventMaker.createObject(w.view)
      var item = w.view
      while (item && item.shown === undefined) item = item.parent
      card = item
      w.focusInput()
    }
  ].concat(suites[Quickshell.env("SUITE")])

  PanelWindow {
    anchors { top: true; left: true; right: true }
    implicitHeight: 34
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    Item { id: host; width: 40; height: 30; anchors.centerIn: parent }
  }
  Component { id: eventMaker; TestEvent {} }
  Process {
    id: keyboard
    running: Quickshell.env("SUITE") === "layout"
    stdinEnabled: true
    command: [Quickshell.env("KEYBOARD"), Quickshell.env("LAYOUT"), Quickshell.env("GROUP")]
    onExited: function(code) { console.log("FAIL the test keyboard stopped: " + code) }
  }

  Timer {
    interval: 300; repeat: true; running: true
    onTriggered: {
      if (shell.step === shell.steps.length) { console.log("PASS finished"); Qt.quit(); return }
      try { shell.steps[shell.step++]() } catch (e) { console.log("FAIL " + e + " " + e.stack); Qt.quit() }
    }
  }
}
