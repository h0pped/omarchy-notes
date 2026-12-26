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
git clone git@github.com:h0pped/omarchy-notes.git ~/.config/omarchy/plugins/h0pped.notes
omarchy bar put h0pped.notes --section center
```

The folder has to be called `h0pped.notes`, the plugin's id.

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
| `Space` | Tick a note |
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

## Folders in folders

Folders can hold other folders, as deep as you like. The title shows where you are, `←` goes up one, and two folders can share a name as long as they aren't in the same place.

To move something, press `M` on it, go where it belongs and press `M` again: on a folder to put it in there, anywhere else to put it beside. So `M` `←` `M` moves it up one. Folders take along all they hold.

Sending, copying, counting and searching a folder take in the folders inside it.

## Several at once

`Shift+↑` and `Shift+↓` select neighbouring notes and folders. `Super+C` then copies them as a bullet list, `C` sends exactly those to the coding agent (from a folder, what is unfinished), and `Space`, `M` and `X` tick, move and delete them all. `Esc` or a plain arrow lets go.

## Editing and undo

A note can have several lines, up to 1000 characters in all. Closing the panel in the middle of an edit saves it.

Undo covers every change made in the panel. Once another program changes the file there is nothing to undo, so that its changes aren't lost.

## Dates

Each note shows when it was last written or ticked: the time if that was today, else the day. The highlighted row has its buttons there instead. Notes from before version 1.8 get a date with their next change.

## Search

Results appear as you type, best match first and finished notes last. `↑` `↓` choose, `Enter` goes to the note where it lives, `Esc` goes back.

Words can be in any order and can be part of a folder's name, so `lab hab` finds "Habit tracker" in "Lab ideas". Capitals and accents don't matter: `cafe` finds "Café".

## Where notes are kept

In `~/.local/share/quick-notes/notes.json`, outside this repository. The file isn't encrypted, so don't keep passwords in it.

## Tests

```bash
tests/run
```

Checks the list logic, then drives the real panel with key presses on an invisible screen, so nothing shows up on yours and your notes aren't touched. It needs `sway`, `gcc` and `qt6-declarative`, and Omarchy itself. `tests/screenshots` retakes the pictures above the same way.

## Licence

[MIT](LICENSE)
