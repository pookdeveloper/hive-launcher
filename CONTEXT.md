# Hive Launcher

A keyboard app switcher for macOS where every app lives at a fixed place in a grid, so the user can reach it from spatial memory instead of scanning a list.

## Layout

**Hive**:
The whole arrangement of slots the user navigates: two blocks of slots separated by the aisle.
_Avoid_: Grid, panel, bee panel

**Slot**:
A fixed position in the hive that can hold one app, whether or not it currently does.
_Avoid_: Box, cell, tile

**Hole**:
A slot switched off by the user: it keeps its place in the hive but cannot hold an app and is skipped when moving.
_Avoid_: Disabled box, gap

**Aisle**:
The central column between the two blocks of slots. It holds home and one aisle slot per other row.
_Avoid_: Spine, gap, middle column

**Aisle slot**:
A slot in the aisle, above or below home. Aisle slots are holes until the user switches them on.
_Avoid_: Aisle stop, middle box

**Home**:
The reference point the user navigates from, drawn as the red dot in the aisle.
_Avoid_: Red dot, start, origin

## Navigation

**Cursor**:
Where the selection currently is: home, an aisle slot or a slot.
_Avoid_: Selection, highlight, focus

**Wall**:
An edge of the hive (or a run of holes ending at an edge) that the cursor cannot move past; moves into it leave the cursor where it is.
_Avoid_: Border, limit, bump

**Shortcut**:
The key combination that opens the hive; its modifiers stay held while the user navigates and releasing them opens the app under the cursor.
_Avoid_: Hotkey, trigger

**Blind mode**:
Navigating the hive with no panel on screen, relying only on the user's memory of where each app lives.
_Avoid_: Hidden mode, no-modal mode
