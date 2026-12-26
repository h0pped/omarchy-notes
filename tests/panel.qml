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
  property string before: ""
  // Saves the file as another program would.
  function outside(entries) { otherProgram.setText(JSON.stringify(entries)) }
  FileView { id: otherProgram; path: Quickshell.env("XDG_DATA_HOME") + "/quick-notes/notes.json"; preload: false; atomicWrites: true; blockWrites: true }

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
  // How many lines the hints take; there is room for two.
  function hintLines() { var c = flick(w.view).parent.children; for (var i = c.length - 1; i >= 0; i--) if (c[i].lineCount) return c[i].lineCount }
  function editor() { return find(w.view, function(c) { return c.cursorRectangle !== undefined && c.wrapMode !== undefined && c.cursorDelegate !== undefined && c.lineCount !== undefined }) }
  function find(item, test) {
    for (var i = 0; i < item.children.length; i++) {
      var found = test(item.children[i]) ? item.children[i] : find(item.children[i], test)
      if (found) return found
    }
    return null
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
    edit: [
      function() { type("One"); key(Qt.Key_Return, Qt.ShiftModifier) },
      function() { check("Shift+Enter adds and keeps writing", [w.notes[w.editIndex].text, w.editDraft], ["One", "One\n"]); type("two"); key(Qt.Key_Return, Qt.ShiftModifier); type("  three"); key(Qt.Key_Return) },
      function() { check("Enter saves every line", [w.notes[2].text, w.editIndex], ["One\ntwo\n  three", -1]); check("it shows three lines", rows()[2].height > rows()[3].height * 1.4 || rows()[2].height > 50, true); type("e") },
      function() { type("zzz"); key(Qt.Key_Escape); check("Esc keeps the note as it was", w.notes[2].text, "One\ntwo\n  three"); check("Esc only leaves the edit", w.opened, true); type("e") },
      function() { type("!"); w.close(); check("closing saves the edit", w.notes[2].text, "One\ntwo\n  three!"); w.open() },
      function() { w.focusList(); w.cursor = 4; type("e") },
      function() { var e = editor(); check("the cursor starts at the end", e.cursorPosition, e.length); for (var i = 0; i < 60; i++) key(Qt.Key_Return, Qt.ShiftModifier); type("end") },
      function() {
        var e = editor(), list = flick(w.view), y = e.mapToItem(list, 0, e.cursorRectangle.y).y
        check("a tall edit keeps its cursor in view", y >= 0 && y + e.cursorRectangle.height <= list.height + 1, true)
        check("the hints still fit", hintLines() <= 2, true)
        e.text = "a".repeat(990); e.cursorPosition = 5; e.insert(5, "b".repeat(50))
        check("it takes no more than fits", [e.length, e.text.slice(990)], [1000, "a".repeat(10)]); key(Qt.Key_Escape)
      },
      function() { w.cursor = 2; type("e") },
      // Another program adds a note above the one being written.
      function() { type(" more"); outside([{ text: "From outside", done: false }].concat(w.all)) },
      function() { check("the edit goes along when the list changes", [w.notes[w.editIndex].text, w.editDraft], ["One\ntwo\n  three!", "One\ntwo\n  three! more"]); outside(w.all.filter(function(n) { return n.text.indexOf("One") !== 0 })) },
      function() { check("and is kept when its note is deleted", names().indexOf("One\ntwo\n  three! more") >= 0, true); key(Qt.Key_Down); w.focusList(); w.cursor = names().indexOf("Lab ideas"); type("e") },
      function() { type("Ideas"); key(Qt.Key_Return, Qt.ShiftModifier); check("a folder's name stays on one line", w.all.some(function(n) { return n.text === "Ideas" && !!n.notes }), true) }
    ],
    undo: [
      function() { before = JSON.stringify(w.all); w.focusList(); w.cursor = 2; key(Qt.Key_Space); type("e") },
      function() { type(" now"); key(Qt.Key_Return); key(Qt.Key_Down, Qt.ControlModifier); w.cursor = 3; type("m"); w.cursor = 0; type("m"); w.cursor = 0; key(Qt.Key_Right) },
      function() { type("x"); type("d"); check("D clears what is finished", names().indexOf("Pick a name for the lab"), -1); check("six changes to take back", w.history.length, 6); type("uu") },
      function() { check("U goes back into the folder", [w.folder, w.notes.length], ["Lab ideas", 5]); type("u"); check("then to where the note was", [w.folder, w.all[0].notes.length], ["", 4]); type("uuu"); check("and all the way", JSON.stringify(w.all) === before, true); check("nothing is left to undo", w.history.length, 0); type("u"); check("one more does nothing", JSON.stringify(w.all) === before, true) },
      function() { w.cursor = 2; type("x"); outside(w.all.concat([{ text: "From outside", done: false }])) },
      function() { type("u"); check("undo leaves changes from outside alone", [w.history.length, names().indexOf("From outside") >= 0], [0, true]) }
    ],
    // tests/panel looks at what was opened and what was sent to Claude.
    link: [
      function() { outside([{ text: "Read this\nat https://example.org/a?b=1&c=2, soon", done: true }].concat(w.all)) },
      function() { w.focusList(); w.cursor = 0 },
      function() { check("the hints fit with a link", hintLines() <= 2, true); type("o"); check("O closes the panel", w.opened, false) }
    ],
    linkclick: [
      function() { outside([{ text: "https://example.org/a?b=1&c=2", done: false }].concat(w.all)) },
      function() { w.focusList(); var row = rows()[0]; events.mouseClick(row, 12, row.height / 2, Qt.LeftButton, 0, -1); check("a click beside the link ticks", [w.notes[5].text.slice(0, 5), w.notes[5].done], ["https", true])
        row = rows()[5]; events.mouseClick(row, 60, row.height / 2, Qt.LeftButton, 0, -1); check("a click on it opens it instead", [w.notes[5].done, w.opened], [true, false]) }
    ],
    claude: [ function() { w.focusList(); w.cursor = 2; type("c"); check("C closes the panel", w.opened, false) } ],
    claudefolder: [
      function() { w.focusList(); w.cursor = 0; type("c"); check("C on a folder closes the panel", w.opened, false) }
    ],
    select: [
      function() { before = JSON.stringify(w.all); w.focusList(); w.cursor = 2; key(Qt.Key_Down, Qt.ShiftModifier); key(Qt.Key_Down, Qt.ShiftModifier) },
      function() {
        check("Shift+down selects", rows().map(function(r) { return r.current }), [false, false, true, true, true, false]); check("the hints fit", hintLines() <= 2, true)
        check("all look selected alike", [Qt.colorEqual(rows()[4].fill, rows()[3].currentFill), Qt.colorEqual(rows()[5].fill, rows()[5].currentFill)], [true, false])
        key(Qt.Key_Up, Qt.ShiftModifier); check("Shift+up takes one back", [w.firstSelected, w.lastSelected], [2, 3])
        for (var i = 0; i < 9; i++) key(Qt.Key_Up, Qt.ShiftModifier); check("it goes up past its start, and stops at the top", [w.firstSelected, w.lastSelected, w.typing], [0, 2, false])
        key(Qt.Key_Down); check("an arrow alone ends it", [w.selecting, w.cursor], [false, 1])
        key(Qt.Key_Down, Qt.ShiftModifier); key(Qt.Key_Escape); check("so does Esc, and only it", [w.selecting, w.opened], [false, true])
        w.pointer = { x: 0, y: 0 }; w.cursor = 2; key(Qt.Key_Down, Qt.ShiftModifier); w.pointAt(5, 9, 9); check("the pointer leaves it alone", [w.firstSelected, w.lastSelected], [2, 3])
        key(Qt.Key_Space); check("Space ticks them all", w.notes.slice(2).map(function(n) { return n.text.slice(0, 5) + (n.done ? "+" : "") }), ["Water", "Try t+", "Weeke+", "Set u+"]); type("u")
        w.cursor = 2; key(Qt.Key_Down, Qt.ShiftModifier); type("m"); w.cursor = 1; type("m")
        check("M moves them all, in order", w.all[1].notes.map(function(n) { return n.text.slice(0, 7) }), ["Try the", "Weekend", "Coffee ", "Oat mil"]); type("u")
        w.cursor = 1; key(Qt.Key_Down, Qt.ShiftModifier); type("x"); check("X asks about a folder in it", names().length, 6); type("x"); check("X deletes them all", [names()[0], names()[1].slice(0, 7), names().length, w.cursor], ["Lab ideas", "Weekend", 4, 1])
        type("u"); check("each was one change", JSON.stringify(w.all) === before, true)
      }
    ],
    reorder: [
      function() { before = JSON.stringify(w.all); w.focusList(); w.cursor = 2; key(Qt.Key_Down, Qt.ShiftModifier); key(Qt.Key_Down, Qt.ControlModifier) },
      function() {
        function order() { return names().map(function(n) { return n.slice(0, 3) }).join(" ") }
        check("Ctrl+down moves all that is selected", order(), "Lab Gro Wat Try Wee Set"); check("it stays selected", [w.firstSelected, w.lastSelected, w.cursor], [3, 4, 4])
        key(Qt.Key_Down, Qt.ControlModifier); check("and again", order(), "Lab Gro Wat Set Try Wee")
        check("the highlight is there at once", rows().map(function(r) { return Qt.colorEqual(r.shade, r.hasCursor ? r.fill : r.current ? r.currentFill : "transparent") && (r.shade.a > 0) }), [false, false, false, false, true, true])
        key(Qt.Key_Down, Qt.ControlModifier); check("it stops at the end", [order(), w.firstSelected, w.lastSelected], ["Lab Gro Wat Set Try Wee", 4, 5])
        type("uu"); check("each step can be undone", JSON.stringify(w.all) === before, true)
        // Selected from the bottom up, so the cursor is on the first.
        w.cursor = 4; key(Qt.Key_Up, Qt.ShiftModifier); for (var i = 0; i < 5; i++) key(Qt.Key_Up, Qt.ControlModifier)
        check("Ctrl+up goes to the top and stops", [order(), w.cursor, w.anchor], ["Wee Wat Lab Gro Try Set", 0, 1])
        key(Qt.Key_Escape); key(Qt.Key_Down, Qt.ControlModifier); check("one alone still moves", [order(), w.cursor, w.selecting], ["Wat Wee Lab Gro Try Set", 1, false])
      }
    ],
    ticks: [
      function() { w.focusList(); w.cursor = 2; key(Qt.Key_Space); check("a ticked note goes first among the finished", names().map(function(n) { return n.slice(0, 5) }), ["Lab i", "Groce", "Weeke", "Water", "Try t", "Set u"]); check("the cursor is on the next one", selected().text.slice(0, 5), "Weeke") },
      function() { key(Qt.Key_Right); check("it is unfolded", w.expanded, true); key(Qt.Key_Space); check("the next is folded", [w.expanded, selected().text], [false, "Water the plants"]) },
      function() { w.cursor = 5; key(Qt.Key_Space); check("an unticked note goes to the top, below the folders", [names()[2], w.notes[2].done], ["Set up the SSH key", false]); type("uuu"); check("U takes each back", names()[2].slice(0, 5), "Try t") },
      function() { w.cursor = 5; type("m"); w.cursor = 1; type("m"); check("a finished note moves below the open ones", w.all[1].notes.map(function(n) { return n.text }), ["Coffee beans", "Oat milk", "Set up the SSH key"]) }
    ],
    subfolders: [
      function() { w.focusList(); w.cursor = 0; key(Qt.Key_Right); type("f"); check("F works in a folder", w.naming, true); type("Later"); key(Qt.Key_Return) },
      function() { check("the folder is made there", [names()[0], w.all.length], ["Later", 6]); key(Qt.Key_Down); key(Qt.Key_Right); check("right goes deeper", w.folder, "Lab ideas\nLater"); type("Deep note"); key(Qt.Key_Return) },
      function() { type("/later deep"); key(Qt.Key_Escape); key(Qt.Key_F, Qt.ControlModifier); type("lab ideas"); key(Qt.Key_Return); check("the same name fits elsewhere", names(), ["lab ideas", "Deep note"])
        key(Qt.Key_F, Qt.ControlModifier); type("LAB IDEAS"); key(Qt.Key_Return); check("but not twice in one place", [w.naming, w.problem !== ""], [true, true]); w.view.input.clear(); key(Qt.Key_Escape) },
      function() { key(Qt.Key_Left); check("left goes up one", [w.folder, w.cursor], ["Lab ideas", 0]); check("the count takes in what is deeper", rows()[0].openNotes, 1)
        key(Qt.Key_Left); check("and up again", [w.folder, w.cursor], ["", 0]); type("/deep"); key(Qt.Key_Return); check("search goes all the way in", [w.folder, w.cursor], ["Lab ideas\nLater", 1]) },
      // The note goes up with M on the folder it was in, though all beside that is folders.
      function() { type("m"); key(Qt.Key_Left); type("m"); check("M after going up puts it there", [w.folder, names()[1], w.moving], ["Lab ideas", "Deep note", null]); type("u"); check("U puts it back in", [w.folder, names().indexOf("Deep note"), w.notes[0].notes.length], ["Lab ideas", -1, 2]) },
      function() { w.cursor = 0; type("m"); check("a folder is picked up", [rows()[0].picked, rows()[1].picked], [true, false]); key(Qt.Key_Right); type("m")
        w.focusList(); check("a folder can't go in itself", [!!w.moving, w.problem !== ""], [true, true]); key(Qt.Key_Left); key(Qt.Key_Left); w.cursor = 1; type("m")
        check("M moves it with all it holds", [w.all[1].notes[0].text, w.all[1].notes[0].notes.map(function(n) { return n.text })], ["Later", ["lab ideas", "Deep note"]]) },
      function() { w.cursor = 1; key(Qt.Key_Right); w.cursor = 0; key(Qt.Key_Right); w.focusList(); w.cursor = 0; type("m"); key(Qt.Key_Left); key(Qt.Key_Left); type("m"); check("not where its name is taken", [w.problem !== "", w.all.length], [true, 6]); key(Qt.Key_Escape) },
      function() { w.cursor = 1; key(Qt.Key_Right); w.cursor = 0; type("e") }, function() { type("Soon"); key(Qt.Key_Return); check("E renames", w.all[1].notes[0].text, "Soon"); type("x"); check("X asks", names()[0], "Soon"); type("x"); check("X deletes", names(), ["Coffee beans", "Oat milk"]); type("u") },
      function() { w.cursor = 0; key(Qt.Key_Right); outside(w.all.map(function(n) { return n.text === "Groceries" ? { text: n.text, notes: n.notes.slice(1) } : n })) },
      function() { check("when it is deleted elsewhere, the one around it opens", w.folder, "Groceries") }
    ],
    dates: [
      function() { outside([{ text: "old", done: false, updated: "2020-03-05T12:00:00Z" }, { text: "none", done: false }, { text: "no such day", done: false, updated: "2026-02-31T10:00:00Z" }]) },
      function() { check("a date from another year has it", rows()[0].updated, "5 Mar 2020"); check("no date shows nothing", rows()[1].updated, ""); check("nor does a broken one show as such", /invalid|nan/i.test(rows()[2].updated), false) },
      function() { type("new"); key(Qt.Key_Return); check("a new note shows the time", /^\d\d:\d\d$/.test(rows()[0].updated), true)
        w.focusList(); w.cursor = 1; type("e"); key(Qt.Key_Return); check("an edit that changes nothing keeps it", rows()[1].updated, "5 Mar 2020"); key(Qt.Key_Down, Qt.ControlModifier); check("so does moving it", rows()[2].updated, "5 Mar 2020")
        key(Qt.Key_Space); check("a tick is an update", /:/.test(rows()[3].updated), true); type("u"); check("undo takes that back", rows()[2].updated, "5 Mar 2020"); check("and it was saved", w.all[2].updated, "2020-03-05T12:00:00Z") }
    ],
    claudesub: [
      function() { outside([{ text: "Work", notes: [{ text: "Ideas", notes: [{ text: "Deeper", notes: [{ text: "one", done: false }, { text: "no", done: true }] }, { text: "two", done: false }] }] }].concat(w.all)) },
      function() { w.focusList(); w.cursor = 0; key(Qt.Key_Right); type("c"); check("C closes the panel", w.opened, false) }
    ],
    copyselect: [ function() { w.focusList(); w.cursor = 1; key(Qt.Key_Down, Qt.ShiftModifier); key(Qt.Key_C, Qt.ControlModifier) }, function() { check("it stays selected", w.selecting, true) } ],
    claudeselect: [ function() { w.focusList(); w.cursor = 5; key(Qt.Key_Up, Qt.ShiftModifier); type("c"); check("C closes the panel", w.opened, false) } ],
    // The most hints there can be, in every place.
    hints: [
      function() { w.focusList(); w.cursor = 2 }, function() { check("fits before any change", hintLines() <= 2, true); type("d") },
      function() { check("fits with only undo", hintLines() <= 2, true); type("u") },
      function() { outside([{ text: "Lab", notes: [{ text: "x ".repeat(300) + "https://a.org", done: false }, { text: "short", done: false }, { text: "b", done: true }, { text: "In here", notes: [{ text: "c", done: true }, { text: "d", done: false }] }] }].concat(w.all)) },
      function() { w.focusList(); w.cursor = 1; w.reorder(1); check("fits typing", hintLines() <= 2, true) },
      function() { w.cursor = 0; check("fits a folder", hintLines() <= 2, true) }, function() { w.cursor = 3; check("fits a note", hintLines() <= 2, true) },
      function() { w.cursor = 0; key(Qt.Key_Right) },
      function() { w.cursor = 1; key(Qt.Key_Space); w.undo(); key(Qt.Key_Space); w.cursor = 0 }, function() { check("fits a long note with a link, in a folder", hintLines() <= 2, true) },
      function() { w.cursor = 2; check("fits a note in a folder", hintLines() <= 2, true) }, function() { w.cursor = 1; check("fits a folder in a folder", hintLines() <= 2, true) },
      function() { w.focusInput(); check("fits typing in a folder", hintLines() <= 2, true); w.history = [] }, function() { w.focusList(); w.cursor = 2; check("fits a note in a folder with nothing to undo", hintLines() <= 2, true) },
      function() { w.cursor = 0; check("fits a long one there", hintLines() <= 2, true) }
    ],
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
      function() { key(Qt.Key_Left); w.cursor = 2; type("m"); w.cursor = 0 }, function() { shot("move") },
      function() {
        key(Qt.Key_Escape)
        outside([{ text: "Rust book club", notes: [{ text: "Read before Friday:\nhttps://doc.rust-lang.org/book\n\nThen try:\n  - ownership\n  - borrowing", done: false }, { text: "Pick a day", done: true, updated: "2026-12-14T10:00:00Z" }] }].concat(w.all))
      },
      function() { w.cursor = 0; key(Qt.Key_Right) }, function() { shot("link") },
      function() { type("e"); key(Qt.Key_Return, Qt.ShiftModifier); type("  - lifetimes") }, function() { shot("edit") },
      function() { key(Qt.Key_Escape); key(Qt.Key_Left); w.cursor = 1; key(Qt.Key_Right) },
      function() { w.cursor = 0; key(Qt.Key_Down, Qt.ShiftModifier); key(Qt.Key_Down, Qt.ShiftModifier) }, function() { shot("select") },
      function() { outside([{ text: "Travel", notes: [{ text: "Lisbon", notes: [{ text: "Food", notes: [{ text: "Pastel de nata", done: false }, { text: "Time Out Market", done: false }] }, { text: "Places", notes: [{ text: "Belém Tower", done: false }] }, { text: "Book the flights", done: false, updated: "2026-12-20T10:00:00Z" }, { text: "Learn to say thank you", done: true, updated: "2026-11-30T10:00:00Z" }] }] }].concat(w.all)); w.open() },
      function() { w.focusList(); w.cursor = 0; key(Qt.Key_Right) }, function() { key(Qt.Key_Right) }, function() { shot("subfolders") }
    ]
  })

  property var steps: [
    function() {
      var component = Qt.createComponent("file://" + Quickshell.env("PLUGIN") + "/BarWidget.qml")
      if (component.status !== Component.Ready) throw new Error(component.errorString())
      w = component.createObject(host, {})
    },
    function() { var start = Date.now(); w.open(); w.view; 
      // Only the speed suite runs alone; beside others this says how busy they are.
      if (Quickshell.env("SUITE") === "speed") under("open", Date.now() - start, 60) },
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
    // Not a repeating one: a key press lets other events in, so that could start
    // the next step in the middle of this one.
    id: next; interval: 300; running: true
    onTriggered: {
      if (shell.step === shell.steps.length) { console.log("PASS finished"); Qt.quit(); return }
      try { shell.steps[shell.step++]() } catch (e) { console.log("FAIL " + e + " " + e.stack); Qt.quit() }
      next.restart()
    }
  }
}
