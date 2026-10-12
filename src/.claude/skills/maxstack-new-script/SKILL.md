---
name: maxstack-new-script
description: Scaffolds a new MaxStack 3ds Max macroScript (.mcr) tool following this repo's established conventions (file naming, header doc-block, macroScript declaration, body patterns). Use this whenever the user asks to create, add, scaffold, or write a new MaxStack script/tool/macro — e.g. "add a new MaxStack script for X", "create a .mcr that does Y", "make a new tool in MaxStack". Also use it when asked to rename/restructure an existing script to match MaxStack conventions, or to explain how MaxStack scripts are structured.
---

# MaxStack new script

MaxStack is a 3ds Max macroScript toolkit (`src/*.mcr`). One file = one tool, each
registered under the `"MaxStack"` macroScript category. `MaxStack-MaxStack_ScriptManager.mcr`
scans every `*MaxStack*.mcr` in the user's macros folder at runtime and shows each
tool's description — it parses the header comment block with simple text matching,
not a real parser, so the header format below must be followed exactly or the
tool silently loses its description in that UI.

## 1. Gather the basics first

Before writing anything, make sure these are settled (ask the user if ambiguous):

- **ScriptName** — PascalCase/CamelCase, no spaces (e.g. `Mirror`, `SelectSameParent`,
  `UVW100`). This becomes `MaxStack_<ScriptName>`.
- **buttonText** — short English label, must fit a toolbar/menu button (~20 chars max,
  e.g. `"Sel. same Group parent"`, `"Remove materials"`).
- **tooltip** — one short English sentence describing the action.
- **Description** — one short English paragraph explaining what the tool does and
  why. All scripts in this project are English-only: header descriptions, inline
  comments, and every user-facing string (`messageBox`, `format`, labels, tooltips)
  should be in English.
- **Shape of the tool** — does it run once and finish (no UI), show a rollout dialog,
  or need interactive viewport picking (a `tool` struct)? This determines the body
  pattern to use (section 3).

## 2. File naming — non-negotiable

New files go directly in `src/`, named:

```
MaxStack-MaxStack_<ScriptName>.mcr
```

e.g. `MaxStack-MaxStack_SelectSameParent.mcr`. This matters beyond style: the build
script (`make_mzp.cmd` → generated `install_scripts.ms`) wipes any existing
`MaxStack-*.mcr` / `MaxStack_*.mcr` in the user's macros folder before reinstalling,
and every other file in `src/` gets copied into the user's macros folder verbatim
under its own name — so an unprefixed or oddly-named file either won't get cleaned
up on reinstall or won't be recognized as a MaxStack script at all.

(You'll see one legacy exception, `MaxStack_MaxStack_PasteClipboardImg.mcr`, using an
underscore instead of a hyphen after the first `MaxStack`. That's old — don't copy it;
use the hyphen form for anything new.)

## 3. Header doc-block — required, exact format

Every script starts with this block, immediately followed by a blank line then the
`macroScript` declaration:

```
/*
================================================================================
Script Name: MaxStack_<ScriptName>
Category: MaxStack
Description: <First line of the English description, wrapped at ~80 columns>
             <continuation lines, indented to align under "Description:">
================================================================================
*/

macroScript MaxStack_<ScriptName>
    category:"MaxStack"
    tooltip:"<English tooltip>"
    buttonText:"<English button label>"
(
    ...
)
```

Why this exact shape matters: `MaxStack_ScriptManager` reads the file line by line
looking for a line starting with `Description:`, then keeps appending every
following line to the tool's description until it hits a line containing the
literal substring `macroScript` (capital S) or a `====` separator or `*/`. Two
practical consequences:

- Always spell the keyword `macroScript` (capital S). A lowercase `macroscript`
  doesn't match the parser's stop condition and corrupts the displayed description
  for that tool.
- Don't put a blank line with stray text, or any `====`-free filler, between the
  description's last line and the closing `====` separator — it'll be swallowed
  into the description text.

## 4. macroScript declaration

```maxscript
macroScript MaxStack_<ScriptName>
    category:"MaxStack"
    tooltip:"<tooltip>"
    buttonText:"<button text>"
(
    ...body...
)
```

- `category:"MaxStack"` always, so the tool shows up under the MaxStack category in
  3ds Max's Customize UI and gets picked up by the script manager / cleanup logic.
- Custom toolbar icons (`Icon:#("name",1)`) are rare in this codebase and the icon
  resource folder is currently legacy/unused — skip this unless the user explicitly
  supplies icon bitmaps.

## 5. Body patterns — pick the one matching the tool's shape

**One-shot action (no UI)** — just run and finish. Wrap anything that modifies the
scene in `undo on (...)` so Ctrl+Z works cleanly:

```maxscript
undo on
(
    for i in selection do
    (
        i.material = undefined
    )
)
```

**Tool with its own rollout dialog** — destroy any leftover instance first (so
re-running the macro doesn't error on a duplicate rollout name), define the
rollout, then create it:

```maxscript
try(DestroyDialog MyToolRollout)catch()

rollout MyToolRollout "My Tool" width:200 height:100
(
    button btn1 "Do thing" width:100
    on btn1 pressed do
    (
        undo "Do thing" on
        (
            -- scene edits here
        )
    )
)
CreateDialog MyToolRollout
```

**Interactive viewport picking** — use a `tool` struct and `startTool`, mirroring
`MaxStack_TapeTool` / `MaxStack_Mirror`:

```maxscript
tool MyPickTool
(
    on mousePoint click do ( ... )
    on mouseMove click do ( ... )
)
startTool MyPickTool
```

Other conventions seen throughout the codebase, worth following:

- Guard against "nothing selected" / "no valid node" with an early
  `if isValidNode x then (...) else (messageBox "..." title:"MaxStack Error")`
  rather than letting the script throw — see `MaxStack-MaxStack_SelectSameParent.mcr`
  for a clean example of this end-to-end.
- Inline comments are English throughout; numbered step comments (`-- 1. ...`,
  `-- 2. ...`) are common for anything non-trivial.
- All user-facing text — `messageBox`, `format` strings shown to the user, rollout
  labels, button text, tooltips — is English. Older versions of some scripts had
  French comments and messages; those have been translated, so don't reintroduce
  French when editing them or writing new tools.
- Prefer `local` for helper variables and `fn` for small helper functions declared
  at the top of the macro body; reach for `global` only when state must survive
  across rollout open/close (e.g. `MaxStack_MoveHalf`'s saved positions).

## 6. After creating the file

- The file alone is enough for local testing: drop it in the user's `usermacros`
  folder (or just run it directly in 3ds Max) and it'll appear under Customize UI →
  Category "MaxStack".
- **Don't hand-edit `MaxStack.mnx`.** It's a transformation log that 3ds Max's own
  Customize User Interface editor writes when the user drags the action into a
  menu — it's copied back into `src/` by `make_mzp.cmd` from 3ds Max's live
  "User Settings" folder. Adding a menu entry for the new script is a manual step
  done inside 3ds Max, not something to script.
- Packaging a new release (`make_mzp.cmd`) auto-bumps `version.txt`, zips `src/`
  into a `.mzp`, and optionally pushes + cuts a GitHub release — that's a separate,
  explicit step the user runs themselves; don't trigger it as a side effect of
  just adding a script.

## Reference example

`MaxStack-MaxStack_SelectSameParent.mcr` is a good short, complete reference for a
one-shot action tool: header block, macroScript declaration, numbered comments,
and the "nothing valid selected" fallback pattern all in one small file.
