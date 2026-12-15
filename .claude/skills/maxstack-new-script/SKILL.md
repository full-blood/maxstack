---
name: maxstack-new-script
description: Creates, converts or updates a MaxStack 3ds Max macroScript (.mcr) tool following this repo's conventions (file naming, header doc-block, macroScript declaration with "Title : description" tooltip and SVG icon, toolbar entry, body patterns, robustness rules). Use this whenever the user asks to create, add, scaffold, or write a new MaxStack script/tool/macro — e.g. "add a new MaxStack script for X", "create a .mcr that does Y", "make a new tool in MaxStack". Also use it to convert a legacy script (e.g. `_MyTools_*.ms`) to the MaxStack norm ("adapter selon la norme MaxStack"), to add or change a tool's icon or toolbar entry, to fix an existing MaxStack script, or to explain how MaxStack scripts are structured.
---

# MaxStack scripts

MaxStack is a 3ds Max macroScript toolkit (`src/*.mcr`). One file = one tool, each
registered under the `"MaxStack"` macroScript category. `MaxStack-MaxStack_ScriptManager.mcr`
scans every `*MaxStack*.mcr` in the user's macros folder at runtime and shows each
tool's description — it parses the header comment block with simple text matching,
not a real parser, so the header format below must be followed exactly or the
tool silently loses its description in that UI.

Every tool has: a `.mcr` file (sections 2–5), an SVG icon (section 6) and an entry
in the "MaxStack Tools" toolbar (section 7). Checklist at the end (section 10).

## 1. Gather the basics first

Before writing anything, make sure these are settled (ask the user if ambiguous):

- **ScriptName** — PascalCase/CamelCase, no spaces (e.g. `Mirror`, `SelectSameParent`,
  `UVW100`). This becomes `MaxStack_<ScriptName>`.
- **buttonText** — short English label, must fit a toolbar/menu button (~20 chars max,
  e.g. `"Sel. same Group parent"`, `"Remove materials"`). This is the tool's title.
- **tooltip** — `"<buttonText> : <one short English sentence describing the action>"`,
  e.g. `"Bitmap Downscaler : Check all bitmaps in the scene and resize with conditions"`.
  The sentence must describe what the tool does; never repeat the title
  (`"Mirror : Mirror Tool"` is wrong).
- **Description** — one short English paragraph explaining what the tool does and
  why. All scripts in this project are English-only: header descriptions, inline
  comments, and every user-facing string (`messageBox`, `format`, labels, tooltips)
  should be in English.
- **Shape of the tool** — does it run once and finish (no UI), show a rollout dialog,
  or need interactive viewport picking (a `tool` struct)? This determines the body
  pattern to use (section 5).

## 2. File naming — non-negotiable

New files go directly in `src/`, named:

```
MaxStack-MaxStack_<ScriptName>.mcr
```

e.g. `MaxStack-MaxStack_SelectSameParent.mcr`. This matters beyond style: the build
script (`make_mzp.cmd` → generated `install_scripts.ms`) wipes any existing
`MaxStack-*.mcr` / `MaxStack_*.mcr` in the user's macros folder before reinstalling,
and every other file in `src/` gets copied into the user's macros folder verbatim
under its own name **and run with `fileIn`** (every `.ms` and `.mcr`) — so an
unprefixed or oddly-named file either won't get cleaned up on reinstall, won't be
recognized as a MaxStack script, or (for a loose `.ms`) will run at install time.

(You'll see one legacy exception, `MaxStack_MaxStack_PasteClipboardImg.mcr`, using an
underscore instead of a hyphen after the first `MaxStack`. That's old — don't copy it;
use the hyphen form for anything new. A few older macro names also lack the
`MaxStack_` prefix — `Bitmap_Downscaler`, `Pivot_SaveRecover`, `MaxStack_Aligner` in
`..._Align.mcr`. Don't rename them: users' toolbars and menus point at those names.)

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
    tooltip:"<Title> : <description sentence>"
    buttonText:"<Title>"
    iconName:"MaxStack/<IconName>"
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
    tooltip:"<Title> : <description sentence>"
    buttonText:"<Title>"
    iconName:"MaxStack/<IconName>"
(
    ...body...
)
```

- `category:"MaxStack"` always, so the tool shows up under the MaxStack category in
  3ds Max's Customize UI and gets picked up by the script manager / cleanup logic.
- `iconName:"MaxStack/<IconName>"` always, right after `buttonText`. `<IconName>` is
  usually the ScriptName (or the macro name without `MaxStack_`). It loads
  `usericons\MaxStack\<IconName>.svg`, so the icon shows in menus, on toolbar
  buttons and in Customize UI. Never use the legacy `Icon:#("name",1)` form.
  Only `MaxStack_Menu`, `MaxStack_About` and `MaxStack_ScriptManager` have no icon.
