import QtQuick
import QtTest
import ".."

// The list logic in Logic.qml, without any interface.
TestCase {
  id: test
  name: "logic"

  Logic { id: logic }

  function note(text, done) { return { text: text, done: done === true } }
  function folder(text, notes) { return { text: text, notes: notes || [] } }
  function texts(list) { return list.map(function(n) { return n.text }) }
  function same(actual, expected) { compare(JSON.stringify(actual), JSON.stringify(expected)) }
  function many(count) { var list = []; for (var i = 0; i < count; i++) list.push({ text: "x" }); return list }

  function test_reads_its_own_files() {
    same(logic.parse(""), [])
    same(logic.parse('[{"text":"a"}]'), [note("a")])
    var list = [folder("Work", [note("b", true)]), note("a")]
    same(logic.parse(logic.serialize(list)), list)
  }

  function test_refuses_anything_else() {
    var bad = ["{", "{}", '[{"text":1}]', '[{"text":"F","notes":[{"text":"G","notes":[]},{"text":"g","notes":[]}]}]',
      '[{"text":"F","notes":[]},{"text":"f","notes":[]}]', JSON.stringify(many(501)),
      JSON.stringify([{ text: "F", notes: many(500) }]), JSON.stringify([folder("F", [folder("G", many(499))])]), JSON.stringify([{ text: "x".repeat(1001) }])]
    bad.forEach(function(text) { verify(logic.parse(text) === null, text.slice(0, 60)) })
  }

  function test_dates_what_is_written_or_ticked() {
    var at = "2026-12-26T14:05:00Z", old = "2025-01-02T03:04:05Z", dated = { text: "a", done: true, updated: old }
    same(logic.parse(JSON.stringify([dated])), [dated])
    ;["yesterday", "2026-99-99T10:00:00Z", 5, null, "<b>"].forEach(function(bad) {
      same(logic.parse(JSON.stringify([{ text: "a", updated: bad }])), [note("a")])
    })
    compare(logic.stamp(new Date(Date.UTC(2026, 11, 26, 14, 5, 0, 7))), at)
    compare(logic.add([dated], "b", at)[0].updated, at)
    compare(logic.rename([dated], 0, "b", at)[0].updated, at)
    same(logic.toggle([dated, note("b")], 0, 1, at).map(function(n) { return n.updated }), [at, old])
    compare(logic.transfer([folder("F"), dated], dated, "", "F")[0].notes[0].updated, old)
    verify(logic.rename([folder("F")], 0, "G", at)[0].updated === undefined)
  }

  function test_shows_dates_short() {
    var today = new Date(2026, 11, 26, 9)
    compare(logic.dateFormat(new Date(2026, 11, 26, 0, 1), today), "HH:mm")
    compare(logic.dateFormat(new Date(2026, 11, 25, 23, 59), today), "d MMM")
    compare(logic.dateFormat(new Date(2025, 11, 26, 9), today), "d MMM yyyy")
  }

  function test_adds_below_the_folders() {
    same(texts(logic.add([folder("Work"), note("a")], "new")), ["Work", "new", "a"])
  }

  function test_moves_between_folders() {
    var list = [folder("Work"), note("a"), note("b", true)], before = JSON.stringify(list)
    var moved = logic.transfer(list, note("b"), "", "Work")
    same(moved, [folder("Work", [note("b", true)]), note("a")])
    same(texts(logic.transfer(moved, note("b"), "Work", "")), ["Work", "a", "b"])
    verify(logic.transfer(list, note("gone"), "", "Work") === null)
    verify(logic.transfer(list, note("a"), "", "Gone") === null)
    compare(JSON.stringify(list), before)
  }

  // Work holds x and Ideas, which holds Deep and y.
  readonly property var nested: [folder("Work", [folder("Ideas", [folder("Deep"), note("y")]), note("x", true)]), folder("ideas"), note("a")]

  function test_reads_folders_in_folders() {
    same(logic.parse(logic.serialize(nested)), nested)
    compare(logic.parse('[{"text":"a\\nb","notes":[]}]')[0].text, "a b")
    var deep = []; for (var i = 0; i < 500; i++) deep = [folder("F", deep)]
    compare(logic.count(logic.parse(JSON.stringify(deep))), 500)
    compare(logic.searchIndex(deep).length, 500)
    compare(logic.count(nested), 7)
    compare(logic.openCount(nested), 2)
  }

  function test_finds_and_changes_a_folder_by_path() {
    same(texts(logic.level(nested, "Work\nIdeas")), ["Deep", "y"])
    verify(logic.find(nested, "Work\nGone") === null)
    verify(logic.find(nested, "Ideas\nDeep") === null)
    var next = logic.withLevel(nested, "Work\nIdeas", [note("z")])
    same(next, [folder("Work", [folder("Ideas", [note("z")]), note("x", true)]), folder("ideas"), note("a")])
    same(logic.withLevel(nested, "Work\nGone", []), nested)
    compare(logic.parentOf("a\nb\nc"), "a\nb")
    compare(logic.parentOf("a"), "")
    compare(logic.lastName("a\nb"), "b")
    verify(logic.within("a\nb", "a") && logic.within("a", "a") && !logic.within("ab", "a"))
  }

  function test_moves_folders() {
    var moved = logic.transferAll(nested, [folder("Ideas"), note("x")], "Work", "")
    same(texts(moved), ["Ideas", "Work", "ideas", "a", "x"])
    same(moved[0].notes, nested[0].notes[0].notes)
    var up = logic.transfer(nested, folder("Deep"), "Work\nIdeas", "Work")
    same(texts(up[0].notes), ["Deep", "Ideas", "x"])
    compare(logic.refusal(nested, [folder("Ideas")], "Work", ""), "taken")
    compare(logic.refusal(nested, [folder("Work")], "", "Work\nIdeas"), "inside")
    compare(logic.refusal(nested, [folder("Work")], "", "Work"), "inside")
    compare(logic.refusal(nested, [folder("Deep"), note("y")], "Work\nIdeas", ""), "")
    compare(logic.refusal(nested, [note("Work")], "", "Work"), "")
  }

  function test_lists_folders_in_folders() {
    compare(logic.copyText([nested[0]]), "- Ideas\n  - Deep\n  - y\n- x")
    var text = logic.prompt([nested[0].notes[0]], "/f", "Work")
    verify(text.indexOf('"Work / Ideas" folder of my quick notes that I want you to implement:\n\n- y\n\nIf') > 0, text)
    verify(logic.prompt([nested[0]], "/f", "").indexOf(":\n\n- Ideas\n  - y\n\nIf") > 0)
    compare(logic.prompt([folder("A", [folder("B", [folder("C"), note("n", true)])])], "/f", ""), "")
    same(logic.search(logic.searchIndex(nested), "work ideas y").hits.map(function(h) { return [h.folder, h.index] }), [["Work\nIdeas", 1]])
  }

  function test_counts_and_renames() {
    var list = [folder("Work", [note("b", true), note("c")]), note("a")]
    compare(logic.count(list), 4)
    compare(logic.openCount(list), 2)
    compare(logic.rename(list, 0, "Home")[0].text, "Home")
  }

  function test_keeps_lines_and_indents() {
    compare(logic.clean("  a  \r\n  b\t\n\n\n\nc\n "), "a\n  b\n\nc")
    compare(logic.clean(" \n "), "")
    compare(logic.cleanName(" a\n b "), "a b")
  }

  function test_finds_links() {
    function urls(text) { return logic.links(text).map(function(l) { return l.url }) }
    same(urls("see https://a.org/x?y=1&z=2, or (www.b.org)."), ["https://a.org/x?y=1&z=2", "https://www.b.org"])
    same(urls("https://en.wikipedia.org/wiki/Set_(game)"), ["https://en.wikipedia.org/wiki/Set_(game)"])
    same(urls("http:// www. javascript:alert(1) file:///etc/passwd a.b"), [])
  }

  function test_links_escape_the_rest() {
    compare(logic.linked("no link <b>"), "")
    compare(logic.linked('<img> https://a.org/?q=1&r=2"x\n  b'),
      '&lt;img&gt; <a href="https://a.org/?q=1&r=2">https://a.org/?q=1&amp;r=2</a>&quot;x<br>&nbsp;&nbsp;b')
  }

  function test_prompts_with_a_note_or_a_folder() {
    verify(logic.prompt([note("a\nb")], "/f", "").indexOf(":\n\na\nb\n\nIf you need") > 0)
    var text = logic.prompt([folder("Lab", [note("a\nb"), note("no", true), note("c")])], "/f", "")
    verify(text.indexOf('"Lab" folder of my quick notes that I want you to implement:\n\n- a\n  b\n- c\n\nIf') > 0, text)
    var big = folder("Big", []); for (var i = 0; i < 100; i++) big.notes.push(note("x".repeat(900)))
    text = logic.prompt([big], "/f", "")
    verify(text.length < 500 && text.indexOf("There are 100") > 0 && text.indexOf("read them from /f.") > 0, text)
  }

  function test_reads_cyrillic_keys_by_place() {
    compare(logic.latinKey("у", 26), "e")
    compare(logic.latinKey("Ч", 53), "x")
    compare(logic.latinKey("ў", 57), "n")
    compare(logic.latinKey(".", 61), "/")
    compare(logic.latinKey("-", 61), "/")
    compare(logic.latinKey(".", 60), "")
    compare(logic.latinKey("e", 26), "")
    compare(logic.latinKey("é", 26), "")
    compare(logic.latinKey("й", 24), "")
    compare(logic.latinKey("", 26), "")
  }

  function test_prompts_with_a_selection() {
    var text = logic.prompt([folder("Lab", [note("a"), note("no", true)]), folder("Empty"), note("b\n\nc", true)], "/f", "")
    verify(text.indexOf("some notes from my quick notes that I want you to implement:\n\n- Lab\n  - a\n- b\n\n  c\n\nIf") > 0, text)
    compare(logic.prompt([folder("Empty")], "/f", ""), "")
    compare(logic.prompt([folder("Empty"), folder("Done", [note("x", true)])], "/f", ""), "")
    var many = []; for (var i = 0; i < 30; i++) many.push(note(i + " " + "x".repeat(900)))
    text = logic.prompt(many, "/f", "")
    verify(text.length < 3000 && text.indexOf("read them from /f.") > 0 && text.indexOf("\n- 29 xxx") > 0, text)
  }

  function test_copies() {
    compare(logic.copyText([note("a & b")]), "a & b")
    compare(logic.copyText([folder("Work", [note("b"), note("c", true)])]), "- b\n- c")
    compare(logic.copyText([note("a\nb"), folder("Work", [note("c\nd")]), folder("Empty")]), "- a\n  b\n- Work\n  - c\n    d\n- Empty")
  }

  function test_finished_notes_go_last() {
    var list = [folder("Work"), note("a"), note("b"), note("c"), note("x", true), note("y", true)]
    same(texts(logic.toggle(list, 1, 1)), ["Work", "b", "c", "a", "x", "y"])
    same(texts(logic.toggle(list, 1, 2)), ["Work", "c", "a", "b", "x", "y"])
    same(texts(logic.toggle(list, 5, 5)), ["Work", "y", "a", "b", "c", "x"])
    same(texts(logic.toggle(list, 4, 5)), ["Work", "x", "y", "a", "b", "c"])
    same(texts(logic.toggle([note("x", true), note("a"), folder("Work"), note("b")], 1, 1)), ["Work", "b", "a", "x"])
    same(texts(logic.toggle([note("a")], 0, 0)), ["a"])
  }

  function test_ticks_and_moves_several() {
    var list = [folder("Work", [note("z")]), note("a", true), note("b"), note("c")]
    same(logic.toggle(list, 0, 2), [list[0], note("c"), note("b", true), note("a", true)])
    same(logic.toggle([note("a", true), note("b", true)], 0, 1), [note("a"), note("b")])
    same(logic.transferAll(list, [note("a"), note("b")], "", "Work"), [folder("Work", [note("b"), note("z"), note("a", true)]), note("c")])
    verify(logic.transferAll(list, [note("a"), note("gone")], "", "Work") === null)
  }

  readonly property var index: logic.searchIndex([
    folder("Lab ideas", [note("Habit tracker"), note("done habit", true)]), note("cohabit"), note("Café crème"),
    note("Ёлка и йод"), note("a <b>x</b> & tag"), note("word ".repeat(40) + "needle end"), note("<img src=x>")])
  function find(query) { return texts(logic.search(index, query).hits.map(function(h) { return h.entry })) }
  function marked(query) { return logic.marked(logic.search(index, query).hits[0], query, "#f") }

  function test_finds_words_in_any_order() {
    same(find("habit"), ["Habit tracker", "cohabit", "done habit"])
    same(find("hab lab"), ["Habit tracker", "done habit"])
    same(find("cafe creme"), ["Café crème"])
    same(find("елка"), ["Ёлка и йод"])
    compare(find("LAB")[0], "Lab ideas")
    same(find("zzz"), [])
    same(find("  "), [])
  }

  function test_marks_matches_and_escapes_the_rest() {
    compare(marked("tag"), 'a &lt;b&gt;x&lt;/b&gt; &amp; <b><font color="#f">tag</font></b>')
    verify(marked("creme").indexOf(">crème<") >= 0)
    verify(marked("img").indexOf("<img") < 0)
    verify(marked("needle").indexOf("…word") === 0 && marked("needle").length < 120)
  }
}
