# Omarchy Notes

Quick notes and to-dos in the [Omarchy](https://omarchy.org) bar, with folders. Made to be used from the keyboard.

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
| `Space` | Tick a note |
| `→` / `←` | Open / leave a folder, or show all of a long note / fold it |
| `/` | Search every folder (while typing, only on an empty line) |
| `F`, or `Ctrl+F` while typing | New folder |
| `M` | Pick up a note, then put it in the folder you go to |
| `C` | Send the note to the default coding agent |
| `Super+C`, or `Ctrl+C` | Copy the note, or all the notes in a folder |
| `E` / `X` / `U` | Edit / delete / undo |
| `Ctrl+↑` / `Ctrl+↓` | Reorder |
| `N` | Back to the typing line |
| `Esc` | Close |

Letter keys work on Cyrillic layouts too: press the same key as in English.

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