- Only the macro header's `tooltip` follows the "Title : description" rule; tooltips
  on buttons inside a rollout are plain sentences.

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

**Tool with its own rollout dialog** — declare the rollout name `global` with a
`MaxStack_` prefix, destroy any leftover instance first (so re-running the macro
doesn't error on a duplicate rollout name), define the rollout, then create it:

```maxscript
global MaxStack_MyToolRollout
try(DestroyDialog MaxStack_MyToolRollout)catch()

rollout MaxStack_MyToolRollout "My Tool" width:200 height:100
(
    local someState = #()   -- dialog state: rollout locals, not globals

    button btn1 "Do thing" width:100
    on btn1 pressed do
    (
        undo "Do thing" on
        (
            -- scene edits here
        )
    )
)
CreateDialog MaxStack_MyToolRollout
```

**Interactive viewport picking** — use a `tool` struct and `startTool`, mirroring
`MaxStack_TapeTool`:

```maxscript
tool MyPickTool
(
    on mousePoint click do ( ... )
    on mouseMove click do ( ... )
)
startTool MyPickTool
```

**Small choice dialog** (e.g. pick one group among several) — a modal rollout, see
`MaxStack_GroupAttach`. Rollout locals are reset every time the rollout opens, so
values set on the rollout before `CreateDialog` are lost: pass the input and the
answer through one dedicated global (`MaxStack_<Tool>_Pick = #(items, answer)`),
read it after `CreateDialog ... modal:true` returns, then set it back to `undefined`.

### Robustness rules (learned from fixing existing tools)

- **Guard every input.** Check "nothing selected" / "no valid node" / "no active
  grid" up front with
  `messageBox "..." title:"MaxStack Error"` rather than letting the script throw.
  Test `isValidNode` before using any stored node.
- **Handle cancellation.** Interactive creation (`startObjectCreation`, `pickObject`,
  `pickPoint`) can be cancelled with right-click/Esc: check the result before using
  it and delete any half-created node.
- **Verify, then report.** When an operation can silently fail (attach to group,
  layer change...), check the result per object afterwards and show every failure
  in a single `messageBox` (object name + reason). Log success to the Listener with
  `format`.
- **New nodes go on the current layer.** Put every node the script creates
  (including tape/camera targets) on `LayerManager.current` explicitly:
  `for n in #(a, b) do LayerManager.current.addNode n`.
- **Follow the active view's space.** When a tool builds a temporary reference
  (point, coordinate system), orient it on `activeGrid` only when the active
  viewport is a grid view (`viewport.getType() == #view_grid`); in any other view
  (Top, Front, Perspective...) use world axes, even if a grid is active.
- **Restore the user's state exactly.** Save and restore what the tool changes:
  reference coordinate system (`getRefCoordSys` → `toolMode.coordsys`, `#hybrid`
  maps back to `#view`), transform center (`getCoordCenter`), active viewport
  (`viewport.activeViewport`), viewport types, selection. Don't flatten everything
  back to a default.
- **Delete what you create, by reference.** Remove temporary helpers through the
  variable that holds them (`delete myPoint`), never by name (`$'name'`): a user
  object with the same name would be deleted.
- **Groups.** Selecting a closed group selects its head and members: work on the
  top-level nodes of the selection (parent not in the selection). The "main group"
  of a node is its outermost group head. A node inside another (open) group must be
  detached (`detachNodesFromGroup`) before `attachNodesToGroup` can move it.
- **Callbacks.** Register them on rollout open and remove them on close, all under
  one id (`#MaxStack_<ScriptName>`). Use string scripts that call rollout functions
  (`"MaxStack_MyToolRollout.onSelectionChanged()"`). Store a `NodeEventCallback` in
  a rollout local and set it to `undefined` + `gc light:true` on close. Don't
  delete nodes inside `#nodePreDelete`: collect them there and delete them in
  `#nodePostDelete` behind a re-entrancy flag.
- **Globals.** Prefer `local` and rollout locals; use `global` only for the rollout
  name, a cross-dialog hand-off, or state that must survive the dialog being closed.
  Every global gets a `MaxStack_` prefix.
- Inline comments are English throughout; numbered step comments (`-- 1. ...`,
  `-- 2. ...`) for anything non-trivial. Don't reintroduce French when editing.

## 6. Icon — `src/icons/<IconName>.svg`

Every tool needs one. `install_scripts.ms` copies `src/icons/*.svg` to
`usericons\MaxStack\`. Style, to match the existing set:

```xml
<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke-linecap="round" stroke-linejoin="round">
  <!-- Main shape, grey -->
  <path d="..." stroke="#D9D9D9" stroke-width="1.5"/>
  <!-- What the tool acts on / produces, accent -->
  <path d="..." stroke="#FFA000" stroke-width="1.5"/>
</svg>
```

- 24×24 viewBox, strokes 1.2–2, grey `#D9D9D9` for context, orange `#FFA000` for the
  action or result. Plain paths/rects/circles only (no text, gradients, filters).
- Keep a 2 px margin; the icon must read at 24 px on the dark 3ds Max theme.
- Check it before committing: render a preview on a dark background (`#3c3c3c`) at
  24 px and ~72 px with headless Chrome (`chrome --headless=new --screenshot=...`)
  in the scratchpad, and look at it.

## 7. Toolbar — `src/MaxStack_Toolbar.ms`

The "MaxStack Tools" toolbar is generated from the `tools` list in this script and
rebuilt at every install (it runs through `fileIn` after the macros are loaded).
Add one entry per new tool:

```maxscript
#("<macroScript name>", "<IconName>", "<same tooltip as the macro>"),
```

- Place it in its theme block (drawing and measure, transform, selection, modeling,
  materials and render) — the list order is the toolbar order.
- The third field must match the macro's `tooltip` exactly.
- Not in the toolbar: `MaxStack_Menu` (dynamic menu), `MaxStack_About`,
  `MaxStack_ScriptManager` (help).
- The script only replaces the toolbar named exactly "MaxStack Tools"; it never
  touches other toolbars (the user has a personal toolbar named "MaxStack").
- The toolbar is laid out as a square (`toolbarRows`); that only shows when it is
  floating — docked toolbars are a single row.
- Cross-check after editing: each entry's macro exists in `src/*.mcr`, its SVG
  exists in `src/icons/`, and the macro's `iconName` matches.

## 8. Converting a legacy script (`_MyTools_*.ms` and similar)

1. Read the whole script and list its bugs (notes at the top of the file, dead
   handlers, globals leaking between runs, missing guards).
2. Write `src/MaxStack-MaxStack_<ScriptName>.mcr` with header, macroScript
   declaration (sections 3–4), English text, rollout locals instead of globals, and
   the robustness rules (section 5). Keep the original behavior unless it is a bug;
   say which behaviors changed.
3. Add the icon (section 6) and the toolbar entry (section 7).
4. **Move** the legacy file to `_old/` (git-ignored) — don't delete it, and don't
   leave it in `src/`: the build would ship it and run it at install time.

## 9. Files and line endings

- Write new files as ASCII/UTF-8. When editing an existing file, keep its line
  endings (some `.mcr` are CRLF, most are LF). `.cmd` files must stay CRLF: `goto`
  labels break with LF.
- `make_mzp.cmd` uses `EnableDelayedExpansion`: a literal `!` in a command must be
  written `^!` inside quotes (e.g. `"-x^!desktop.ini"`).
- `desktop.ini` (written by Windows when files are copied into a folder) is
  git-ignored and excluded from the package; never ship it.

## 10. After creating or changing a tool

- The file alone is enough for local testing: drop it in the user's `usermacros`
  folder (or just run it directly in 3ds Max) and it'll appear under Customize UI →
  Category "MaxStack". Nothing can be tested from here: tell the user exactly what
  to test in 3ds Max (normal case, cancel case, edge case).
- **Don't hand-edit `MaxStack.mnx`.** It's a transformation log that 3ds Max's own
  Customize User Interface editor writes when the user drags the action into a
  menu — it's copied back into `src/` by `make_mzp.cmd` from 3ds Max's live
  "User Settings" folder. Adding a menu entry for the new script is a manual step
  done inside 3ds Max, not something to script.
- Packaging a new release (`make_mzp.cmd`) auto-bumps `version.txt`, zips `src/`
  into a `.mzp`, and optionally pushes + cuts a GitHub release — that's a separate,
  explicit step the user runs themselves; don't trigger it as a side effect of
  just adding a script. Don't commit unless asked.

Checklist for every tool:

- [ ] `src/MaxStack-MaxStack_<ScriptName>.mcr`, header block, `macroScript` (capital S)
- [ ] `category:"MaxStack"`, `tooltip:"<Title> : <sentence>"`, `buttonText`, `iconName`
- [ ] English only; guards, cancel handling, undo, state restored
- [ ] `src/icons/<IconName>.svg`, previewed
- [ ] Entry in `src/MaxStack_Toolbar.ms` with the same tooltip
- [ ] Legacy source moved to `_old/`
- [ ] Test steps given to the user

## Reference examples

- `MaxStack-MaxStack_SelectSameParent.mcr` — short one-shot action: header block,
  declaration, numbered comments, "nothing valid selected" fallback.
- `MaxStack-MaxStack_GridTool.mcr` — rollout tool with scene callbacks, saved and
  restored viewport state, new nodes on the current layer.
- `MaxStack-MaxStack_GroupAttach.mcr` — modal choice dialog, per-object verification
  with a single error report, detach-then-attach for groups.
- `MaxStack-MaxStack_Mirror.mcr` — temporary helper aligned on the active grid,
  exact restore of coordinate system and transform center.
