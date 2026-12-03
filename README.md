# MacroScope

An in-game macro editor for **World of Warcraft: Forever**.
Write macros in a real editor, drag spells and items into them, and let the addon keep them in your client's language and on your highest spell rank.

![MacroScope editor](docs/screenshots/editor.webp)

## Features

- **Macro editor with syntax highlighting.** Commands, conditions, targets and separators are coloured; unknown conditions and unrecognised names are red.
- **Skills as references, not text.** A spell or item in a macro is shown with its icon and link colour, and is stored by ID. The macro text the game sees is generated from those IDs.
- **Drag and drop.** Drag a spell or item from the spellbook, bags or action bars onto the editor. It lands where you drop it:
  - on a line that already has a command (`/cast`, `/use`, `#showtooltip`, `/castsequence`, …) only the skill is written, replacing the one under the mouse;
  - on an empty line or below the text, a new `/cast` (or `/use`) line is added.
- **Target modifiers and conditions in one click:** `@target`, `@mouseover`, `@focus`, `@player`, `@targettarget`, `@cursor`, `help`, `harm`, `nodead`, `exists`, `mod:shift/ctrl/alt`, `combat`, `nocombat`. A button toggles the condition in the part of the macro under the caret.
- **Paste macros in any language.** Create a new macro and press Ctrl+V: spell and item names from any of the 11 client languages are recognised and shown in yours, including rank text like `Fireball(Rank 3)`.
- **Import existing macros** from the standard `/macro` window (tab "From the game").
- **Always the right language and rank.** Saved macros are re-rendered for the client language on login. A bare spell name always casts your highest rank; a lower rank is written only when you lock it on purpose.
- **Safe writes.** Macros are never written in combat; a save during combat is queued until it ends. The 255-character limit is counted in characters, as the game does.
- Alt+Up / Alt+Down move lines, like in an IDE.
- **Works with the standard macro window:** a MacroScope button there opens the selected macro, and macros drag from MacroScope onto action bars.
- **Minimap button:** left click opens MacroScope, right click the standard macro window. `/ms minimap` hides it.

## Install

Copy both folders into `World of Warcraft\_forever_\Interface\AddOns\`:

- `MacroScope` — the addon: `MacroScope_Forever.toc`, `src/` and `media/`
- `MacroScope_Names` — the name dictionary from `locales/MacroScope_Names/`, loaded only when a name in another language needs it

Then `/reload` and open the editor with `/ms` (or `/macroscope`).

## Development

Requirements: Lua 5.1, [busted](https://lunarmodules.github.io/busted/), [luacheck](https://github.com/lunarmodules/luacheck).

```
busted tests                 # unit tests for src/core
luacheck src tests           # lint
python tools/gen_names.py    # regenerate locales/MacroScope_Names from wago.tools DB2 data
```

Layout:

```
src/core/    pure Lua (no WoW API): storage + rendering, syntax, editor text mapping, name dictionary
src/wow/     thin WoW API layer: spell/item lookup, cursor, macro writes
src/ui/      window and strings
locales/     generated name → ID dictionary (do not edit by hand)
tools/       dictionary generator
tests/       busted specs
```

Design notes: [AGENTS.md](AGENTS.md).

