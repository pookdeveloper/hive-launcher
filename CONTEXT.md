# Hive Launcher

A keyboard app switcher for macOS where every app lives at a fixed place in a grid, so the user can reach it from spatial memory instead of scanning a list.

## Layout

**Hive**:
The whole arrangement of slots the user navigates: one grid of slots.
_Avoid_: Grid, panel, bee panel

**Slot**:
A fixed position in the hive that can hold one app, whether or not it currently does.
_Avoid_: Box, cell, tile

**Item**:
What a slot opens: an app, a website, a folder, a script, a shortcut or a group.
_Avoid_: Entry, target

**Group**:
An item holding a row of other items. The cursor enters it with → and leaves it with ← from its first item.
_Avoid_: Folder, stack

**Grid**:
One named hive (layout, items, jump keys), optionally bound to a display. The user keeps several and switches between them.
_Avoid_: Profile, page

**Jump key**:
A letter or digit given to a slot; pressing it while the hive is open opens that slot at once.
_Avoid_: Hotkey, shortcut

**Hole**:
A slot switched off by the user: it keeps its place in the hive but cannot hold an app and is skipped when moving.
_Avoid_: Disabled box, gap

**Home**:
The reference point the user navigates from, drawn as the red dot anywhere on the hive: where four slot corners meet, between two neighbouring slots, on an outer edge, or on top of a slot. It takes no room, so slots sit right above, below or beside it.

**Default app**:
The app in the slot under the red dot. When home sits on a slot, going home means going to that slot.
_Avoid_: Favourite, pinned app
_Avoid_: Red dot, start, origin

## Navigation

**Cursor**:
Where the selection currently is: home or a slot.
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
