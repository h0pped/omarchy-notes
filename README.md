# Omarchy Notes

Quick notes and to-dos in the [Omarchy](https://omarchy.org) bar, with folders inside folders. Made to be used from the keyboard.

## Screenshots

<table>
  <tr>
    <td valign="top" width="50%"><b>Notes and folders</b><br><br><img src="screenshots/notes.png" alt="The panel with two folders and a list of notes"></td>
    <td valign="top" width="50%"><b>Inside a folder</b><br><br><img src="screenshots/folder.png" alt="A folder opened, with its notes"></td>
  </tr>
  <tr>
    <td valign="top" width="50%"><b>Search with /</b><br><br><img src="screenshots/search.png" alt="Search results from every folder, with the matching letters marked"></td>
    <td valign="top" width="50%"><b>A new folder with F</b><br><br><img src="screenshots/new-folder.png" alt="Typing the name of a new folder"></td>
  </tr>
  <tr>
    <td valign="top" width="50%"><b>A long note, opened with →</b><br><br><img src="screenshots/long-note.png" alt="A long note showing all of its text"></td>
    <td valign="top" width="50%"><b>Moving a note with M</b><br><br><img src="screenshots/move.png" alt="A note picked up, with a folder selected to put it in"></td>
  </tr>
  <tr>
    <td valign="top" width="50%"><b>Writing on with E</b><br><br><img src="screenshots/edit.png" alt="A note with several lines in the text box"></td>
    <td valign="top" width="50%"><b>Links, opened with O</b><br><br><img src="screenshots/link.png" alt="A note with a web address in it"></td>
  </tr>
  <tr>
    <td valign="top" width="50%"><b>Several at once with Shift+↑↓</b><br><br><img src="screenshots/select.png" alt="Three notes selected in a folder"></td>
    <td valign="top" width="50%"><b>Folders in folders</b><br><br><img src="screenshots/subfolders.png" alt="A folder opened inside another, with folders and notes in it"></td>
  </tr>
</table>

## Install

```bash
omarchy plugin add https://github.com/h0pped/omarchy-notes.git --enable
```

This also sets up the [`notes` command and the skill](#from-the-terminal-and-for-coding-agents) for coding agents.

To update it, run `omarchy plugin update h0pped.notes`, then `omarchy restart shell`, as the shell runs a plugin's old code until it restarts.

To open it with Super+N, add this to `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + N", "Quick notes", { panel = "h0pped.notes" })
```

## Keys

The panel opens in the typing line. Press `↓` for the list.

| Key | Action |
|---|---|
| `Enter` | Add the note (while typing) |
| `Shift+Enter` | Add it and keep writing on a new line |
| `Space` | Tick a note, or untick it |
| `Shift+↑` / `Shift+↓` | Select several |
| `→` / `←` | Open / leave a folder, or show all of a long note / fold it |
| `/` | Search every folder (while typing, only on an empty line) |
| `F`, or `Ctrl+F` while typing | New folder, inside the open one |
| `M` | Pick up a note or folder, then put it in the folder you go to |
| `C` | Send the note, or a folder's unfinished notes, to the default coding agent |
| `O` | Open the note's link, the first if it has several; clicking opens any of them |
| `Super+C`, or `Ctrl+C` | Copy the note, or all the notes in a folder |
| `E` | Edit: `Enter` saves, `Shift+Enter` starts a new line, `Esc` cancels |
| `X` | Delete |
| `D` | Delete the finished notes in the open folder |
| `U` | Undo, back through the last 50 changes |
| `Ctrl+↑` / `Ctrl+↓` | Reorder |
| `N` | Back to the typing line |
| `Esc` | Close |

Letter keys work on Cyrillic layouts too: press the same key as in English.

## Finished notes

Open notes stay on top and finished ones at the end. A note you tick moves down to be the first of the finished ones, and the cursor stays where it was, on the next note. A note you untick goes to the top, below the folders. Ticking or unticking also sorts a list where the two were mixed.

## Folders in folders

Folders can hold other folders, as deep as you like. The title shows where you are, `←` goes up one, and two folders can share a name as long as they aren't in the same place.

To move something, press `M` on it, go where it belongs and press `M` again: on a folder to put it in there, anywhere else to put it beside. So `M` `←` `M` moves it up one. Folders take along all they hold.

Sending, copying, counting and searching a folder take in the folders inside it.

## Several at once

`Shift+↑` and `Shift+↓` select neighbouring notes and folders. `Super+C` then copies them as a bullet list, `C` sends exactly those to the coding agent (from a folder, what is unfinished), `Space`, `M` and `X` tick, move and delete them all, and `Ctrl+↑` and `Ctrl+↓` reorder them together. `Esc` or a plain arrow lets go.

## Editing and undo

A note can have several lines, up to 1000 characters in all. Closing the panel in the middle of an edit saves it.

Undo covers every change made in the panel. Once another program changes the file there is nothing to undo, so that its changes aren't lost.

## Dates

Each note shows when it was last written or ticked: the time if that was today, else the day. The highlighted row has its buttons there instead. Notes from before version 1.8 get a date with their next change.

## Search

Results appear as you type, best match first and finished notes last. `↑` `↓` choose, `Enter` goes to the note where it lives, `Esc` goes back.

Words can be in any order and can be part of a folder's name, so `lab hab` finds "Habit tracker" in "Lab ideas". Capitals and accents don't matter: `cafe` finds "Café".

## From the terminal, and for coding agents

The `notes` command works on the same list, and the panel shows its changes at once:

```bash
notes                                       # what is unfinished
notes add "Try the new font" --in Work/Ideas
notes done "new font"                       # any part that only this note has
notes --help                                # find, reopen, edit, move, delete, folder
```

It changes nothing when a folder isn't there, a text fits several notes or a note is too long, and says why.

The `quick-notes` skill teaches Claude Code and other coding agents to use it. Ask for "add this to my notes", "what's on my list?" or "pick up a note and do it", and the agent ticks off what it finishes.

When the plugin loads, it links both to where they are looked for: `~/.local/bin/notes`, and `skills/quick-notes` in `~/.claude` and `~/.agents` if you have those. It never replaces anything there. They update with the plugin. After removing the plugin, remove the links too:

```bash
rm ~/.local/bin/notes ~/.claude/skills/quick-notes ~/.agents/skills/quick-notes
```

## Where notes are kept

In `~/.local/share/quick-notes/notes.json`, outside this repository. The file isn't encrypted, so don't keep passwords in it.

## Tests

```bash
tests/run
```

Checks the list logic and the `notes` command, then drives the real panel with key presses on an invisible screen, so nothing shows up on yours and your notes aren't touched. It needs `sway`, `gcc` and `qt6-declarative`, and Omarchy itself. `tests/screenshots` retakes the pictures above the same way.

## Licence

[MIT](LICENSE)
