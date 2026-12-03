# Product

<!-- impeccable:product-schema 1 -->

## Platform

WoW addon UI (World of Warcraft: Forever client, Mainline 12.x FrameXML). Not web. Details and rules: [AGENTS.md](AGENTS.md).

## Users

WoW Forever players (levels 1–60) who write their own macros, often on a non-English client (first user plays ruRU). They edit macros between fights, in town or out of combat, with the game world still on screen.

## Product Purpose

An in-game macro editor. Macros are stored by spell/item ID and rendered into the client's language, so they survive locale changes and auto-upgrade spell ranks. Success: a player builds a working macro by dragging skills and clicking target modifiers instead of typing exact localized names.

## Positioning

Storage is IDs; the text the game sees is generated. No other Forever addon combines a real text editor, ID-backed skill references and rank auto-upgrade inside macros.

## Confirmed UI decisions (2026-12-03)

- Wide window, native Blizzard frame look (fits the game and UI skins).
- Left sidebar: only macros MacroScope tracks.
- Main area: a text editor with syntax highlighting. A skill in the text shows its icon and skill colour; what is stored is its ID, not the name. Dragging a spell/item into the editor inserts such a reference.
- Target modifiers (`@mouseover`, `@focus`, …) and conditions are supported in the editor.
