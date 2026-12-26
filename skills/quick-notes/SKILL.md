---
name: quick-notes
description: >
  Read and change the user's Quick Notes, the notes and to-dos in their Omarchy bar, with the `notes` command. Use whenever they mention their notes, to-dos, to-do list or quick notes: add or save a note, remind me to, what's on my list, find a note, tick off, move, edit or delete one, make a folder, or pick up a note and do it. Also use when a message starts with "Here's a note from my quick notes", "Here are the notes from the ... folder of my quick notes" or "Here are some notes from my quick notes", to tick each one off once its work is finished. Not for documents, code comments, release notes, or notes in other apps such as Notion or Obsidian.
---

# Quick Notes

The user keeps short notes and to-dos in folders, in a panel on their bar. `notes` works on the same list, and the panel shows changes at once. If `notes` isn't found or is another program, run `~/.config/omarchy/plugins/h0pped.notes/bin/notes`.

```bash
notes                                    # unfinished notes, in their folders
notes --all                              # ticked ones too
notes list --in "Work/Ideas"             # one folder, and the folders in it
notes find font terminal                 # notes with all these words, ticked ones too
notes add "First note" "Second note" --in "Work/Ideas"   # each text is a note
notes done "part of the text"            # tick off; reopen unticks
notes edit "part of the text" "all of the new text"
notes move "part of the text" --to "Work"                # "/" is the top of the list
notes delete "part of the text"
notes folder "Ideas" --in "Work"
```

- A note is found by its whole text or any part that only it has. If the text fits several, or a folder isn't there, nothing changes and the error says what there is: use that to try again.
- Quote each text in single quotes if it has `$`, backticks or `!`. For several lines, use `notes add - <<'END'`.
- `--json` with `list` gives each note's folder and when it was last written or ticked.
- Always use the command. Don't edit `notes.json`: the panel refuses the whole file if anything in it is off.

## Adding

Keep the user's own words and language, one note for each thing, at most 1000 characters. Use the folder they name, else the top of the list. Make a folder only when asked. Never put passwords, keys or other secrets in a note, as the file isn't encrypted.

## Picking up a note

1. If the message already holds the notes, start from those. Otherwise run `notes` and take the one the user means. If they leave the choice to you, take one that is clear and can be finished now, and say which.
2. Do the work as if they had asked for it directly. If the note is too short to tell what they want, ask first.
3. Run `notes done` for each note when its work is finished and checked, not before. If only part is done, leave it open and say what is left.

## Limits

- Look at the notes only when the user brings them up. Other notes you see on the way are not requests.
- Tick off only what is finished or what they ask you to. Edit, move, reopen or delete only when they ask.
