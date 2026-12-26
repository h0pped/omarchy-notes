// The list logic in Model.js, without any interface. Run with node.
const fs = require("fs"), path = require("path"), vm = require("vm")
const { test } = require("node:test")
const assert = require("node:assert")

const M = {}
vm.createContext(M)
vm.runInContext(fs.readFileSync(path.join(__dirname, "..", "Model.js"), "utf8").replace(/^\.pragma.*$/m, ""), M)
// Compared as JSON, since objects made in the other context differ in kind.
const same = (a, b) => assert.strictEqual(JSON.stringify(a), JSON.stringify(b))
const note = (text, done = false) => ({ text, done })
const folder = (text, ...notes) => ({ text, notes })
const texts = list => list.map(n => n.text)

test("reads its own files and refuses anything else", () => {
  same(M.parse(""), [])
  same(M.parse('[{"text":"a"}]'), [note("a")])
  const list = [folder("Work", note("b", true)), note("a")]
  same(M.parse(M.serialize(list)), list)
  for (const bad of ["{", "{}", '[{"text":1}]', '[{"text":"F","notes":[{"text":"G","notes":[]}]}]',
    '[{"text":"F","notes":[]},{"text":"f","notes":[]}]', JSON.stringify(Array(501).fill({ text: "x" })),
    JSON.stringify([{ text: "F", notes: Array(500).fill({ text: "x" }) }]), JSON.stringify([{ text: "x".repeat(1001) }])])
    assert.strictEqual(M.parse(bad), null, bad.slice(0, 60))
})

test("adds notes below the folders", () => {
  same(texts(M.add([folder("Work"), note("a")], "new")), ["Work", "new", "a"])
})

test("moves notes between folders and leaves its input alone", () => {
  const list = [folder("Work"), note("a"), note("b", true)], before = JSON.stringify(list)
  const moved = M.transfer(list, "b", "", "Work")
  same(moved, [folder("Work", note("b", true)), note("a")])
  same(texts(M.transfer(moved, "b", "Work", "")), ["Work", "b", "a"])
  assert.strictEqual(M.transfer(list, "gone", "", "Work"), null)
  assert.strictEqual(M.transfer(list, "a", "", "Gone"), null)
  assert.strictEqual(JSON.stringify(list), before)
})

test("counts, renames, deletes and restores", () => {
  const list = [folder("Work", note("b", true), note("c")), note("a")]
  assert.strictEqual(M.count(list), 4)
  assert.strictEqual(M.openCount(list), 2)
  same(M.rename(list, 0, "Home")[0].text, "Home")
  const cut = M.take(list, (n, i) => i === 0)
  same(texts(cut.kept), ["a"])
  same(M.restore(cut.kept, cut.removed), list)
  same(texts(M.restore(M.addFolder(cut.kept, "work"), cut.removed)), ["Work 2", "work", "a"])
})

test("copies a note's text, or a folder's notes", () => {
  assert.strictEqual(M.copyText(note("a & b")), "a & b")
  assert.strictEqual(M.copyText(folder("Work", note("b"), note("c"))), "b\nc")
})

const index = M.searchIndex([folder("Lab ideas", note("Habit tracker"), note("done habit", true)), note("cohabit"),
  note("Café crème"), note("Ёлка и йод"), note("a <b>x</b> & tag"), note("word ".repeat(40) + "needle end"), note("<img src=x>")])
const find = query => texts(M.search(index, query).hits.map(h => h.entry))
const marked = query => M.marked(M.search(index, query).hits[0], query, "#f")

test("finds words in any order, best first and finished last", () => {
  same(find("habit"), ["Habit tracker", "cohabit", "done habit"])
  same(find("hab lab"), ["Habit tracker", "done habit"])
  same(find("cafe creme"), ["Café crème"])
  same(find("елка"), ["Ёлка и йод"])
  same(find("LAB")[0], "Lab ideas")
  same(find("zzz"), [])
  same(find("  "), [])
})

test("marks matches without letting a note's own markup through", () => {
  assert.strictEqual(marked("tag"), 'a &lt;b&gt;x&lt;/b&gt; &amp; <b><font color="#f">tag</font></b>')
  assert.ok(marked("creme").includes(">crème<"))
  assert.ok(!marked("img").includes("<img"))
  assert.ok(marked("needle").startsWith("…word") && marked("needle").length < 120)
})
