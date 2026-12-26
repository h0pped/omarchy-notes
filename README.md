# Omarchy Notes

Quick notes and to-dos in the [Omarchy](https://omarchy.org) bar, with folders. Made to be used from the keyboard.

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
| `F`, or `Ctrl+F` while typing | New folder |
| `M` | Pick up a note, then put it in the folder you go to |
| `C` | Send the note to the default coding agent |
| `E` / `X` / `U` | Edit / delete / undo |
| `Ctrl+↑` / `Ctrl+↓` | Reorder |
| `N` | Back to the typing line |
| `Esc` | Close |

## Where notes are kept

In `~/.local/share/quick-notes/notes.json`, outside this repository. The file isn't encrypted, so don't keep passwords in it.
