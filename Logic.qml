import QtQuick

QtObject {
  // Pure list operations. Each returns a new array and leaves its input alone.
  //
  // The file is one list. An entry is a note, { text, done }, or a folder,
  // { text, notes: [note, ...] }. Folders hold notes only, never other folders,
  // and their names are unique, so a name is enough to say which one is open.
  // "" stands for the top of the list.

  readonly property int maxNotes: 500
  readonly property int maxLength: 1000
  readonly property int maxName: 60
  readonly property int maxPrompt: 20000

  function isFolder(entry) { return !!entry && Array.isArray(entry.notes) }

  function sameName(a, b) { return a.toLowerCase() === b.toLowerCase() }

  // The entries in a saved file, or null when it isn't one of ours. Null means
  // "don't write", so a damaged file is never replaced by an empty list.
  function parse(text) {
    if (String(text || "").trim() === "") return []
    var data
    try { data = JSON.parse(text) } catch (e) { return null }
    var entries = parseList(data, true)
    return entries && count(entries) <= maxNotes ? entries : null
  }

  function parseList(data, foldersAllowed) {
    if (!Array.isArray(data) || data.length > maxNotes) return null
    var entries = []
    for (var i = 0; i < data.length; i++) {
      var n = data[i]
      if (!n || typeof n.text !== "string" || n.text.length > maxLength) return null
      if (n.notes === undefined) { entries.push({ text: n.text, done: n.done === true }); continue }
      var inside = foldersAllowed ? parseList(n.notes, false) : null
      if (!inside || n.text === "" || n.text.length > maxName || hasFolder(entries, n.text)) return null
      entries.push({ text: n.text, notes: inside })
    }
    return entries
  }

  function serialize(entries) { return JSON.stringify(entries, null, 2) + "\n" }

  // Keeps lines and what they are indented by, but not space nobody can see.
  function clean(text) {
    return String(text || "").replace(/\r\n?|[\u2028\u2029]/g, "\n").replace(/[^\S\n]+$/gm, "")
      .replace(/\n{3,}/g, "\n\n").trim()
  }

  function cleanName(text) { return String(text || "").replace(/\s+/g, " ").trim().slice(0, maxName).trim() }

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

  function openNotes(folder) { return folder.notes.filter(function(n) { return !n.done }) }

  // Entries as a bullet list, a folder's notes below its name. For Claude a
  // folder gives only what is unfinished, and nothing when that is nothing.
  function bullets(entries, unfinished) {
    return entries.map(function(n) {
      var line = "- " + n.text.replace(/\n(?=[^\n])/g, "\n  ")
      if (!isFolder(n)) return line
      var inside = unfinished ? openNotes(n) : n.notes
      if (inside.length === 0) return unfinished ? "" : line
      return line + "\n" + bullets(inside).replace(/^(?=[^\n])/gm, "  ")
    }).filter(function(line) { return line !== "" }).join("\n")
  }

  // What "Send to Claude" starts the new session with: a note, what is
  // unfinished in a folder, or everything selected. "" when that is nothing. A
  // program can only be given so much text, so past that it says where to look.
  function prompt(entries, path) {
    var first = entries[0], start = "", list = ""
    if (entries.length === 1 && isFolder(first)) {
      var name = 'the "' + first.text + '" folder of my quick notes'
      list = bullets(openNotes(first))
      start = list.length <= maxPrompt
        ? "Here are the notes from " + name + " that I want you to implement:\n\n" + list
        : "I want you to implement the unfinished notes from " + name + ". There are " + openNotes(first).length
          + ", too many to put here, so read them from " + path + "."
    } else if (entries.length === 1) {
      list = first.text
      start = "Here's a note from my quick notes that I want you to implement:\n\n" + list
    } else {
      list = bullets(entries, true)
      start = "Here are some notes from my quick notes that I want you to implement"
        + (list.length <= maxPrompt ? ":\n\n" + list
          : ". They are too long to put here, so read them from " + path + ". They start like this:\n\n"
            + entries.map(function(n) { return "- " + n.text.replace(/\s+/g, " ").slice(0, 60) + (isFolder(n) ? " (a folder: its unfinished notes)" : "") }).join("\n"))
    }
    if (list === "") return ""
    return start + "\n\nIf you need more context, interview me first with 3-5 short questions. If it's already clear, just start."
  }

  // What copying puts on the clipboard: a note's text, or a bullet list of a
  // folder's notes or of everything selected.
  function copyText(entries) {
    if (entries.length !== 1) return bullets(entries)
    return isFolder(entries[0]) ? bullets(entries[0].notes) : entries[0].text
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

  // Ticks the notes from one row to another, or unticks them when all are ticked.
  function toggle(list, from, to) {
    var done = list.slice(from, to + 1).some(function(n) { return !isFolder(n) && !n.done })
    return list.map(function(n, i) { return i < from || i > to || isFolder(n) ? n : { text: n.text, done: done } })
  }

  function move(list, from, to) {
    var next = list.slice()
    next.splice(to, 0, next.splice(from, 1)[0])
    return next
  }

  // Moves the notes with these texts from one folder to another, in the same
  // order, or returns null when one of them or either folder is gone.
  function transferAll(entries, texts, from, to) {
    return texts.reduceRight(function(next, text) { return next && transfer(next, text, from, to) }, entries)
  }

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

  // --- Links ----------------------------------------------------------------

  // Web addresses in a text, as { start, end, url }. A full stop or bracket
  // that ends the sentence rather than the address is left out.
  function links(text) {
    var found = [], pattern = /\b(?:https?:\/\/|www\.)[^\s<>"]+/gi, match
    while ((match = pattern.exec(text)) !== null) {
      var shown = match[0].replace(/[.,;:!?'\u2026]+$/, "")
      while (/[)\]}]$/.test(shown) && !/[(\[{]/.test(shown)) shown = shown.slice(0, -1).replace(/[.,;:!?']+$/, "")
      if (/^(https?:\/\/|www\.)./i.test(shown))
        found.push({ start: match.index, end: match.index + shown.length, url: (/^www/i.test(shown) ? "https://" : "") + shown })
    }
    return found
  }

  // A text with its addresses as links, or "" when it has none. The rest is
  // escaped, and keeps its lines and spaces. The address isn't, as Qt gives it
  // back as written; it can't hold a quote or a bracket that would end it.
  function linked(text) {
    var spans = links(text), out = "", at = 0
    if (spans.length === 0) return ""
    function plain(part) { return escapeText(part).replace(/ {2}/g, "&nbsp;&nbsp;").replace(/\n/g, "<br>") }
    spans.forEach(function(s) {
      out += plain(text.slice(at, s.start)) + '<a href="' + s.url + '">' + escapeText(text.slice(s.start, s.end)) + "</a>"
      at = s.end
    })
    return out + plain(text.slice(at))
  }

  // --- Search ---------------------------------------------------------------

  readonly property int maxResults: 30
  // More than the two lines a result shows.
  readonly property int maxExcerpt: 200

  // Lower case without accents, one character for each in the text, so a place
  // found here is the same place there.
  function fold(text) {
    var lower = text.toLowerCase()
    if (lower.length !== text.length) lower = text
    // Skips plain Latin and Russian letters, which have nothing to take off.
    return lower.replace(/[^\x00-\x7f\u0430-\u0438\u043a-\u044f]/g, foldLetter)
  }

  // Letters already folded, kept so each is worked out once.
  property var folded: ({})

  function foldLetter(c) {
    if (folded[c] === undefined) {
      var plain = c.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase()
      folded[c] = plain.length === 1 ? plain : c
    }
    return folded[c]
  }

  function words(query) { return fold(query).split(/\s+/).filter(function(w) { return w !== "" }) }

  // Everything that can be found, folded once so that typing only compares.
  function searchIndex(entries) {
    var items = []
    function put(entry, folder, index) {
      items.push({ entry: entry, folder: folder, index: index, text: fold(entry.text), place: fold(folder) })
    }
    entries.forEach(function(n, i) {
      put(n, "", i)
      if (isFolder(n)) n.notes.forEach(function(inner, j) { put(inner, n.text, j) })
    })
    return items
  }

  function startsWord(text, at) { return at === 0 || !/[^\s.,:;!?()\[\]"'\/_-]/.test(text[at - 1]) }

  // How well one word fits, lower being better, or -1 when it isn't there.
  function rank(item, word) {
    var at = item.text.indexOf(word)
    if (at === 0) return 0
    if (at < 0) return item.place.indexOf(word) >= 0 ? 4 : -1
    for (var p = at; p >= 0; p = item.text.indexOf(word, p + 1)) if (startsWord(item.text, p)) return 1
    return 2
  }

  // { hits, total }: the entries holding every word, in the text or the name of
  // their folder. Best first, finished notes after open ones, else in list order.
  function search(index, query) {
    var wanted = words(query), found = []
    if (wanted.length === 0) return { hits: [], total: 0 }
    for (var i = 0; i < index.length; i++) {
      var score = 0, inText = false
      for (var w = 0; w < wanted.length; w++) {
        var r = rank(index[i], wanted[w])
        if (r < 0) break
        if (r < 4) inText = true
        score += r
      }
      if (w < wanted.length) continue
      if (index[i].entry.done) score += 1000
      if (isFolder(index[i].entry)) score -= 0.5
      if (!inText) score += 100
      found.push({ item: index[i], score: score, order: i })
    }
    found.sort(function(a, b) { return a.score - b.score || a.order - b.order })
    return { hits: found.slice(0, maxResults).map(function(f) { return f.item }), total: found.length }
  }

  function escapeText(text) {
    return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;")
  }

  // A found note as styled text with the words marked, starting a little before
  // the first of them when that is far in. The note's own text is escaped.
  function marked(item, query, color) {
    var text = item.entry.text, spans = []
    words(query).forEach(function(word) {
      for (var p = item.text.indexOf(word); p >= 0; p = item.text.indexOf(word, p + word.length))
        spans.push([p, p + word.length])
    })
    spans.sort(function(a, b) { return a[0] - b[0] || b[1] - a[1] })
    var from = 0
    if (spans.length > 0 && spans[0][0] > 50) from = text.lastIndexOf(" ", spans[0][0] - 25) + 1
    var out = from > 0 ? "…" : "", at = from, end = Math.min(text.length, from + maxExcerpt)
    spans.forEach(function(s) {
      if (s[1] <= at || s[1] > end) return
      var start = Math.max(at, s[0])
      out += escapeText(text.slice(at, start)) + '<b><font color="' + color + '">' + escapeText(text.slice(start, s[1])) + "</font></b>"
      at = s[1]
    })
    return out + escapeText(text.slice(at, end)) + (end < text.length ? "…" : "")
  }

  // --- Keys -----------------------------------------------------------------

  // Where the letter keys are, as Wayland numbers keys.
  readonly property var places: ({ 26: "e", 30: "u", 32: "o", 40: "d", 41: "f", 43: "h", 44: "j", 45: "k", 46: "l",
    53: "x", 54: "c", 57: "n", 58: "m", 61: "/" })

  // The Latin letter on a key that typed a Cyrillic one, or "". It goes by the
  // key's place, since Cyrillic layouts put the same letter on different keys.
  // Where the slash is they have a full stop or a hyphen.
  function latinKey(text, place) {
    return /^[\u0400-\u052f]$/.test(text) || (place === 61 && /^[.-]$/.test(text)) ? places[place] || "" : ""
  }
}
