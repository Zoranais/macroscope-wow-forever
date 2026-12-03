# AGENTS.md — wow-macroscope

In-game macro editor addon for **World of Warcraft: Forever** (Blizzard, launched 2026-11-04, levels 1–60).
Background, API notes, competitor list and open questions: [docs/research.md](docs/research.md). Read it before any API decision.

## Features (scope)

1. Macro builder UI — compose macros from blocks (commands, conditions, targets), not raw text.
2. Drag-and-drop spells/items from spellbook, bags, action bars into the builder.
3. Auto-translate pasted text macros into the client's language.
4. Auto-upgrade spell ranks inside macros (and on action bars) when a new rank is learned.

Anything else is out of scope unless the user asks.

## Platform facts (confirmed on live client 1.60.1.71139 unless research says otherwise)

- Forever client uses the **Mainline 12.x API**, not Classic Era. Use `C_Spell.*`, `C_Item.*`, `C_SpellBook.*`; globals like `GetSpellInfo` do not exist.
- TOC: `MacroScope_Forever.toc`, `## Interface: 16001`.
- Lua 5.1 only: no `goto`, `//`, bitwise ops, `require`, `io`, `os`.
- Spell ranks exist. New ranks do NOT replace old ones on bars automatically — that's our niche.

## Direction: IDs are the source of truth, macro text is rendered (2026-12-03)

Wanted: IDs directly in macro text. **Tested in client — `/cast spell:ID` does not cast** (Forever 1.60.1.71139). So:
- Our addon stores every macro as structured data with spellIDs/itemIDs. The real WoW macro is **rendered** from it: spells as bare localized names (`C_Spell.GetSpellName(id)`), items as `item:ID` (works, ZMacros relies on it).
- On login / locale change the addon re-renders its macros → language independence without IDs in the text.
- Ranks, tested in client (rogue 27 + paladin 33, ruRU):
  - **Melee/energy abilities** (Коварный удар): one spellbook entry, the highest rank. Bare name casts it; `Name(Уровень N)` does not cast.
  - **Mana spells** (Печать воина Света): every rank is its own spellbook entry with its own spellID (21082/20162/20305/20306). Bare name → highest rank; `Name(Уровень N)` → exactly rank N (confirmed by cast events).
- Rendering rule: if the stored spellID is the highest known rank of that spell, or the user hasn't locked a rank → write the **bare name** (auto-upgrades forever). Write `Name(<C_Spell.GetSpellSubtext(id)>)` only for a rank the user deliberately locked.
- Storage format (2026-12-03): a macro's `source` is its text with skills as tokens `{spell:ID}` (bare name), `{rank:ID}` (locked rank, `Name(<subtext>)`), `{item:ID}` (`item:ID`). The editor shows tokens as links (icon + name in skill colour) — display only; storage stays IDs. `written` = source last saved to the game; on login saved macros are re-rendered for the client language. UI decisions: [PRODUCT.md](PRODUCT.md).
- Rank-up (feature 4) therefore means: rewrite pasted macros that hardcode a non-locked rank to the bare name, and upgrade spells placed directly on **action bars**.

## Rules

- **Store spellIDs/itemIDs, never names.** Names are only for display in our UI, derived via `C_Spell.GetSpellName(id)` so they are always in the client locale.
- **No protected calls in combat.** `CreateMacro`, `EditMacro`, `PlaceAction`, `PickupSpell`+place: check `InCombatLockdown()`, queue, flush on `PLAYER_REGEN_ENABLED`.
- Keep pure logic (macro parser/serializer, rank resolution, translation lookup) free of WoW API calls so it runs under `busted` outside the game. WoW API access lives in a thin layer.
- Locale dictionaries (`name → spellID` per locale) are **generated** from wago.tools DB2 by a script in `tools/`. Never hand-edit generated files; regenerate: `python tools/gen_names.py [build]` → `locales/MacroScope_Names/` (one load-on-demand addon with all 11 languages, since a pasted macro can be in any of them; ~11 MB in memory once loaded). Install it as its own AddOns folder.
- Macro body limit is **~255 characters (UTF-8 characters, not bytes)** and `EditMacro` truncates silently (300 × "x" → 256 bytes; 200 × "ж" = 400 bytes stored in full). Count characters with `strlenutf8(body)`, not `#body`. Rendered length depends on the client language — check after rendering, refuse to save over the limit.
- `UnitPower("player", Enum.PowerType.Mana)` returns a **secret value** (`issecretvalue` → true). `UNIT_SPELLCAST_SENT` delivers a readable spellID.
- Rank words are localized (`"Уровень 4"` on ruRU); English `(Rank N)` does not resolve on a non-English client. Get the rank word from `C_Spell.GetSpellSubtext(id)`, never hardcode it.
- A bare spell name resolves to the highest known rank. Only write a rank into a macro when the user deliberately wants a lower one.
- Probe addon for checking API facts in the live client: `tools/MacroScopeProbe` (`/msprobe`, then `/reload`; results in `WTF/Account/*/SavedVariables/MacroScopeProbe.lua`).
- Don't add a library (Ace3 etc.) unless it replaces real code we'd otherwise write.
- This is our own addon, not a fork of MacroForge or any other addon (decided 2026-12-03: they do something different and look different from what we want). Existing addons are reference material only; check the license before copying any code.

## Layout (planned)

```
MacroScope_Forever.toc
src/core/      pure Lua: parser, serializer, ranks, translate   (tested)
src/wow/       WoW API adapter: macros, cursor, spellbook, events
src/ui/        builder frames, drag targets
locales/       generated name→spellID tables, one LoadOnDemand addon per locale
tools/         dictionary generator (reads wago.tools CSV)
tests/         busted specs for src/core
```

## Commands

```
luacheck src tests          # lint
busted tests                # unit tests (Lua 5.1)
```

In game: `/reload`, `/dump <expr>`, `/api`, `/etrace`, `/fstack`. Install BugGrabber + BugSack for errors.

## Release

BigWigsMods/packager GitHub Action → CurseForge / Wago / GitHub releases.
