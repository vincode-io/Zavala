# Zavala Behavior Inventory

The source of truth for what the behavior suite protects. See `SPEC.md` for the rules.

- **ID** never changes and is never reused. The test's display name starts with it.
- **Behavior** is one sentence about what the user sees, not about code.
- **Layer:** L1 model/command (`VinOutlineKitTests`), L2 editor (`ZavalaTests`), L3 smoke (`ZavalaUITests`).
- **Test:** `Suite/function()`, as `-only-testing` takes it.
- **Status:** `uncovered`, `covered · verified <date>` (its mutation in `mutations/<ID>.patch` failed the test), or `diverged → DV-nnn`. A `· known bug ZB-nnn` suffix means part of the test is wrapped in `withKnownIssue`.

Tools: `tools/behavior-report.sh` (what's broken), `tools/mutate.sh <ID>` (prove the test can fail). Before writing tests, read `HARNESS-NOTES.md`.

---

# P1 — Outline editing and UI core

Unless noted, undo restores the outline exactly and redo re-applies the edit; every edit test checks both.

Drafted from reading Zavala's code (Task 6). A **(?)** marks a sentence I'm not sure matches Zavala; covering it either confirms it or rewrites it to match what Zavala does.

## ED: Editing — Indent / Outdent

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| ED-010 | Indenting a row (Tab) makes it the last child of the row above it, bringing its children along | L1 | IndentBehaviors/ed010() | covered · verified 2026-10-09 |
| ED-011 | Indenting the first row at its level does nothing, and Indent is unavailable for it | L1 | IndentBehaviors/ed011() | covered · verified 2026-10-09 |
| ED-012 | After Tab, the cursor stays at the same character position in the moved row | L2 | IndentEditorBehaviors/ed012() | covered · verified 2026-10-09 |
| ED-013 | Indenting several adjacent rows makes them all children of the row above, in their original order | L1 | IndentBehaviors/ed013() | covered · verified 2026-10-09 |
| ED-014 | Indenting a row under a collapsed row expands that row so the moved row stays visible | L1 | IndentBehaviors/ed014() | covered · verified 2026-10-09 |
| ED-015 | Outdenting a row (Shift-Tab) moves it, with its children, to just after its parent; rows below it stay under the old parent | L1 | IndentBehaviors/ed015() | covered · verified 2026-10-09 |
| ED-016 | Outdenting a top-level row does nothing, and Outdent is unavailable for it | L1 | IndentBehaviors/ed016() | covered · verified 2026-10-09 |
| ED-017 | Outdenting several sibling rows keeps their order, placed just after their old parent | L1 | IndentBehaviors/ed017() | covered · verified 2026-10-09 |
| ED-018 | Outdenting a row together with one of its own children moves only the row; the child stays inside it | L1 | IndentBehaviors/ed018() | covered · verified 2026-10-09 |
| ED-019 | Indenting an incomplete row under a completed row marks that row incomplete | L1 | IndentBehaviors/ed019() | covered · verified 2026-10-14 |
| ED-020 | Indenting a completed row under an incomplete row whose children are then all complete marks that row complete | L1 | IndentBehaviors/ed020() | covered · verified 2026-10-14 |
| ED-021 | Outdenting the last incomplete child of a row whose other children are complete marks that row complete | L1 | IndentBehaviors/ed021() | covered · verified 2026-10-09 |
| ED-022 | Indenting while editing a row keeps its new text; undo restores both the position and the earlier text | L1 | IndentBehaviors/ed022() | covered · verified 2026-10-09 |

## ED: Editing — Creating rows

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| ED-030 | Return at the end of a row creates an empty row just below it at the same level, and the cursor moves into it | L2 | CreateRowEditorBehaviors/ed030() | covered · verified 2026-10-09 |
| ED-031 | Return at the end of a row whose children are showing creates the new row as its first child | L1 | CreateRowBehaviors/ed031() | covered · verified 2026-10-09 |
| ED-032 | Return at the end of a collapsed row with children creates the new row as its next sibling, after the hidden children | L1 | CreateRowBehaviors/ed032() | covered · verified 2026-10-09 |
| ED-033 | With the "create rows at same level" setting, Return at the end of a row with showing children creates a sibling instead of a first child | L2 | CreateRowEditorBehaviors/ed033() | covered · verified 2026-10-09 |
| ED-034 | Return at the start of a row that has text creates an empty row above it; the cursor stays in the original row | L2 | CreateRowEditorBehaviors/ed034() | covered · verified 2026-10-09 |
| ED-035 | Return in an empty row that is the last child of its parent outdents it instead of creating a row | L2 | CreateRowEditorBehaviors/ed035() | covered · verified 2026-10-14 |
| ED-036 | Return in an empty row that is not the last child (or is top-level) creates an empty row above it | L2 | CreateRowEditorBehaviors/ed036() | covered · verified 2026-10-09 |
| ED-037 | Shift-Return creates an empty row above the current row and moves the cursor into it | L2 | CreateRowEditorBehaviors/ed037() | covered · verified 2026-10-09 |
| ED-038 | Add Row Below (Ctrl-Return) creates an empty row below the current row and Add Row Above (Shift-Return) one above; both move the cursor into it | L2 | CreateRowEditorBehaviors/ed038() | covered · verified 2026-10-09 |
| ED-039 | Add Row Inside (Cmd-}) creates an empty first child of the current row, expanding it if collapsed, and moves the cursor into it | L2 | CreateRowEditorBehaviors/ed039() | covered · verified 2026-10-09 |
| ED-040 | Add Row Outside (Cmd-{) creates an empty row just after the current row's parent, and is unavailable for top-level rows | L1 | CreateRowBehaviors/ed040() | covered · verified 2026-10-09 |
| ED-041 | Creating a row inside a completed row marks that row incomplete | L1 | CreateRowBehaviors/ed041() | covered · verified 2026-10-09 |
| ED-042 | Text typed into the current row before creating a new row is kept; undo removes only the new row and leaves the text | L1 | CreateRowBehaviors/ed042() | covered · verified 2026-10-09 |
| ED-043 | While focused on a row, Return at the end of the focused row creates its first child | L1 | CreateRowBehaviors/ed043() | covered · verified 2026-10-09 |

## ED: Editing — Split and join

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| ED-050 | Return in the middle of a row's text splits it: text after the cursor moves to a new row just below, and the cursor goes to the start of that row | L2 | SplitJoinEditorBehaviors/ed050() | covered · verified 2026-10-09 |
| ED-051 | Splitting a row whose children are showing puts the second half as its first child | L1 | SplitJoinBehaviors/ed051() | covered · verified 2026-10-09 |
| ED-052 | Splitting keeps bold, italic, and links on each half of the text | L1 | SplitJoinBehaviors/ed052() | covered · verified 2026-10-09 |
| ED-053 | Shift-Option-Return splits at the cursor like Return; at the very start of the row it creates an empty row above without moving the cursor | L2 | SplitJoinEditorBehaviors/ed053() | covered · verified 2026-10-09 |
| ED-054 | Delete at the start of a row joins its text onto the end of the row above, when that row is its previous sibling | L2 | SplitJoinEditorBehaviors/ed054() | covered · verified 2026-10-09 |
| ED-055 | Delete at the start of a row does nothing when the row above is not its sibling (e.g. it is the parent) | L2 | SplitJoinEditorBehaviors/ed055() | covered · verified 2026-10-09 |
| ED-056 | Rows with children are never joined into the row above; Delete at their start does nothing | L2 | SplitJoinEditorBehaviors/ed056() | covered · verified 2026-10-14 |
| ED-057 | After a join, the cursor sits at the join point | L2 | SplitJoinEditorBehaviors/ed057() | covered · verified 2026-10-09 |
| ED-058 | Undo of a split restores the single row and its text; undo of a join restores both rows | L1 | SplitJoinBehaviors/ed058() | covered · verified 2026-10-09 |
| ED-059 | Joining two rows keeps both notes: the lower row's note follows the upper row's | L1 | SplitJoinBehaviors/ed059() | covered · verified 2026-10-14 |

## ED: Editing — Deleting rows

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| ED-070 | Delete in an empty row without children deletes the row and puts the cursor at the end of the row above | L2 | DeleteRowEditorBehaviors/ed070() | covered · verified 2026-10-09 |
| ED-071 | Delete in an empty row that has children does nothing | L2 | DeleteRowEditorBehaviors/ed071() | covered · verified 2026-10-09 |
| ED-072 | Delete Rows (Shift-Cmd-Delete) deletes the selected rows together with all their children | L2 | DeleteRowEditorBehaviors/ed072() | covered · verified 2026-10-09 |
| ED-073 | Deleting the last incomplete child of a row whose other children are complete marks that row complete | L1 | DeleteRowBehaviors/ed073() | covered · verified 2026-10-09 |
| ED-074 | Deleting rows in row-selection mode selects the row now in the first deleted row's place, or the last row if none | L2 | DeleteRowEditorBehaviors/ed074() | covered · verified 2026-10-14 |
| ED-075 | Delete Completed Rows (Cmd-D) deletes every completed row in the outline, with their children, after a confirmation unless confirmation was turned off | L2 | DeleteRowEditorBehaviors/ed075() | covered · verified 2026-10-14 |
| ED-076 | Undo of a delete restores the rows, with children, in their original positions | L1 | DeleteRowBehaviors/ed076() | covered · verified 2026-10-14 |

## ED: Editing — Moving rows up and down

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| ED-090 | Move Up (Ctrl-Cmd-↑) swaps a row, with its children, with the sibling above it | L1 | MoveRowBehaviors/ed090() | covered · verified 2026-10-09 |
| ED-091 | Move Down (Ctrl-Cmd-↓) swaps a row, with its children, with the sibling below it | L1 | MoveRowBehaviors/ed091() | covered · verified 2026-10-09 |
| ED-092 | Move Up is unavailable for a first child and Move Down for a last child; rows never move to another parent this way | L1 | MoveRowBehaviors/ed092() | covered · verified 2026-10-09 |
| ED-093 | Moving several adjacent siblings up or down moves them together, keeping their order | L1 | MoveRowBehaviors/ed093() | covered · verified 2026-10-09 |
| ED-094 | Move Up/Down is unavailable when the selected rows have different parents | L1 | MoveRowBehaviors/ed094() | covered · verified 2026-10-09 |
| ED-095 | After Move Up/Down the cursor stays at the same position in the moved row | L2 | MoveRowEditorBehaviors/ed095() | covered · verified 2026-10-09 |

## ED: Editing — Collapse and expand

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| ED-110 | Collapse (Cmd-0) hides a row's descendants; Expand (Cmd-9) shows them again with their own collapse state intact | L1 | CollapseBehaviors/ed110() | covered · verified 2026-10-09 |
| ED-111 | Collapse and Expand are unavailable for rows without children | L1 | CollapseBehaviors/ed111() | covered · verified 2026-10-09 |
| ED-112 | Collapse All in Row (Opt-Cmd-0) collapses the row and every descendant with children; Expand All in Row (Opt-Cmd-9) expands them all | L1 | CollapseBehaviors/ed112() | covered · verified 2026-10-09 |
| ED-113 | Collapse All in Outline (Ctrl-Cmd-0) and Expand All in Outline (Ctrl-Cmd-9) apply to every row with children | L1 | CollapseBehaviors/ed113() | covered · verified 2026-10-09 |
| ED-114 | Collapse Parent Row (Ctrl-Opt-Cmd-0) collapses the parent of the current row | L2 | CollapseEditorBehaviors/ed114() | covered · verified 2026-10-09 |
| ED-115 | Clicking a row's disclosure triangle toggles it; Option-click applies to all its descendants too | L2 | CollapseEditorBehaviors/ed115() | covered · verified 2026-10-09 |
| ED-116 | Collapse and expand are undoable | L1 | CollapseBehaviors/ed116() | covered · verified 2026-10-09 |
| ED-117 | Collapsing a row while the cursor is in one of its descendants moves the cursor to the end of the collapsed row | L2 | CollapseEditorBehaviors/ed117() | covered · verified 2026-10-14 |

## ED: Editing — Completing rows

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| ED-130 | Complete (Cmd-Return) marks the current row complete; pressing it again marks it incomplete | L2 | CompleteEditorBehaviors/ed130() | covered · verified 2026-10-09 |
| ED-131 | Completing a row doesn't change its children's completion | L1 | CompleteBehaviors/ed131() | covered · verified 2026-10-09 |
| ED-132 | Completing the last incomplete child of a row marks that row complete too | L1 | CompleteBehaviors/ed132() | covered · verified 2026-10-09 |
| ED-133 | Marking a child incomplete marks its completed parent incomplete too | L1 | CompleteBehaviors/ed133() | covered · verified 2026-10-09 |
| ED-134 | With several rows selected, Complete marks them all complete if any is incomplete; otherwise it marks them all incomplete | L2 | CompleteEditorBehaviors/ed134() | covered · verified 2026-10-14 |
| ED-135 | With completed rows hidden, completing the current row hides it and moves the cursor to the row above | L2 | CompleteEditorBehaviors/ed135() | covered · verified 2026-10-09 |
| ED-136 | With the filter on, completed rows are hidden together with their children; turning the filter off shows them again | L1 | CompleteBehaviors/ed136() | covered · verified 2026-10-09 |
| ED-137 | Turn Filter On (Shift-Cmd-H) switches the Hide Completed and Hide Notes choices on and off together, without forgetting which ones were chosen | L1 | CompleteBehaviors/ed137() | covered · verified 2026-10-09 |

## ED: Editing — Notes and in-row text

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| ED-150 | Add Note (Ctrl--) gives the current row an empty note and moves the cursor into it | L2 | NoteEditorBehaviors/ed150() | covered · verified 2026-10-09 |
| ED-151 | Ctrl-- on a row that already has a note moves the cursor between its topic and its note | L2 | NoteEditorBehaviors/ed151() | covered · verified 2026-10-09 |
| ED-152 | Delete Note (Ctrl-Shift--) removes the note from the selected rows; undo brings the text back | L1 | NoteBehaviors/ed152() | covered · verified 2026-10-09 |
| ED-153 | Delete in an empty note removes the note and moves the cursor back to the end of the topic | L2 | NoteEditorBehaviors/ed153() | covered · verified 2026-10-09 |
| ED-154 | Option-Return in a topic inserts a line break inside the row instead of creating a row | L2 | NoteEditorBehaviors/ed154() | covered · verified 2026-10-09 |
| ED-155 | Option-Tab inserts a tab character instead of indenting | L2 | NoteEditorBehaviors/ed155() | covered · verified 2026-10-09 |
| ED-156 | Hide Notes hides note text in the editor without deleting it | L2 | NoteEditorBehaviors/ed156() | covered · verified 2026-10-09 |

## ED: Editing — Cut, copy, paste, duplicate

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| ED-170 | Copying selected rows copies them with all their children, notes, and completion | L2 | ClipboardEditorBehaviors/ed170() | covered · verified 2026-10-09 |
| ED-171 | Cutting selected rows removes them (with children) and puts them on the clipboard; undo restores them | L2 | ClipboardEditorBehaviors/ed171() | covered · verified 2026-10-14 |
| ED-172 | Pasting rows inserts them after the current row at the same level, or as first children when its children are showing | L1 | ClipboardBehaviors/ed172() | covered · verified 2026-10-09 |
| ED-173 | Pasting plain text with several lines while editing a row's text inserts it as text in that row, not as new rows | L2 | ClipboardEditorBehaviors/ed173() | covered · verified 2026-10-09 |
| ED-174 | Duplicate Rows (Ctrl-Cmd-R) inserts a copy of the selected rows, with children, just after the last of them | L1 | ClipboardBehaviors/ed174() | covered · verified 2026-10-14 |
| ED-175 | Pasted and duplicated rows are new rows; changing them doesn't change the originals | L1 | ClipboardBehaviors/ed175() | covered · verified 2026-10-09 |

## ED: Editing — Drag and drop

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| ED-190 | Dragging rows between two rows moves them, with children, to that position | L1 | DropBehaviors/ed190() | covered · verified 2026-10-09 |
| ED-191 | Dropping rows onto a row makes them its first children | L1 | DropBehaviors/ed191() | covered · verified 2026-10-09 |
| ED-192 | Dropping rows onto themselves or their own descendants does nothing | L1 | DropBehaviors/ed192() | covered · verified 2026-10-09 |
| ED-193 | Dropping rows from another outline copies them into this outline; the source outline is unchanged | L1 | DropBehaviors/ed193() | covered · verified 2026-10-09 |
| ED-194 | Undo of a drop restores both the source and destination positions | L1 | DropBehaviors/ed194() | covered · verified 2026-10-09 |
| ED-195 | Moving several rows down together keeps them together, in order, at the drop position | L1 | DropBehaviors/ed195() | covered · verified 2026-12-29 (failed before the fix) |

Drag and drop is tested at the command level: a test can't perform a real drag, so each test runs the command the editor's drop delegate runs, with the destination the delegate computes. Open question: dragging a row *down* among its own siblings may land one place too far, because the delegate computes the index before the dragged row is removed (`Outline.moveRows` doesn't adjust it). That depends on UIKit's drag layout, so it needs a real drag (by hand, or an L3 flow in Task 19).

## ED: Editing — Group and sort

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| ED-210 | Group Rows (Opt-Cmd-G) puts the selected adjacent siblings under a new empty row inserted where the first one was, and moves the cursor into it | L2 | GroupSortEditorBehaviors/ed210() | covered · verified 2026-10-09 · cursor on Mac only; iPad open (see tasks/plan.md "Outstanding") |
| ED-211 | Group Rows is unavailable when the selected rows aren't adjacent siblings | L1 | GroupSortBehaviors/ed211() | covered · verified 2026-10-09 |
| ED-212 | Sort Rows (Opt-Cmd-S) sorts the selected adjacent siblings alphabetically, ignoring case; children move with their rows | L1 | GroupSortBehaviors/ed212() | covered · verified 2026-10-09 |
| ED-213 | Sort Rows is unavailable for a single row or rows that aren't adjacent siblings | L1 | GroupSortBehaviors/ed213() | covered · verified 2026-10-09 |
| ED-214 | Undo of group or sort restores the original structure and order | L1 | GroupSortBehaviors/ed214() | covered · verified 2026-10-09 |

## ED: Editing — Keyboard navigation, selection, and focus

The arrow keys check whether the cursor is on the row's top or bottom line in the hardware-key path (`pressesBegan`), which a test can't drive (no `UIPress` can be built). ED-230, ED-231, ED-233, and ED-234 therefore drive Ctrl-N/Ctrl-P, which reach the same move, so the arrow-to-edge mapping is unverified until an L3 flow covers it (Task 19).

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| ED-230 | Down arrow on a row's last line moves the cursor to the next visible row, keeping roughly the same horizontal position | L2 | KeyboardNavigationEditorBehaviors/ed230() | covered · verified 2026-10-09 |
| ED-231 | Up arrow on a row's first line moves the cursor to the previous visible row, keeping roughly the same horizontal position | L2 | KeyboardNavigationEditorBehaviors/ed231() | covered · verified 2026-10-09 |
| ED-232 | Ctrl-P and Ctrl-N move the cursor up and down a row, like the arrows | L2 | KeyboardNavigationEditorBehaviors/ed232() | covered · verified 2026-10-09 |
| ED-233 | Up from the first row moves the cursor to the tags field | L2 | KeyboardNavigationEditorBehaviors/ed233() | covered · verified 2026-10-09 |
| ED-234 | Down from the last row moves the cursor to the end of that row | L2 | KeyboardNavigationEditorBehaviors/ed234() | covered · verified 2026-10-09 |
| ED-235 | Navigation skips rows hidden inside collapsed rows | L2 | KeyboardNavigationEditorBehaviors/ed235() | covered · verified 2026-10-09 |
| ED-236 | Esc while editing a row selects that row (row-selection mode); Esc again returns the cursor to its text | L2 | KeyboardNavigationEditorBehaviors/ed236() | covered · verified 2026-10-09 |
| ED-237 | Tab and Shift-Tab are only offered while editing a row's topic, not its note or the title | L2 | KeyboardNavigationEditorBehaviors/ed237() | covered · verified 2026-10-09 |
| ED-238 | Focus In (Opt-Cmd-→) shows only the current row and its descendants; Focus Out (Opt-Cmd-←) shows the whole outline again | L2 | KeyboardNavigationEditorBehaviors/ed238() | covered · verified 2026-10-09 |
| ED-239 | Focus Out is unavailable when not focused | L2 | KeyboardNavigationEditorBehaviors/ed239() | covered · verified 2026-10-09 |

## ED: Editing — Undo across several edits

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| ED-250 | A sequence of mixed edits (create, type, indent, move, complete, delete) undoes step by step back to the exact original outline | L1 | UndoSequenceBehaviors/ed250() | covered · verified 2026-10-09 |
| ED-251 | After undoing a sequence, redo re-applies each step in order, ending at the exact edited outline | L1 | UndoSequenceBehaviors/ed251() | covered · verified 2026-10-09 |
| ED-252 | Typing in a row and then a structural edit undo separately: the first undo reverts the structure, the next reverts the typing | L2 | UndoSequenceEditorBehaviors/ed252() | covered · verified 2026-10-10 |

## ED: Editing — Text formatting

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| ED-270 | Bold (Cmd-B) toggles bold on the selected text in a topic or note | L2 | FormatEditorBehaviors/ed270() | covered · verified 2026-10-09 |
| ED-271 | Italic (Cmd-I) toggles italic on the selected text | L2 | FormatEditorBehaviors/ed271() | covered · verified 2026-10-09 |
| ED-272 | Code (Ctrl-Opt-Cmd-C) toggles inline code style on the selected text | L2 | FormatEditorBehaviors/ed272() | covered · verified 2026-10-09 |
| ED-273 | Highlight (Ctrl-Opt-Cmd-H) toggles highlighting on the selected text | L2 | FormatEditorBehaviors/ed273() | covered · verified 2026-10-09 |
| ED-274 | With no text selected, a formatting command applies to the text typed next | L2 | FormatEditorBehaviors/ed274() | covered · verified 2026-10-09 |
| ED-275 | Formatting stays with its text when the row is moved, copied, split, or joined | L1 | FormatBehaviors/ed275() | covered · verified 2026-10-09 |
| ED-276 | Formatting changes are undoable | L2 | FormatEditorBehaviors/ed276() | covered · verified 2026-10-09 |

## ED: Editing — Title and tags field

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| ED-290 | Typing in the title changes the outline's title (saved once typing pauses); Undo and Redo change it back and forth | L2 | TitleTagsEditorBehaviors/ed290() | covered · verified 2026-10-09 |
| ED-291 | Return in the title moves the cursor to the tags field, without adding a line break to the title | L2 | TitleTagsEditorBehaviors/ed291() | covered · verified 2026-10-09 |
| ED-292 | Return in the empty tags field adds an empty row at the top of the outline and puts the cursor in it; Undo removes the row | L2 | TitleTagsEditorBehaviors/ed292() | covered · verified 2026-10-09 |
| ED-293 | Up arrow in the tags field moves the cursor to the end of the title | L2 | TitleTagsEditorBehaviors/ed293() | covered · verified 2026-10-09 |
| ED-294 | Down arrow in the title moves the cursor to the tags field | L2 | TitleTagsEditorBehaviors/ed294() | covered · verified 2026-10-09 |
| ED-295 | Down arrow in the tags field moves the cursor to the end of the first row; in an empty outline it does nothing | L2 | TitleTagsEditorBehaviors/ed295() | covered · verified 2026-10-09 |
| ED-296 | While focused in on a row, Return in the empty tags field moves the cursor to the end of the first row shown instead of adding a row | L2 | TitleTagsEditorBehaviors/ed296() | covered · verified 2026-10-09 |

---

# P1b — Persistence: nothing the user typed is lost

Drafted 2026-10-13 from reading `Outline.swift` (`load`, `unload`, `save`, `forceSave`), `Outline+Persistence.swift`, `RowsFile`, `ImagesFile`, `AccountFile`, and `ManagedResourceFile` (in the VinUtility package). Nothing here is covered yet: every row is `uncovered`. A **(?)** marks a sentence I couldn't confirm from the code alone; covering it confirms or rewrites it, as in P1. See `SPEC.md`, "Persistence tests", for why this area is in scope and what the tests may and may not assert.

How these are tested: build an outline, save it through the public API, drop the in-memory copy (`unload()`, or a new account manager on the same folder), load it again, and compare with `OutlineSnapshot`. A test never opens the file, and it never asserts on the file's format or on exact save timing. Waiting for an automatic save uses a generous timeout.

How storage is laid out, for the reader (not asserted by tests): each outline has a rows file (`<uuid>.plist`) and, if it has images, an images file; the list of outlines and each outline's title, tags, and settings live in the account file (`account.plist`). Saves are debounced by about 5 seconds, and happen at once on `unload()`, `save()`, `suspend()`, or when another process asks for the file.

## PS: Reopening what was saved

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| PS-001 | A saved outline reopens with the same rows, in the same order and nesting, with the same text | L1 | PersistenceBehaviors/ps001() | covered · verified 2026-10-13 |
| PS-002 | Row notes, completion, and collapsed/expanded state reopen as they were | L1 | PersistenceBehaviors/ps002() | covered · verified 2026-10-13 |
| PS-003 | Bold, italic, and links in row text reopen as typed (highlight is not covered yet) | L1 | PersistenceBehaviors/ps003() | covered · verified 2026-10-13 |
| PS-004 | Code formatting reopens as Code (Zavala recognizes Code by its monospaced font, because the saved form drops custom attributes; the fix to that limit is the maintainer's open question in discussion #328) | L1 | PersistenceReopenBehaviors/ps004() | covered · verified 2026-10-13 |
| PS-005 | The outline's title, tags, owner, and numbering style reopen unchanged after the app restarts | L1 | PersistenceReopenBehaviors/ps005() | covered · verified 2026-10-13 |
| PS-006 | After many moves, indents, outdents, and undos, the rows reopen in exactly the order they were showing | L1 | PersistenceReopenBehaviors/ps006() | covered · verified 2026-10-13 |
| PS-007 | Images attached to rows reopen on the same rows | L1 | PersistenceReopenBehaviors/ps007() | covered · verified 2026-10-13 |
| PS-008 | Removing the last image from an outline, then reopening, shows no images (no stale ones come back), and a picture added afterwards is kept | L1 | PersistenceReopenBehaviors/ps008() | covered · verified 2026-10-13 |
| PS-009 | Rows deleted before saving stay deleted after reopening; so do outlines deleted from the account | L1 | PersistenceReopenBehaviors/ps009() | covered · verified 2026-10-13 |
| PS-010 | An outline created or imported (OPML, Markdown) and then closed without further edits reopens with its content | L1 | PersistenceReopenBehaviors/ps010() | covered · verified 2026-10-13 |
| PS-011 | The list of outlines, and which tags exist, reopen when the app restarts (a new account manager on the same folder) | L1 | PersistenceReopenBehaviors/ps011() | covered · verified 2026-10-13 |

## PS: Edits are kept when the app stops

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| PS-020 | An edit followed by `save()` is there after reopening | L1 | PersistenceBehaviors/ps020() | covered · verified 2026-10-13 |
| PS-021 | An edit followed by `unload()` (closing the outline) is there after reopening, even if the automatic save hasn't fired yet | L1 | PersistenceBehaviors/ps021() | covered · verified 2026-10-13 |
| PS-022 | An edit followed by `suspend()` (the app goes to the background) is on disk right away, both for the outline and for the whole app (suspending the account) | L1 | PersistenceEditsKeptBehaviors/ps022() | covered · verified 2026-10-13 |
| PS-023 | An edit left alone is saved without any action from the user | L1 | PersistenceEditsKeptBehaviors/ps023() | covered · verified 2026-10-13 |
| PS-024 | Undo and Redo changes are saved like any other edit | L1 | PersistenceEditsKeptBehaviors/ps024() | covered · verified 2026-10-13 |
| PS-025 | Text typed into a row and not yet turned into an edit is kept when the user leaves the outline right after typing | L2 | PersistenceEditorBehaviors/ps025() | covered · verified 2026-10-13 |
| PS-026 | An outline open in two places is not unloaded when one place closes it: its rows are still there, and the last close saves it | L1 | PersistenceBehaviors/ps026() | covered · verified 2026-10-13 |
| PS-027 | `forceSave()` writes the outline even when nothing marked it as changed | L1 | PersistenceEditsKeptBehaviors/ps027() | covered · verified 2026-10-13 |

## PS: Locked outlines

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| PS-030 | A locked outline reopens with all its rows, notes, and images intact once unlocked | L1 | PersistenceLockBehaviors/ps030() | covered · verified 2026-10-13 |
| PS-031 | Adding a lock, and removing it, keeps every row and note | L1 | PersistenceLockBehaviors/ps031() | covered · verified 2026-10-13 |
| PS-032 | A locked outline whose key can't be fetched does not lose its rows: they come back once the key does, even if the outline was saved in between (for example by a change arriving from iCloud) (today a save without the key writes an empty, unencrypted outline over the file, and the rows can't be recovered) | L1 | PersistenceLockBehaviors/ps032() | covered · verified 2026-12-07 |
| PS-033 | A locked outline whose key can't be fetched does not lose its images when it is saved in the meantime (a save with no images in memory used to delete the images file) | L1 | PersistenceLockBehaviors/ps033() | covered · verified 2026-12-07 |

## PS: Damaged data and failed saves

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| PS-040 | A rows file that can't be read is not silently replaced by an empty outline: the user is told, and the original file is kept for recovery **(?)** (today a decode failure is logged and the outline loads with no rows) | L1 | PersistenceDamageBehaviors/ps040() | covered · verified 2026-12-07 |
| PS-041 | A rows file that was cut short, as after a crash in the middle of a write, is treated the same as PS-040 **(?)** | L1 | PersistenceDamageBehaviors/ps041() | covered · verified 2026-12-07 |
| PS-042 | A save that fails (for example the disk is full) leaves the previous saved copy untouched, and the edit is tried again later rather than forgotten **(?)** | L1 | PersistenceDamageBehaviors/ps042() | covered · verified 2026-12-07 |
| PS-043 | A save that can't build its data (here, encryption fails) writes nothing, not even the unencrypted rows, and the edit is written once the outline can be saved again. After several failures in a row the user is told (`ManagedResourceFileRepeatedlyFailedToSave`) | L1 | PersistenceDamageBehaviors/ps043() | covered · verified 2026-12-07 |
| PS-044 | An outline listed in the account whose rows file is missing opens as an empty outline without crashing | L1 | PersistenceDamageBehaviors/ps044() | covered · verified 2026-10-13 |
| PS-045 | An images file that can't be read is treated the same as PS-040: the user is told, and the original file is kept for recovery | L1 | PersistenceDamageBehaviors/ps045() | covered · verified 2026-12-07 |

## PS: Changes made outside the app (another process writing the file)

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| PS-050 | A change to the rows file made elsewhere appears in the open outline when the outline has no unsaved edits | L1 | PersistenceExternalChangeBehaviors/ps050() | covered · verified 2026-10-13 |
| PS-051 | While the outline has unsaved edits, a change from elsewhere is not applied, and the user's version ends up on disk over it; the other version is not kept anywhere (last writer wins; recorded under quirks, since whether that is right is for the maintainer to say) | L1 | PersistenceExternalChangeBehaviors/ps051() | covered · verified 2026-10-13 |
| PS-052 | A file that was only partly written elsewhere is not loaded as if it were complete: the open outline keeps its rows, and the next edit saves a good file over the partial one | L1 | PersistenceExternalChangeBehaviors/ps052() | covered · verified 2026-10-13 |
| PS-060 | Deleting an account releases the system's file presenters for its account file and for its outlines' files, so nothing keeps being told about files that are gone (the iCloud account too) | L1 | PersistencePresenterBehaviors/ps060() | covered · verified 2026-12-05 |

## Notes and likely bugs

- **Out of reach of these tests:** files evicted by the OS on low disk space (mentioned in #285), real cross-device sync races (CloudKit), and the debug-only assertion for an extra `unload()`. Those need real devices or a release build.
- **Likely bugs to look for while covering (from reading the code, not yet run):**
  - PS-040 / PS-032: a read failure leaves the outline empty with no message. The next edit marks it changed, and the save then replaces the unreadable file with the new, mostly empty, content.
  - PS-042 / PS-043: `saveIfNecessary()` sets the changed flag to false before it saves, and a failed write is only logged, so the edit is never retried.
  - PS-051: `presentedItemDidChange` skips loading while the outline is changed, so a change from another device is ignored and then overwritten.
  - PS-004: Code formatting depends on a font, so it can be lost if the font mapping changes.
- **Seams the tests will need:** a way to drop the in-memory outline and load it again from the same folder without a full app restart. `TestHost` already gives a temporary accounts folder. Any new hook goes in `TestHost` and is listed in its commit.
- **Ordering when covering:** PS-001 to PS-003, PS-020 to PS-021, PS-026 first (the #285 failure mode), then PS-040 to PS-043, then the rest.

---

# P2 — Settings, search/replace, tags, links, images, numbering, zoom, history, Open Quickly, backlinks, lock, print, export, share

Drafted 2026-10-10 (Task 21) from reading the code. Nothing here is covered yet: every row is `uncovered`, and the **Layer** column is the layer I'd test it at. A **(?)** marks a sentence I couldn't confirm from the code alone; covering it confirms or rewrites it, as in P1. Behaviors P1 already covers (Focus In/Out ED-238, Hide Completed/Hide Notes ED-135–137 and ED-156, the tags field ED-29x, the create-rows setting ED-033) are not repeated here.

Notes on testing:
- Several settings live in `NSUbiquitousKeyValueStore` (outline defaults, owner, shortcuts menu), not `UserDefaults`. The harness has to prove it can set and reset them per test; that's the first thing Task 23 settles.
- Lock uses `LAContext` (device authentication) and the keychain; tests need a seam for authentication. Print and PDF export go through UIKit printing; test the content that is handed to them, not the print dialog.
- Share (the system share sheet) and Manage Sharing are CloudKit (P3, SY-050–SY-052). Only what Zavala builds before the sheet is P2.

## ST: Settings

Defaults and what each setting changes. "Default" means a fresh install.

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| ST-001 | Create Rows defaults to "indented with children"; the other choice is "at same level" (what each does is ED-031 and ED-033) | L2 | SettingsBehaviors/st001() | covered · verified 2026-10-13 |
| ST-002 | Editor width defaults to Normal (a readable column, 700 pt scaled to the text size); Wide is 900 pt; Full Width has no limit | L2 | SettingsBehaviors/st002() | covered · verified 2026-10-13 |
| ST-003 | Row Indent and Row Spacing default to Medium, and each can be set to Small, Medium, or Large | L2 | SettingsBehaviors/st003() | covered · verified 2026-10-13 |
| ST-004 | Scroll mode "Typewriter" keeps the typing line vertically centered as the cursor moves; "Normal" only scrolls enough to keep it visible | L2 | SettingsEditorEffectBehaviors/st004() | covered · verified 2026-10-14 · Mac and iPad (the test measures against the part of the editor the software keyboard leaves uncovered) |
| ST-005 | "Disable animations" makes centering the typing line happen instantly instead of animating (scrolling to a row and the other transitions are ST-025) | L2 | SettingsEditorEffectBehaviors/st005() | covered · verified 2026-10-14 |
| ST-006 | Color palette defaults to Automatic (follows the system); Light and Dark can be chosen | L2 | SettingsBehaviors/st006() | covered · verified 2026-10-13 |
| ST-007 | The Shortcuts menu is hidden by default, and the setting can be turned on and off | L2 | SettingsBehaviors/st007() | covered · verified 2026-10-13 |
| ST-008 | "Use main window as default" is off by default, and "Disable animations" is off by default | L2 | SettingsBehaviors/st008() | covered · verified 2026-10-13 |
| ST-009 | Outline defaults for a new outline: numbering style None, automatic links on, link-title replacement off, spell checking and auto-correct on; a new outline takes these values, and changing a default does not change existing outlines | L2 | SettingsBehaviors/st009() | covered · verified 2026-10-13 |
| ST-010 | The Auto-correct switch is disabled while spell checking is off (Settings, Outline Defaults) | L3 | UIFlows/autoCorrectSwitch() | covered · verified 2026-10-14 |
| ST-011 | Owner name, email, and URL default to empty; a new outline copies them, and the OPML export includes whichever are set (EX-006) | L2 | SettingsBehaviors/st011() | covered · verified 2026-10-13 |
| ST-012 | The default fonts are Zavala's built-in set: title, tags, backlinks, and level 1 of numbering, topic, and note; Restore Defaults is disabled while the saved fonts equal the defaults, including on a fresh install | L2 | SettingsFontBehaviors/st012() | covered · verified 2026-10-14 · Mac and iPad (the built-in sizes differ by platform) · ZB-015 fixed 2026-12-07 |
| ST-013 | Fonts can have a level added for numbering, topics, or notes; only the deepest added level can be deleted, and level 1 of each can't be; the list is in a fixed order (it isn't, see ZB-016) | L2 | SettingsFontBehaviors/st013() | covered · verified 2026-10-13 · known bug ZB-016 |
| ST-014 | A changed font setting changes the fonts the editor looks up without reopening the outline; rows deeper than the last configured level use the last level's font | L2 | SettingsFontBehaviors/st014() | covered · verified 2026-10-13 |
| ST-016 | "Confirm delete completed rows" is on by default: Delete Completed Rows asks, with "Delete once" and "Always delete"; "Always" turns the confirmation off for later | L2 | SettingsBehaviors/st016() | covered · verified 2026-10-13 |
| ST-017 | The editor uses a new editor width without reopening the outline: Normal and Wide are capped, Full Width fills the window | L2 | SettingsEditorEffectBehaviors/st017() | covered · verified 2026-10-14 |
| ST-018 | Changing Row Indent or Row Spacing re-lays out the open outline: each level steps in by 10, 13, or 16 pt (Small, Medium, Large), and a row's text sits higher in its cell for Small spacing than for Medium, and for Medium than for Large (spacing doesn't change a row's height) | L2 | SettingsEditorEffectBehaviors/st018() | covered · verified 2026-10-14 |
| ST-019 | Light and Dark force the appearance of the window as soon as the setting changes, and Automatic gives it back to the system (the other window kinds run the same update; only the main window is observed) | L2 | SettingsWindowBehaviors/st019() | covered · verified 2026-12-04 |
| ST-020 | Show Shortcuts Menu adds a Shortcuts menu to the menu bar, listing the shortcuts chosen in Settings, and turning it off takes it away (what the app delegate hands the menu system; that UIKit then rebuilds the bar isn't observed) | L2 | SettingsWindowBehaviors/st020() | covered · verified 2026-12-04 |
| ST-021 | With "Use main window as default" on, launching with no windows opens the main window instead of a lone outline window **(?)** | L3 | — blocked: the test app clears its settings at every launch, so a relaunch cannot show a saved setting (needs a seam) | uncovered |
| ST-022 | Delete Completed Rows asks first when confirmation is on, offering "Delete once", "Always delete", and Cancel: Cancel deletes nothing, "Delete once" deletes and keeps asking, "Always" deletes and turns the confirmation off so later deletes don't ask | L2 | SettingsEditorEffectBehaviors/st022() | covered · verified 2026-10-14 |
| ST-023 | Restore Defaults in the Fonts settings asks for confirmation first, and Cancel leaves the fonts alone | L3 | UIFlows/restoreDefaults() | covered · verified 2026-10-14 |
| ST-024 | An open outline's text is drawn in a new font setting without reopening it: topic size, note size, and deeper levels (colour and family aren't checked) | L2 | SettingsEditorEffectBehaviors/st024() | covered · verified 2026-10-14 |
| ST-025 | "Disable animations" makes moving the cursor to the tag field, and to a search result, scroll instantly instead of animating (ZB-027: the search result scroll animates either way; the row-note and title transitions are ST-026) | L2 | SettingsEditorEffectBehaviors/st025() | covered · verified 2026-12-04 · known bug ZB-027 |
| ST-026 | "Disable animations" makes the title and row-note resizing, and the insert, delete, and move of rows, happen without animation **(?)** | L2 **(?)** | — | uncovered |

ST-017 to ST-022 are the on-screen effects split off ST-002, ST-003, ST-006, ST-007, ST-008, and ST-016, which now say only what their tests check: the default value and that the setting can be changed.

## SR: Search and replace

The tests drive the same `Outline` calls that the editor's find session makes (`search`, `nextSearchResult`, `ReplaceSearchResultCommand`).

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| SR-001 | Searching shows only rows whose text or note contains the query (with their ancestors), and counts every match; the first match is the current one | L1 | SearchBehaviors/sr001() | covered · verified 2026-10-14 |
| SR-002 | Search is case-sensitive unless "ignore case" is on, and with "whole words" only matches a standalone word | L1 | SearchBehaviors/sr002() | covered · verified 2026-10-14 |
| SR-003 | Next/Previous moves the current match through the results and wraps from the last to the first and the first to the last | L1 | SearchBehaviors/sr003() | covered · verified 2026-10-14 |
| SR-004 | Rows marked complete are skipped while Hide Completed is on; notes are skipped while Hide Notes is on (each switch on its own) | L1 | SearchBehaviors/sr004() | covered · verified 2026-10-14 |
| SR-005 | An empty query shows the whole outline with no matches; changing the query replaces the previous results | L1 | SearchBehaviors/sr005() | covered · verified 2026-10-14 |
| SR-006 | Ending the search brings back the whole outline, with collapsed rows collapsed again (a match inside a collapsed row is shown while searching) | L1 | SearchBehaviors/sr006() | covered · verified 2026-10-14 |
| SR-007 | Replace changes the current match in a topic or a note, and that match can't be replaced a second time | L1 | SearchBehaviors/sr007() | covered · verified 2026-10-14 |
| SR-008 | Replace All changes every match, including in notes, in one undo step | L1 | SearchBehaviors/sr008() | covered · verified 2026-10-14 |
| SR-009 | Undo of Replace / Replace All restores the text exactly and makes the match replaceable again; redo changes it again. (It is undoable: the editor goes through `ReplaceSearchResultCommand`) | L1 | SearchBehaviors/sr009() | covered · verified 2026-10-14 |
| SR-010 | A search finds text that differs only by accents: "cafe" finds "café" with or without Ignore Case; "café" finds it only with Ignore Case on (ZB-021). Smart quotes are not folded: `don't` doesn't find `don’t` | L1 | SearchBehaviors/sr010() | covered · verified 2026-10-14 · known bug ZB-021 |
| SR-011 | Find, Find and Replace, Find Next, Find Previous, and Use Selection for Find are unavailable while a locked outline shows its locked screen, and offered again once it is unlocked (ZB-025: they are offered, and a search counts the matches in the hidden rows) | L2 | SearchEditorBehaviors/sr011() | covered · verified 2026-12-04 · known bug ZB-025 |
| SR-012 | Replace All changes every match in a row that has more than one, whatever the replacement's length (ZB-018: it corrupts the row, and a shorter replacement ends the app) | L1 | SearchBehaviors/sr012() | covered · verified 2026-10-14 · known bug ZB-018 |
| SR-013 | The search text is matched as typed, including `+ . ( ?` (ZB-019: it is used as a regular expression) | L1 | SearchBehaviors/sr013() | covered · verified 2026-10-14 · known bug ZB-019 |
| SR-014 | Matches are found at their real position, even when the text starts with spaces (ZB-020: positions come from the trimmed text, so highlights and Replace are off by the spaces) | L1 | SearchBehaviors/sr014() | covered · verified 2026-10-14 · known bug ZB-020 |
| SR-015 | Ending the search removes the match highlights from the rows on screen (ZB-026: they stay, and come back whenever the rows are reloaded, because ending the search doesn't clear the rows' match lists) | L2 | SearchEditorBehaviors/sr015() | covered · verified 2026-12-04 · known bug ZB-026 |
| SR-016 | In the find bar, each press of Replace changes one match and moves on to the next, until every match is replaced. Which match goes first depends on UIKit (it moves the current match when focus leaves the find field), so the order is not asserted | L3 | UIFlows/replaceOneByOne() | covered · verified 2026-10-14 |
| SR-017 | In the find bar, All replaces every match at once | L3 | UIFlows/replaceAllInFindBar() | covered · verified 2026-10-14 |

## TG: Tags (account level; the tags field in an outline is ED-29x)

The tests use the account's tag calls (`createTag`, `renameTag`, `deleteTag`, `forceDeleteTag`) and `TagDocuments` / `TagsDocuments`, which the sidebar uses.

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| TG-001 | Tag names are trimmed around every "/" part and empty parts are dropped ("  a / b/ " becomes "a/b") | L1 | TagBehaviors/tg001() | covered · verified 2026-10-14 |
| TG-002 | Creating a tag that already exists returns the existing one; tags are listed alphabetically ignoring case | L1 | TagBehaviors/tg002() | covered · verified 2026-10-14 |
| TG-003 | A tag with a "/" is nested under its parent; creating "a/b/c" also creates "a" and "a/b" | L1 | TagBehaviors/tg003() | covered · verified 2026-10-14 |
| TG-004 | A tag's document list includes documents with its sub-tags; selecting several tags shows only documents that have all of them | L1 | TagBehaviors/tg004() | covered · verified 2026-10-14 |
| TG-005 | Renaming a tag renames its sub-tags to match, and documents keep their tags under the new names; renaming to a name that exists fails with an error and changes nothing | L1 | TagBehaviors/tg005() | covered · verified 2026-10-14 |
| TG-006 | Renaming a nested tag to a different parent creates the new parent levels and removes the old ones if nothing else uses them | L1 | TagBehaviors/tg006() | covered · verified 2026-10-14 |
| TG-007 | Deleting a tag from a document leaves it in the sidebar while any other document uses it, and removes it (and unused parent levels) when none does; a parent level stays while a sub-tag exists | L1 | TagBehaviors/tg007() | covered · verified 2026-10-14 |
| TG-008 | Delete Tag in the sidebar removes the tag and its sub-tags from every document | L1 | TagBehaviors/tg008() | covered · verified 2026-10-14 |
| TG-009 | A document gets a tag only once; adding it again changes nothing | L1 | TagBehaviors/tg009() | covered · verified 2026-10-14 |
| TG-010 | An outline created with tags, and an import given tags (OPML, Markdown), starts with those tags. That the sidebar passes its selected tags is not tested | L1 | TagBehaviors/tg010() | covered · verified 2026-10-14 |
| TG-011 | The sidebar shows tags in a tree with the number of documents under each (a parent counts its sub-tags' documents once), updating as documents are tagged | L3 | UIFlows/sidebarTags() | covered · verified 2026-10-14 |
| TG-012 | Tag names are case-sensitive: "Work" and "work" are two tags **(?)** whether that is intended | L1 | TagBehaviors/tg012() | covered · verified 2026-10-14 |
| TG-013 | A tag name with nothing left after trimming doesn't become a tag, whether it is created (Shortcuts "Add Outline Tag") or a tag is renamed to it (the Rename dialog only blocks a totally empty field). ZB-022: it gives a tag with an empty name | L1 | TagBehaviors/tg013() | covered · verified 2026-12-08 · ZB-022 fixed 2026-12-08 |
| TG-014 | Delete Tag in the sidebar asks for confirmation first, and Cancel leaves the tag alone | L3 | UIFlows/deleteTagAsks() | covered · verified 2026-10-14 |

## LK: Links

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| LK-001 | Copy Row Link puts the current row's Zavala link (`zavala://…`) on the pasteboard; it is the first selected row when several are selected | L2 | LinkEditorBehaviors/lk001() | covered · verified 2026-10-14 |
| LK-002 | Copy Document Link puts the document's link on the pasteboard | L2 | LinkEditorBehaviors/lk002() | covered · verified 2026-10-14 |
| LK-003 | Opening a Zavala link to a document opens that document; for a row link, it also shows the row **(?)** | L3 | — blocked: a link click goes through macOS, which gives zavala:// links to the installed Zavala.app, not the test build (needs a seam) | uncovered |
| LK-004 | Edit Link on selected text (or the link under the cursor) opens a dialog with the link and text; saving sets the link on the text; removing the link leaves the text | L2 | LinkEditorBehaviors/lk004() | covered · verified 2026-10-14 |
| LK-005 | With "create links automatically" on, URLs and similar data typed or pasted in a row become links; with it off they stay plain text. Each outline has its own setting (Get Info) | L1 | LinkBehaviors/lk005() | covered · verified 2026-10-14 |
| LK-006 | With "change link titles" on, a link whose text is its URL is replaced by the page's title after a fetch; links with other text are left alone; with it off, nothing is fetched | L1 | LinkBehaviors/lk006() | covered · verified 2026-10-14 |
| LK-007 | Following a link to a Zavala document adds it to this outline's document links; removing the link (text deleted or link cleared) removes it, whether in a topic or a note | L1 | LinkBehaviors/lk007() | covered · verified 2026-10-14 |
| LK-008 | Get Info shows the outline's own settings; changing the numbering style, a link switch, and the owner name and pressing Done applies to that outline only, and a new outline still has the defaults (the L1 side, the model, is not covered) | L3 | UIFlows/getInfo() | covered · verified 2026-10-14 |
| LK-009 | A link inside a row survives indent, move, and duplicate; undo of the text edit restores the link **(?)** | L2 | LinkEditorBehaviors/lk009() | covered · verified 2026-10-14 |

## BL: Backlinks

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| BL-001 | When outline A links to outline B, B lists A as a backlink; removing the last link to B removes it | L1 | LinkBehaviors/bl001() | covered · verified 2026-10-14 |
| BL-002 | An outline's backlinks section appears below its rows when it has any, as one item, and disappears when it has none (this row said "under its tags" before; the section is last) | L2 | LinkEditorBehaviors/bl002() | covered · verified 2026-10-14 |
| BL-003 | Clicking a backlink opens the linking document | L2 / L3 | — blocked: same as LK-003 (the click opens a zavala:// link through macOS) | uncovered |
| BL-004 | Deleting an outline removes its backlinks from the outlines it linked to | L1 | LinkBehaviors/bl004() | covered · verified 2026-10-14 |
| BL-005 | Duplicating an outline links the copy to the same documents (and registers backlinks on them) | L1 | LinkBehaviors/bl005() | covered · verified 2026-10-14 |

## IM: Images in rows

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| IM-001 | Insert Image adds one image to the current row (topic or note) at the cursor; it appears in the text and stays there after reopening. The test starts where the system picker's result does (the text view replaces the selection with the picture); the picker itself is not tested | L2 | ImageEditorBehaviors/im001() | covered · verified 2026-10-14 |
| IM-002 | An image keeps its position in the text when text before it is edited | L2 | ImageEditorBehaviors/im002() | covered · verified 2026-10-14 |
| IM-003 | Deleting an image's attachment character removes the image | L2 | ImageEditorBehaviors/im003() | covered · verified 2026-10-14 |
| IM-004 | Undo/redo of inserting or deleting an image restores it at the same place (the test undoes through the editor's undo manager, where outline text changes are recorded, not through the Cmd-Z key press) | L2 | ImageEditorBehaviors/im004() | covered · verified 2026-10-14 |
| IM-005 | Duplicating, copying, or pasting a row carries its images to the new row | L1 | ImageBehaviors/im005() | covered · verified 2026-10-14 |
| IM-006 | Clicking an image opens it in its own viewer window on the Mac (a full-screen view on iPad) with a share button; closing the window returns to the outline as it was. The test pastes the image, since Insert Image asks for a file in a system dialog | L3 | UIFlows/imageViewer() | covered · verified 2026-10-14 |
| IM-007 | An imported OPML/Markdown with images attaches them to their rows | L1 | ImageBehaviors/im007() | covered · verified 2026-10-14 |
| IM-008 | A row's images in the topic and in the note are kept apart | L1 | ImageBehaviors/im008() | covered · verified 2026-10-14 |

## NM: Numbering

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| NM-001 | None shows no numbers. Simple numbers each row 1., 2., 3. among its siblings. Decimal prefixes the parent's number (1.2.1.). Legal numbers by level (NM-008) | L1 | NumberingBehaviors/nm001() | covered · verified 2026-10-14 |
| NM-002 | Numbers on screen follow the outline: moving, inserting, indenting, and deleting rows redraws the number beside every row that changed (the model side is NM-006; this is the reload of the rows on screen) | L2 | NumberingEditorBehaviors/nm002() | covered · verified 2026-12-04 |
| NM-003 | Each outline has its own numbering style, and changing it redraws the open outline's rows at once; another outline's style is left alone (a new outline starting from the Settings default is ST-009) | L2 | NumberingEditorBehaviors/nm003() | covered · verified 2026-12-04 |
| NM-004 | The style is carried in exports: Markdown List uses the row's sibling number when numbering is on, at every level (EX-001) | L1 | ExportMarkdownBehaviors/nm004() | covered · verified 2026-10-14 |
| NM-005 | The number beside a row is drawn in the Settings numbering font for the row's level, and follows a change to that setting | L2 | NumberingEditorBehaviors/nm005() | covered · verified 2026-12-04 |
| NM-006 | A row's number comes from its position, so moving, inserting, deleting, and indenting rows renumber them at once | L1 | NumberingBehaviors/nm006() | covered · verified 2026-10-14 |
| NM-007 | Numbers count every sibling, so rows hidden by Hide Completed leave gaps in the numbers shown (1., 3.) **(?)** whether the gaps are intended | L1 | NumberingBehaviors/nm007() | covered · verified 2026-10-14 |
| NM-008 | Legal uses a different form for each level: I., A., 1., a., (1), (a), (i), and "(??)" from level 8 | L1 | NumberingBehaviors/nm008() | covered · verified 2026-10-14 |
| NM-009 | Legal counts on past the first few: Roman numerals go IV., IX., XIV., XL.; letters go Z., AA., AB. | L1 | NumberingBehaviors/nm009() | covered · verified 2026-10-14 |

## ZM: Text zoom

Measured on the text drawn in open editors (title, numbering, topic, note); the tags and backlinks fonts are read from the app's font cache. Zoom In and Zoom Out are pressed as Cmd-> and Cmd-<.

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| ZM-001 | Zoom In and Zoom Out raise or lower every outline font by one point each time; Actual Size returns to 0 | L2 | ZoomEditorBehaviors/zm001() | covered · verified 2026-10-14 |
| ZM-002 | A zoomed font size never goes below 1 point. The zoom level itself keeps counting below that, so after zooming far out it takes as many Zoom Ins to see any change | L2 | ZoomEditorBehaviors/zm002() | covered · verified 2026-10-14 |
| ZM-003 | Zoom applies to the title, tags, numbering, topic, note, and backlinks fonts, in every open window | L2 | ZoomEditorBehaviors/zm003() | covered · verified 2026-10-14 |
| ZM-004 | The zoom level is saved in the settings store, and a new launch builds its fonts from it **(?)** (checked with a new font cache and the store; the app is not relaunched) | L2 | ZoomEditorBehaviors/zm004() | covered · verified 2026-10-14 |

## HS: History and navigation

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| HS-001 | Back and Forward are unavailable when their stacks are empty | L2 | HistoryBehaviors/hs001() | covered · verified 2026-10-14 |
| HS-002 | Opening another document from the list puts the previous one on the Back stack; Back returns to it and Forward goes to the one you left | L2 | HistoryBehaviors/hs002() | covered · verified 2026-10-14 |
| HS-003 | Opening a new document after going Back clears the Forward stack | L2 | HistoryBehaviors/hs003() | covered · verified 2026-10-14 |
| HS-004 | The Back stack keeps the 10 most recent entries | L2 | HistoryBehaviors/hs004() | covered · verified 2026-10-14 |
| HS-005 | Clicking the same document twice in a row doesn't add it twice to the Back stack | L2 | HistoryBehaviors/hs005() | covered · verified 2026-10-14 |
| HS-006 | Back/Forward is saved with the window and restored when the window is restored (the test hands the saved state to a new window; that macOS returns it at relaunch is not tested) | L2 | HistoryBehaviors/hs006() | covered · verified 2026-10-14 |
| HS-007 | The recently opened list (Open Recent, shortcut items) shows the last documents opened, most recent first, 4 as app shortcuts; documents that were deleted drop out | L2 | HistoryBehaviors/hs007() | covered · verified 2026-10-14 |

## OQ: Open Quickly

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| OQ-001 | On Mac, Open Quickly (Shift-Cmd-O) is a one-field sheet with inline completion: the typed text goes to the matching outline, and text that matches nothing opens nothing and leaves the dialog open. Locked outlines being left out is not tested | L3 | UIFlows/openQuicklyFilters() | covered · verified 2026-10-14 |
| OQ-002 | Return opens the matching outline and closes the dialog; Escape closes it with no change. (The Done and Cancel buttons are on iPad) | L3 | UIFlows/openQuicklyClose() | covered · verified 2026-10-14 |
| OQ-003 | Done is disabled until the typed text matches at least one result, and goes back to disabled when the text stops matching. Done belongs to the dialog shown off the Mac: the Mac sheet has no buttons (OQ-001) and the Mac window's Open button follows the selection instead (OQ-004). It's updated on the field's typing-stopped pause, not on each keystroke | L2 | OpenQuicklyBehaviors/oq003() | covered · verified 2026-10-15 |
| OQ-004 | On Mac, the dialog shows a collection list beside the documents, and remembers the last collection | L3 **(?)** | — blocked: the Mac shortcut opens the one-field sheet; the window with a collection list is only reached with no main window in the responder chain | uncovered |

## LC: Lock

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| LC-001 | Add Lock asks the device owner to authenticate, then locks the outline: it's shown as locked, and it leaves the lock session open, so the content is hidden only once the session closes (the row used to say "hidden until unlocked"; see quirks) | L2 | LockBehaviors/lc001() | covered · verified 2026-10-15 |
| LC-002 | Locking removes the outline from the Spotlight index; Remove Lock puts it back (encrypted storage itself is out of scope) | L2 | LockBehaviors/lc002() | covered · verified 2026-10-15 · was listed as L1; indexing lives in the app (`DocumentIndexer`), not VinOutlineKit |
| LC-003 | Opening a locked outline shows a locked screen in place of its content; the screen's Unlock button is what asks for authentication. After unlocking, the outline stays open until it's locked again | L2 | LockBehaviors/lc003() | covered · verified 2026-10-15 · the row said opening asks; opening only shows the screen |
| LC-004 | Lock Now re-locks the selected outlines whose lock session is open and leaves the others open (the menu name suggests all of them; see quirks); it's unavailable when no selected outline has an open session | L2 | LockBehaviors/lc004() | covered · verified 2026-10-14 |
| LC-005 | Outlines lock themselves after the app has been in the background for 8 minutes on Mac (3 on iPad) | L2 | LockBehaviors/lc005() | covered · verified 2026-10-15 · needed a clock seam (`LockSessionManager.now`), since a test would otherwise wait the real 8 minutes. The device-lock half of this sentence is now LC-010 |
| LC-006 | Add Lock is unavailable while the outline is shared, and Manage Sharing while it's locked. Share itself isn't gated on the lock: it's offered for a locked outline whenever the editor isn't showing the locked screen, as right after Add Lock (the row used to say Share is unavailable while locked; see quirks) | L2 | LockBehaviors/lc006() | covered · verified 2026-10-15 |
| LC-007 | Shortcuts and Siri actions refuse locked outlines and leave them out of results | L2 | LockBehaviors/lc007() | covered · verified 2026-10-14 · was listed as L1; the filtering is in the app's AppIntents, not VinOutlineKit |
| LC-008 | Remove Lock is offered only for a locked outline; in a separate editor window it also needs the lock session to be open, which the main window doesn't ask for (see quirks). The row used to say "only while the outline is unlocked", which is what the editor window does, not the main window | L2 | LockBehaviors/lc008() | covered · verified 2026-10-14 |
| LC-009 | Authentication cancelled or failed leaves the outline as it was and shows an error | L2 | LockBehaviors/lc009() | covered · verified 2026-10-15 |
| LC-010 | Every open lock session closes when the device locks (the app stops being able to read protected data) | L2 | LockBehaviors/lc010() | covered · verified 2026-10-14 |

## PR: Print

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| PR-001 | Print Doc prints the title, then rows with a note as headings (deeper rows in smaller type, the note under each) and rows without a note as list items | L1 | PrintBehaviors/pr001() | covered · verified 2026-12-04 |
| PR-002 | Print List prints the outline as an indented list that follows the outline's numbering style | L1 | PrintBehaviors/pr002() | covered · verified 2026-12-04 |
| PR-003 | Print Doc, Print List, and Print Screen are unavailable when no outline is open | L2 | OutputAvailabilityBehaviors/pr003() | covered · verified 2026-12-04 |
| PR-004 | Printing several selected documents prints each one in turn | L2 / L3 **(?)** | — blocked: the print panel is a system dialog | uncovered |

## EX: Export

Output only; the saved-file format is out of scope (SPEC). The exports tested here are the `Outline` methods the app and Shortcuts call.

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| EX-001 | Markdown List starts with `# Title`, then each row as a list item (`*`) nested with tabs, notes indented under the item. A note leaves two blank lines before the first child (odd but harmless in Markdown) | L1 | ExportMarkdownBehaviors/ex001() | covered · verified 2026-10-14 |
| EX-002 | Completed rows are exported as struck through (`~~text~~`) in Markdown | L1 | ExportMarkdownBehaviors/ex002() | covered · verified 2026-10-14 |
| EX-003 | Markdown Doc turns rows with a note into headings (deeper rows into deeper headings) and rows without a note into list items | L1 | ExportMarkdownBehaviors/ex003() | covered · verified 2026-10-14 |
| EX-004 | Bold, italic, code, and web links are exported with their Markdown syntax (`**bold**`, `_italic_`, `` `code` ``, `[text](url)`) | L1 | ExportFormatBehaviors/ex004() | covered · verified 2026-10-14 |
| EX-005 | HTML List and HTML Doc are the Markdown exports rendered as one HTML page, with the title in `<title>` and as the heading | L1 | ExportFormatBehaviors/ex005() | covered · verified 2026-10-14 |
| EX-006 | OPML export has the title, dates, owner fields, tags, each row as `<outline text=… _note=… _status="checked">` nested by level, plus Zavala's own settings (numbering, link and spelling switches) | L1 | ExportFormatBehaviors/ex006() | covered · verified 2026-10-14 |
| EX-007 | Special characters (&, <, >, quotes) in row text, notes, and the title are escaped in OPML; in HTML they are escaped in the page title and the rows (straight quotes become curly quotes). The page's heading doesn't escape the title: a title containing `<` or `>` loses text (ZB-017) | L1 | ExportFormatBehaviors/ex007() | covered · verified 2026-10-14 · known bug ZB-017 |
| EX-008 | PDF export (Doc and List) saves the same content as Print Doc / Print List **(?)** | L1 / L3 | — blocked: the PDF is saved through the system file dialog | uncovered |
| EX-009 | Exporting several documents saves one file per document, named after the document | L3 | — blocked: files are saved through the system file dialog | uncovered |
| EX-010 | Every Export command is unavailable for a locked outline that is showing its locked screen | L2 | OutputAvailabilityBehaviors/ex010() | covered · verified 2026-12-04 |
| EX-011 | An image is exported as a link to its PNG: `![](<id>.png)` in Markdown and `<img src>` in HTML, with the sidecar folder name (`<Title>_files/`) in front when the sidecar is used (the app always uses it) | L1 | ExportFormatBehaviors/ex011() | covered · verified 2026-10-14 |
| EX-012 | OPML import is the fixture loader; a round trip of export then import gives back the same rows, completion, and notes, including text with special characters | L1 | ExportFormatBehaviors/ex012() | covered · verified 2026-10-14 |
| EX-013 | With alternate links (a Shortcuts option), a link to another Zavala outline becomes a link to that outline's exported file name: `.md` for Markdown, `.html` for HTML, `.opml` for OPML. Without it the link stays a Zavala link | L1 | ExportFormatBehaviors/ex013() | covered · verified 2026-10-14 |
| EX-014 | The app writes each image as a PNG into the `<Title>_files` folder, beside the exported file, for every format | L2 / L3 **(?)** | — blocked: files are saved through the system file dialog | uncovered |

## SH: Share (not CloudKit)

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| SH-001 | Share offers the document as OPML, Markdown, or PDF **(?)** through the system share sheet, named after the document | L3 **(?)** | — blocked: the system share sheet | uncovered |
| SH-002 | Share is unavailable when no outline is open | L2 | OutputAvailabilityBehaviors/sh002() | covered · verified 2026-12-04 |
| SH-003 | Sharing several documents offers all of them at once | L3 **(?)** | — blocked: the system share sheet | uncovered |
| SH-004 | Sharing an image from the image viewer offers that image | L3 **(?)** | — blocked: the system share sheet | uncovered |

## Gaps and proposals (for your review)

- **Not in your P2 list, but found:** Get Info (per-outline settings, LK-008), Delete Completed Rows confirmation (ST-016), font settings (ST-012–014). I put them under the nearest area; tell me if you'd rather drop them.
- **Many of these are not worth covering** — for example ST-004/005 (scroll mode, animations), SH-*, PR-004 are UI plumbing. Proposed bar: cover L1 and L2 rows; leave rows marked L3, `(?)`, or in a UI dialog as inventory unless you promote them.
- **Likely bugs to look for while covering:** SR-009 (Replace may not be undoable), LK-009, NM-005, HS-006.
- **Proposed coverage tasks (not yet added to the plan):** 23 settings harness and ST rows; 24 search/replace; 25 tags; 26 links and backlinks; 27 images and numbering; 28 zoom, history, Open Quickly; 29 lock; 30 print and export; 31 P2 completion audit and checkpoint. I'll add them to `tasks/plan.md` after you review this inventory.

---

# P3 — Sync / CloudKit (inventory only)

Drafted 2026-10-10 (Task 22) from reading `VinOutlineKit/CloudKit/*`, the `*+CloudKit.swift` files, and the sync call sites in `Zavala/`. SPEC says P3 is inventory-first. Rows marked `covered` have a test; the rest are `uncovered`. Nothing here was run against iCloud; sentences come from the code. IDs are `SY-nnn`, stable like the others. Sentences about merge and zone handling are the ones most likely to change; they are marked **(rework)**.

Persistence format, record field names, and CloudKit record shape are out of scope (SPEC). Rows below say what the user sees, and mention records only where the behavior is about them.

## SY: Account and setup

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| SY-001 | The iCloud account is optional: the Accounts settings have an "enable iCloud" switch, and turning it on creates the iCloud account (a section in the sidebar) and syncs for the first time | L1 **(?)** | — | uncovered |
| SY-002 | Turning the iCloud switch off asks for confirmation ("remove iCloud account"); cancelling leaves it on, confirming removes the account and its documents from this device | L1 **(?)** | — | uncovered |
| SY-003 | The iCloud switch is disabled in developer builds | L1 **(?)** | — | uncovered |
| SY-004 | First-time setup creates the iCloud zone if it doesn't exist and subscribes to private and shared changes, so other devices' edits arrive by notification | L1 **(?)** | — | uncovered |
| SY-005 | A document created, imported, or duplicated in the iCloud account is queued for upload at once, with its rows | L1 | SyncSendBehaviors/sy005() | covered · verified 2026-12-04 |
| SY-006 | Removing the iCloud account removes everything it kept, so turning it on again starts from nothing: no queued updates and no change token (the call that clears the token does nothing, see the quirks: the token goes with the account's own file) | L1 | SyncSendBehaviors/sy006() | covered · verified 2026-12-04 |
| SY-007 | If the iCloud zone was written by an app with a different zone version, syncing stops with an "incompatible version" error instead of changing the data **(rework)** | L1 **(?)** | — | uncovered |

## SY: When a sync happens

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| SY-010 | Sync runs when the app becomes active, when it enters the background (it finishes before the app suspends), and on the Sync menu command | L1 **(?)** | — | uncovered |
| SY-011 | Edits are queued, then sent about 5 seconds after the last queued change (debounced), without the user asking | L1 **(?)** | — | uncovered |
| SY-012 | A remote-change notification sends pending changes first, then fetches only what the notification names (the private zone, a shared zone, or all changes) | L1 **(?)** | — | uncovered |
| SY-013 | With no network, a sync call returns without doing anything and queued edits wait; when the network comes back the next debounce tick sends them | L1 **(?)** | — | uncovered |
| SY-014 | A network failure never shows an error: the sync is retried on the next tick. Any other sync error shows an "iCloud Syncing Error" alert | L1 **(?)** | — | uncovered |
| SY-015 | While a sync runs, a spinner next to the iCloud account in the sidebar animates; it stops when the sync completes (including when it failed) | L1 **(?)** | — | uncovered |
| SY-016 | A sync that is already sending or fetching doesn't overlap another: the second waits its turn | L1 **(?)** | — | uncovered |

## SY: Sending local edits

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| SY-020 | A local change to an outline queues an update for just the pieces that changed: the title, tags, numbering and link settings queue the document; a row edit or a new row, that row and the document; a picture, its row and the picture; locking, the document and every row | L1 | SyncSendBehaviors/sy020() | covered · verified 2026-12-04 |
| SY-021 | A multi-row edit queues all its updates together (a batch), not one send per row | L1 **(?)** | — not observable: a batch is one call that writes the same requests to the same file as separate calls would; it needs a hook on `addRequests` | uncovered |
| SY-022 | Queued updates are kept on disk, so a device that is quit and started again still sends them | L1 | SyncSendBehaviors/sy022() | covered · verified 2026-12-04 |
| SY-023 | Several queued updates for the same row are sent as one save of the row as it is now | L1 | SyncSendBehaviors/sy023() | covered · verified 2026-12-04 |
| SY-024 | A queued update for a row, picture, or document that no longer exists is sent as a delete; a row's children and a document's rows and pictures aren't deleted one by one, since the server deletes them with their parent | L1 | SyncSendBehaviors/sy024() | covered · verified 2026-12-04 |
| SY-025 | A save is accepted only if the server's copy hasn't changed since this device last saw it; otherwise the device merges (see SY-040s) and sends again | L1 **(?)** | — | uncovered |
| SY-026 | If the send fails, all requests that were taken for it are put back in the queue; if it partly succeeds, only the unsent ones are | L1 | SyncSendBehaviors/sy026() | covered · verified 2026-12-07 |
| SY-027 | The text and notes of a locked outline's rows are encrypted in what is sent | L1 | SyncSendBehaviors/sy027() | covered · verified 2026-12-04 |
| SY-028 | Requests taken for a send stay on disk until the send finishes, so a device stopped mid-send sends them again; an edit made during a send is sent after it | L1 | SyncSendBehaviors/sy028() | covered · verified 2026-12-07 |

## SY: Receiving remote edits

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| SY-030 | A remote edit to a row's text, note, completion, position, or parent changes that row here (that the open editor then redraws it is SY-060) | L1 | SyncReceiveBehaviors/sy030() | covered · verified 2026-12-04 |
| SY-031 | A row added elsewhere appears under the parent it names, at the place its order value gives | L1 | SyncReceiveBehaviors/sy031() | covered · verified 2026-12-04 |
| SY-032 | A row deleted elsewhere disappears here, and its children go with it, even if their own deletions haven't arrived | L1 | SyncReceiveBehaviors/sy032() | covered · verified 2026-12-04 |
| SY-033 | A picture added, moved, or deleted elsewhere shows up on the right row | L1 | SyncReceiveBehaviors/sy033() | covered · verified 2026-12-04 |
| SY-034 | A remote change to the title, numbering style, link settings, lock state, or tags updates the document; tags removed there are deleted from the account if nothing else uses them (backlinks are not tested) | L1 | SyncReceiveBehaviors/sy034() | covered · verified 2026-12-04 |
| SY-035 | A document created elsewhere appears in the account, and one deleted elsewhere is removed from it | L1 | SyncReceiveBehaviors/sy035() | covered · verified 2026-12-04 |
| SY-036 | A remote record that matches the one this device already holds (same change tag) is ignored | L1 **(?)** | — blocked: only a server gives a record a change tag, and a test can't forge one (CKRecord reserves the key) | uncovered |
| SY-037 | A remote change to a row with a pending local update is ignored until that update has been sent; other rows take the change at once, and the ignored change is taken once the queue is empty | L1 | SyncReceiveBehaviors/sy037() | covered · verified 2026-12-04 |
| SY-038 | A document changed by sync posts a "changed by sync" notification, once for a delivery; a record that changes nothing posts none | L1 | SyncReceiveBehaviors/sy038() | covered · verified 2026-12-04 |
| SY-039 | If the remote zone is deleted by the user in iCloud settings, the device removes its documents for that zone and shows an error; if the zone is simply missing, it removes the documents without an error | L1 **(?)** | — blocked: the zone-deleted handling lives in the manager (needs the container seam) | uncovered |
| SY-060 | A remote edit, new row, or deleted row shows in the open editor at once | L2 | SyncEditorBehaviors/sy060() | covered · verified 2026-12-04 |

## SY: Merging concurrent edits **(rework)**

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| SY-040 | When two devices change different fields of the same record, both changes survive | L1 | SyncMergeBehaviors/sy040() | covered · verified 2026-12-04 |
| SY-041 | When both devices changed the same field, this device's value is kept; a field only the server changed, or one this device cleared while the server changed it, takes the server's | L1 | SyncMergeBehaviors/sy041() | covered · verified 2026-12-04 |
| SY-042 | A row's text and its note are merged character by character, not replaced whole (ZB-028: when this device inserted several characters, or deleted some, and the server edited later in the text, the merged text is scrambled) | L1 | SyncMergeBehaviors/sy042() | covered · verified 2026-12-04 · known bug ZB-028 |
| SY-043 | Rows inserted at the same place on two devices both appear between their neighbours, and both devices end up with the same order (ZB-029: they don't always) | L1 | SyncMergeBehaviors/sy043() | covered · verified 2026-12-04 · known bug ZB-029 |
| SY-044 | A document from the older row-order-list format is given fractional order values the first time it arrives, keeping its order and nesting, and every migrated row is queued to be sent back | L1 | SyncMergeBehaviors/sy044() | covered · verified 2026-12-04 |
| SY-045 | The lock state merges like other fields; if the encryption key isn't on this device yet, the rows wait for it (2 seconds between tries) and are read once it arrives (giving up after 5 tries is not tested) | L1 | SyncMergeBehaviors/sy045() | covered · verified 2026-12-04 |
| SY-046 | Text typed into a row that had none is merged with the server's text, not replaced by it, even when typed over several saves | L1 | SyncMergeBehaviors/sy046() | covered · verified 2026-12-07 |

## SY: Sharing

| ID | Behavior | Layer | Test | Status |
|---|---|---|---|---|
| SY-050 | Share is unavailable when sync isn't available (no iCloud account, or the iCloud account is off) | L1 **(?)** | — | uncovered |
| SY-051 | Choosing Share on a document in the iCloud account creates (or reuses) a share named after the document, shows the system sharing sheet, and syncs afterwards | L1 **(?)** | — | uncovered |
| SY-052 | Stopping sharing from the sheet triggers a sync | L1 **(?)** | — | uncovered |
| SY-053 | Opening a share link accepts the share, fetches the shared zone, and opens the shared document | L1 **(?)** | — | uncovered |
| SY-054 | Shared documents sit in the same iCloud list as the user's own documents, in their owner's zone; edits sync both ways through the shared database | L1 **(?)** | — | uncovered |
| SY-055 | If a document knows it's shared but lost the share record locally, the share record is fetched again the next time the account loads | L1 **(?)** | — | uncovered |
| SY-056 | The owner sees changes to the share (participants, stop sharing) because share records arriving or being deleted update the document | L1 **(?)** | — | uncovered |

## Notes on sync coverage

- SY-001–003, SY-015, SY-050–052 are user-facing and would survive any sync backend; the rest describe CloudKit mechanics.
- Rows that really send or fetch need a fake `CKDatabase`/`CKContainer` (or a seam around `VCKZone`), which doesn't exist. The covered rows build a `CloudKitManager` with no container through `CloudKitManager.containerProvider`, so nothing is sent.

---

# Command map

Every editing command and its behaviors, as the Task 6 cross-check. A command without an ID is unaccounted for.

| Command / key | Behaviors |
|---|---|
| Tab / Shift-Tab, Move Right/Left (Ctrl-Cmd-→/←) · MoveRowRightCommand, MoveRowLeftCommand | ED-010–022, ED-237 |
| Return · CreateRowAfterCommand, CreateRowBeforeCommand, SplitRowCommand | ED-030–036, ED-043, ED-050–051 |
| Shift-Return (insertRow) · CreateRowBeforeCommand | ED-037 |
| Shift-Option-Return (split) | ED-053 |
| Ctrl-Return Add Row Below, menu Add Row Above | ED-038 |
| Cmd-} Add Row Inside · CreateRowInsideCommand | ED-039, ED-041 |
| Cmd-{ Add Row Outside · CreateRowOutsideCommand | ED-040 |
| Delete (topic) · JoinRowCommand, DeleteRowCommand | ED-054–057, ED-059, ED-070–071 |
| Shift-Cmd-Delete Delete Rows · DeleteRowCommand | ED-072–074, ED-076 |
| Cmd-D Delete Completed Rows | ED-075 |
| Ctrl-Cmd-↑/↓ · MoveRowUpCommand, MoveRowDownCommand | ED-090–095 |
| Cmd-0 / Cmd-9 · CollapseCommand, ExpandCommand | ED-110–111, ED-116–117 |
| Opt-Cmd-0/9, Ctrl-Cmd-0/9 · CollapseAllCommand, ExpandAllCommand | ED-112–113 |
| Ctrl-Opt-Cmd-0 Collapse Parent Row | ED-114 |
| Disclosure triangle | ED-115 |
| Cmd-Return · CompleteCommand, UncompleteCommand | ED-130–135 |
| Hide Completed (filter), Turn Filter On (Shift-Cmd-H) | ED-135–137, ED-156 |
| Ctrl-- · CreateNoteCommand | ED-150–151 |
| Ctrl-Shift-- · DeleteNoteCommand; Delete in empty note | ED-152–153 |
| Option-Return, Option-Tab | ED-154–155 |
| Hide Notes (filter) | ED-156 |
| Copy, Cut · CutRowCommand; Paste · PasteRowCommand | ED-170–173, ED-175 |
| Ctrl-Cmd-R · DuplicateRowCommand | ED-174–175 |
| Drag/drop · LocalDropRowCommand, RemoteDropRowCommand | ED-190–195 |
| Opt-Cmd-G · GroupRowsCommand | ED-210–211, ED-214 |
| Opt-Cmd-S · SortRowsCommand | ED-212–214 |
| ↑ ↓, Ctrl-P, Ctrl-N | ED-230–235 |
| Esc (toggle mode) | ED-236 |
| Opt-Cmd-→/← Focus In/Out | ED-238–239, ED-043 |
| Typing · TextChangedCommand | ED-022, ED-042, ED-252 |
| Undo/Redo | every edit test, ED-250–252 |
| Cmd-B, Cmd-I, Ctrl-Opt-Cmd-C, Ctrl-Opt-Cmd-H | ED-270–276 |
| Title row, tags field | ED-233, ED-290–296 |
| CreateTagCommand, DeleteTagCommand, ReplaceSearchResultCommand | P2 (tags, search/replace) |

---

# Known Zavala bugs

Places where Zavala behaves wrongly. The test asserts the correct behavior and wraps the wrong part in `withKnownIssue("ZB-nnn …")`, so the suite stays green. When the bug is fixed, that test fails with "Known issue was not recorded". Then remove the `withKnownIssue` and mark the bug fixed here.

| ID | Bug | Behaviors | Status |
|---|---|---|---|
| ZB-001 | Undo doesn't reverse automatic completion changes made by indent: undo moves the row back but the new parent keeps its changed completion. (Outdent's undo does reverse it, ED-021.) | ED-019, ED-020 | fixed upstream: #333 closed 2026-10-13/14, 10010d22 (the test now asserts the correct behavior and passes on Mac, 2026-10-14) |
| ZB-002 | Return in an empty last child outdents it only if the row never had text. Once text was typed and deleted, Return creates another empty row above instead, because the outdent check (`Outline.shouldMoveLeftOnReturn`) requires no topic at all rather than an empty one. | ED-035 | fixed upstream: #334 closed 2026-10-13/14, 73fee85d (the test now asserts the correct behavior and passes on Mac, 2026-10-14) |
| ZB-003 | Delete at the start of a row that has children doesn't join it (correct), but Zavala still records a join, so the next Undo inserts that row a second time. The editor checks only that the row above is a sibling; the "no children" check is in `Outline.joinRows`, after `JoinRowCommand` has registered its undo. | ED-056 | fixed upstream: #329 closed 2026-10-13/14, 3f5bd6a6 (the test now asserts the correct behavior and passes on Mac, 2026-10-14) |
| ZB-004 | Joining rows (Delete at the start of a row) drops the lower row's note; only its text is kept. Undo brings the note back. `Outline.joinRows` updates the upper row's topic and deletes the lower row without carrying its note over. | ED-059 | fixed upstream: #330 closed 2026-10-13/14, 25475eef (the test now asserts the correct behavior and passes on Mac, 2026-10-14) |
| ZB-005 | Undo of deleting a collapsed row puts its hidden descendants at the top of the outline, flattened, and leaves the row without children. `DeleteRowCommand` remembers each deleted row's place by the visible row above it, and hidden rows have none, so undo inserts them at the top. | ED-076 | fixed upstream: #331 closed 2026-10-13/14, fdd66fb9 (the test now asserts the correct behavior and passes on Mac, 2026-10-14) |
| ZB-006 | Undo of a delete changes the completion of the restored rows' parents: putting back a completed child marks its parent complete, and putting back an incomplete child marks a completed parent incomplete. Undo doesn't restore the earlier completion (same family as ZB-001). | ED-075 | fixed upstream: #335 closed 2026-10-13/14, 65d1494b (the test now asserts the correct behavior and passes on Mac, 2026-10-14) |
| ZB-007 | After deleting several rows in row-selection mode, the selection lands at a different place from run to run. `DeleteRowCommand` keeps the rows in a `Set`, so "the first deleted row" is whichever comes out first. Intermittent: the test marks it `isIntermittent`. | ED-074 | fixed upstream: #337 closed 2026-10-13/14, 4e87448f, regression test only (the test now asserts the correct behavior and passes on Mac, 2026-10-14) |
| ZB-008 | Collapse All in Outline, or Option-clicking a disclosure triangle, while the cursor is in a row it hides leaves nothing focused: the cursor is gone. Plain Collapse moves the cursor to the end of the collapsed row (`EditorViewController.collapse(rows:)`); `collapseAll(containers:)` has no such step. | ED-117 | fixed upstream: #338 closed 2026-10-13/14, 55dbddda (the test now asserts the correct behavior and passes on Mac, 2026-10-14) |
| ZB-009 | Undo of Complete marks every row it was given incomplete, including rows that were already complete. `CompleteCommand.undo` calls `uncomplete(rows:)` on all of them instead of only those it changed. | ED-134 | fixed upstream: #332 closed 2026-10-13/14, 3093dec7 (the test now asserts the correct behavior and passes on Mac, 2026-10-14) |
| ZB-010 | Redo of Duplicate Rows puts the copies after the first duplicated row instead of the last. `DuplicateRowCommand.perform` re-inserts with `afterRow: rows.sortedByDisplayOrder().first`, while the first run (`Outline.duplicateRows`) inserts after the last. | ED-174 | fixed upstream: #339 closed 2026-10-13/14, 79a644ab (the test now asserts the correct behavior and passes on Mac, 2026-10-14) |
| ZB-011 | Undo of Cut puts a row back at the end of its level when the row shown above it was another row's child. `CutRowCommand` remembers the visible row above, not that row's ancestor among the cut row's siblings (`DeleteRowCommand` uses `ancestorSibling` for this). | ED-171 | fixed upstream: #340 closed 2026-10-13/14, fdd66fb9 (the test now asserts the correct behavior and passes on Mac, 2026-10-14) |
| ZB-012 | Typing in a row and then pressing Tab or Return doesn't give the typing its own undo step. After Tab, one Undo reverts the indent and the typing together. After Return, Undo removes the new row and keeps the typing, but the typing is never undone: the next Undo reverts the edit before it, so undo runs out of order. Happens with or without a pause before the key. Found with real keystrokes (L3, `SmokeFlows`). The L2 test for ED-252 used to hide it by saving the typing as its own undo step first (`commitTyping()`), which real typing never does; it now types without saving and shows it too. | ED-252 | fixed upstream: #341 closed 2026-10-13/14, 7d787d2f (the test now asserts the correct behavior and passes on Mac, 2026-10-14) |
| ZB-013 | A rows file that can't be read (garbage, or cut short as after a crash) is not reported: the outline loads empty and the user is told nothing. The next save then replaces the damaged file, so nothing is kept that could be recovered. `Outline.loadRowFileData` only logs a decode failure and returns. A locked outline hits the same path when its key can't be fetched: a save then writes an empty, unencrypted outline over the encrypted file. | PS-040, PS-041, PS-032 | fixed upstream: #347, 2026-12-07 (the tests now assert the correct behavior and pass on Mac, 2026-12-07) |
| ZB-014 | After a save fails (for example the write is refused), the edit is never written. `ManagedResourceFile.saveIfNecessary` clears its changed flag before it saves, and a write error is only logged, so a later save or closing the outline finds nothing to write. (The code is in the VinUtility package, not in this repo.) | PS-042, PS-043 | fixed upstream: #346, VinUtility 57232f9 and f244454, 2026-12-07 (the tests now assert the correct behavior and pass on Mac, 2026-12-07) |
| ZB-015 | On a fresh install the saved fonts already differ from the built-in defaults, so Restore Defaults is enabled with nothing to restore. The first-launch colour upgrade (`addSecondaryColorFields`) sets the numbering colour to primary, because `OutlineFontField.isSecondary` doesn't list `rowNumbering`, while the built-in default is secondary. | ST-012 | fixed: #352, 2026-12-07 (`isSecondary` now lists `rowNumbering`; the test now asserts the correct behavior) |
| ZB-016 | Two font fields share a display order: `rowNumbering(n+1)` and `rowNote(n)` both sort as `n*10+5`. `sortedFields` sorts a dictionary's keys, so their order in the Fonts list isn't fixed. | ST-013 | open |
| ZB-017 | The title is written into the Markdown and HTML exports without escaping, so a title containing `<` or `>` is read as a tag: `Fish & <Chips>` gives `<h1>Fish &amp; <Chips></h1>` and the page shows only "Fish &". Row text is escaped, and so is the HTML `<title>`. | EX-007 | open |
| ZB-018 | Replace All replaces by match positions taken before any edit, so a second match in the same row is replaced at its old position. A longer replacement corrupts the row (`apple and apple` with `banana` gives `banana andbananae`); a shorter one raises an out-of-range exception that ends the app. Rows with one match each are fine. | SR-012 | open |
| ZB-019 | The search text is used as a regular expression: `1+1` finds nothing, `a.c` also finds `abc`, `c++` finds every `c`. | SR-013 | open |
| ZB-020 | Matches are found in the row's text with its leading spaces and newlines trimmed (`makeSearchable`), but the positions are used on the untrimmed text, so highlights and Replace are off by the leading spaces. | SR-014 | open |
| ZB-021 | Without Ignore Case, the rows are searched with accents removed but the query keeps its accents, so searching `café` finds nothing, not even a row that contains `café`. | SR-010 | open |
| ZB-022 | A tag name that is empty after trimming (a space, or just a slash) isn't rejected: `createTag(name:)` makes a tag with an empty name, and `renameTag` renames a tag to it (its sub-tags would become `/child`). The Rename dialog only blocks a totally empty field, and Shortcuts' Add Outline Tag has no check. | TG-013 | fixed: #357, 2026-12-08 (`createTag(name:)` returns nil and `renameTag` throws for such a name; the Rename dialogs check the normalized name; the test now asserts the correct behavior) |
| ZB-025 | Find, Find and Replace, Find Next, Find Previous, and Use Selection for Find stay available while a locked outline shows its locked screen: `EditorViewController.canPerformAction` gates them only on `outline == nil`, not on `isShowingLockedView`. A search then runs over the rows behind the locked screen, so the find bar's match count reveals whether locked text contains a word. | SR-011 | open |
| ZB-026 | The match highlights stay on screen after the search ends. `Outline.endSearching()` never calls `clearSearchResults()` (only the next `search` does), so each row keeps its match list, and the highlight layout fragment draws any text carrying the search attributes whether or not a search is active; a reload of the rows draws them again. | SR-015 | open |
| ZB-027 | Scrolling to a search result ignores "Disable animations": `scrollSearchResultIntoView` and the cursor scrolls in `EditorViewController` pass `animated: true` instead of `!AppDefaults.shared.disableEditorAnimations`, which the title and tag-field scrolls use. | ST-025 | open |
| ZB-028 | The three-way text merge puts a remote insertion in the wrong place when this device's edit inserted several characters or deleted some. `buildClientOffsetChanges` builds its table in the client text's own offsets, but `computeClientOffset` looks it up with offsets from the server's diff, so a longer insertion that spans the lookup offset is under-counted, and a deletion with no earlier insert is clamped to zero. The code is in the VinCloudKit package. | SY-042 | open |
| ZB-029 | Rows whose order values are equal are put in the order they come out of `rowIndex.values`, a dictionary, so two devices can show the same two rows in different orders (`rebuildRowsHierarchy`, then `rebalanceIfDuplicateOrders` writes that order back and queues it for sending). Two devices that insert at the same place both choose the same order value. | SY-043 | open |
| ZB-030 | `CloudKitManager.updateSharedDatabaseChangeToken(nil)` does nothing (its `guard let token` returns for nil), so `accountDidDelete` doesn't clear the shared-database change token as it looks meant to. Harmless today: the token goes with the account's own file and folder. | SY-006 | open (very low severity) |
| ZB-031 | Deleting the local or the iCloud account leaves the file presenters of its account file and of its open outlines' files registered with the system (`deleteLocalAccount()` and `deleteCloudKitAccount()` never suspend them). Showed up as about three leaked presenters per test, enough on the iPad simulator to stop PS-050..052 being told their file changed. | PS-060 | fixed in this series (the "Release file presenters when an account is deleted" commit; PS-060, 2026-12-05) |
| ZB-032 | A row's text or note that was empty (nil) before this device's edit lost to the server's on a conflict, and a second edit before a sync overwrote the remembered ancestor. `Row.topicData`/`noteData` used a nil ancestor to mean "not captured yet", so an empty-text ancestor looked uncaptured: the merge saw no local change and took the server's text, and the next edit captured its intermediate text as the ancestor. Fixed with `hasAncestorTopicData`/`hasAncestorNoteData`. The same nil sentinel is still used for `Row.parentID` and several optional `Outline` and `Image` fields. | SY-046 | fixed in this series (2026-12-07) |

---

# Observed Zavala quirks

Current behaviors that look unintended. They're recorded so a maintainer can decide on purpose whether to keep them. These aren't tested unless promoted to a numbered behavior.

- Undo is inconsistent about text typed just before an edit: indent's undo restores the earlier text (ED-022), create-row's doesn't (ED-042). With real keys, typing gets no undo step of its own (ZB-012), so this shows every time.
- Outdent collects the rows below the outdented row (`siblingsToMove` in `Outline.moveRowsLeft`) but never uses them; those rows stay under the old parent (ED-015).
- Forward Delete at the end of a row joins the next visible row onto it, without the sibling check that Delete uses (`EditorViewController.pressesBegan`). Not in the inventory yet: the harness can't send hardware key presses.
- Pasting copied rows while editing a row's text inserts them as Markdown text in that row ("Alpha * Bravo / * B1") instead of as rows: the text view handles Paste before the editor does. Checked with a throwaway test, not covered by one.
- Pasting text into a row adds a space on each side of it (the system's smart paste, ED-173).
- `CloudKitManager.updateSharedDatabaseChangeToken(nil)` does nothing: the guard at its top returns for a nil token, so `accountDidDelete` doesn't clear the shared-database change token as it looks meant to (SY-006). Harmless today, because the token is kept in the `Account`, whose file and folder are deleted with the account, so a re-enabled account starts with none.
- When something else replaces an outline's file while the outline has unsaved edits, the incoming change is ignored and the user's version ends up on disk over it, so the other writer's change is lost without a message (PS-051). This is last-writer-wins and may be intended. Zavala's own files live in the app group container (`Accounts/local`), shared with its extensions, and sync goes through CloudKit, so which real writers can hit this is a question for the maintainer; the test replaces the file under file coordination as any other process would. A partly written incoming file is ignored, but it stays on disk until the next edit, so quitting right then leaves an unreadable file (see ZB-013).
- Lock Now acts on the outlines selected in the documents list, not on every outline whose lock session is open (`MainCoordinator.lockNow` passes `selectedOutlines`), although the menu name reads as "lock everything now". The automatic paths (device lock, background timeout) do lock all of them (LC-004, LC-010).
- Share is validated on the editor alone (`!isOutlineFunctionsUnavailable`, which is only "no outline, or the locked screen is up"), not on the lock, so an outline that was just locked is still offered for sharing — Add Lock leaves the session open — although Add Lock refuses an outline that is already shared. The share sheet does leave the CloudKit share out for a locked outline (`DocumentsActivityItemsConfiguration`), so the sharing itself is stopped at the content, but the plain-text item provider is still registered. That half needs a CloudKit account, so it isn't covered at L2 (LC-006).
- Add Lock opens the outline's lock session as soon as it locks it, so the outline it just locked stays readable until something closes the session (Lock Now, the device locking, the background timeout). Locking an outline doesn't hide it then and there (LC-001).
- The main window and a separate editor window disagree about Remove Lock: `MainSplitViewController` offers it for any locked outline, `EditorContainerViewController` only while the lock session is open. Both then ask for authentication, so nothing unsafe follows from it (LC-008).
- OPML import ignores `<expansionState>`: it's applied before the rows exist (`Account.importOPML`), so every imported row opens expanded.

