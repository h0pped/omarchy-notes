.pragma library

// Pure list operations. Each returns a new array and leaves its input alone.
//
// The file is one list. An entry is a note, { text, done }, or a folder,
// { text, notes: [note, ...] }. Folders hold notes only, never other folders,
// and their names are unique, so a name is enough to say which one is open.
// "" stands for the top of the list.

var MAX_NOTES = 500
var MAX_LENGTH = 1000
var MAX_NAME = 60

function isFolder(entry) { return !!entry && Array.isArray(entry.notes) }

function sameName(a, b) { return a.toLowerCase() === b.toLowerCase() }

// The entries in a saved file, or null when it isn't one of ours. Null means
// "don't write", so a damaged file is never replaced by an empty list.
function parse(text) {
  if (String(text || "").trim() === "") return []
  var data
  try { data = JSON.parse(text) } catch (e) { return null }
  var entries = parseList(data, true)
  return entries && count(entries) <= MAX_NOTES ? entries : null
}

function parseList(data, foldersAllowed) {
  if (!Array.isArray(data) || data.length > MAX_NOTES) return null
  var entries = []
  for (var i = 0; i < data.length; i++) {
    var n = data[i]
    if (!n || typeof n.text !== "string" || n.text.length > MAX_LENGTH) return null
    if (n.notes === undefined) { entries.push({ text: n.text, done: n.done === true }); continue }
    var inside = foldersAllowed ? parseList(n.notes, false) : null
    if (!inside || n.text === "" || n.text.length > MAX_NAME || hasFolder(entries, n.text)) return null
    entries.push({ text: n.text, notes: inside })
  }
  return entries
}

function serialize(entries) { return JSON.stringify(entries, null, 2) + "\n" }

function clean(text) {
  return String(text || "").replace(/\s+/g, " ").trim().slice(0, MAX_LENGTH)
}

function cleanName(text) { return clean(text).slice(0, MAX_NAME).trim() }

function folderIndex(entries, name) {
  for (var i = 0; i < entries.length; i++)
    if (isFolder(entries[i]) && sameName(entries[i].text, name)) return i
  return -1
}

function hasFolder(entries, name) { return folderIndex(entries, name) >= 0 }

// Everything in the list, folders and what they hold included.
function count(entries) {
  return entries.reduce(function(sum, n) { return sum + 1 + (isFolder(n) ? n.notes.length : 0) }, 0)
}

function openCount(entries) {
  return entries.reduce(function(sum, n) {
    return sum + (isFolder(n) ? openCount(n.notes) : (n.done ? 0 : 1))
  }, 0)
}

function doneCount(entries) {
  return entries.filter(function(n) { return !isFolder(n) && n.done }).length
}

// The list one folder holds, or the whole list for "".
function level(entries, folder) {
  if (folder === "") return entries
  var index = folderIndex(entries, folder)
  return index < 0 ? [] : entries[index].notes
}

function withLevel(entries, folder, list) {
  if (folder === "") return list
  return replace(entries, folderIndex(entries, folder), { text: folder, notes: list })
}

// What "Send to Claude" starts the new session with.
function prompt(note) {
  return "Here's a note from my quick notes that I want you to implement:\n\n"
    + note.text
    + "\n\nIf you need more context, interview me first with 3-5 short questions. If it's already clear, just start."
}

// New notes go first, but below the folders kept at the top.
function add(list, text) {
  var at = 0
  while (at < list.length && isFolder(list[at])) at++
  var next = list.slice()
  next.splice(at, 0, { text: text, done: false })
  return next
}

function addFolder(entries, name) { return [{ text: name, notes: [] }].concat(entries) }

function replace(list, index, entry) {
  return list.map(function(n, i) { return i === index ? entry : n })
}

function rename(list, index, text) {
  var n = list[index]
  return replace(list, index, isFolder(n) ? { text: text, notes: n.notes } : { text: text, done: n.done })
}

function toggle(list, index) {
  return replace(list, index, { text: list[index].text, done: !list[index].done })
}

function move(list, from, to) {
  var next = list.slice()
  next.splice(to, 0, next.splice(from, 1)[0])
  return next
}

// Moves the note with this text from one folder to another, or returns null
// when it or either folder is gone.
function transfer(entries, text, from, to) {
  if ((from !== "" && !hasFolder(entries, from)) || (to !== "" && !hasFolder(entries, to))) return null
  var source = level(entries, from), index = -1
  for (var i = 0; i < source.length && index < 0; i++)
    if (!isFolder(source[i]) && source[i].text === text) index = i
  if (index < 0) return null
  var next = withLevel(entries, from, source.filter(function(n, i) { return i !== index }))
  var target = level(next, to), at = add(target, "").findIndex(function(n) { return !isFolder(n) })
  var list = target.slice()
  list.splice(at, 0, source[index])
  return withLevel(next, to, list)
}

// { kept, removed }, where removed remembers each entry's place for restore().
function take(list, matches) {
  var kept = [], removed = []
  list.forEach(function(n, i) {
    if (matches(n, i)) removed.push({ note: n, index: i })
    else kept.push(n)
  })
  return { kept: kept, removed: removed }
}

// A folder whose name was taken meanwhile comes back with a number after it.
function restore(list, removed) {
  var next = list.slice()
  removed.forEach(function(r) {
    var entry = r.note
    if (isFolder(entry)) {
      var name = entry.text
      for (var i = 2; hasFolder(next, name); i++) name = entry.text.slice(0, MAX_NAME - 4) + " " + i
      entry = { text: name, notes: entry.notes }
    }
    next.splice(Math.min(r.index, next.length), 0, entry)
  })
  return next
}
