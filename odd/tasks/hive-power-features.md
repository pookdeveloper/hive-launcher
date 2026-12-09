Objective: the eight proposed power features for HiveLauncher.
Branch: feat/power-features · Delivery: ask-on-risk (local commits only) · Runner: `swift test` (GridCore logic), `./build.sh` (app)

## Specs

- S1 "Saltar directo con números o letras: cada caja tiene una tecla, así que ⌥+tecla abre esa app sin moverse con flechas (combina tu idea con la de rcmd)."
  Assumption: keys are only active while the hive is open (⌥ held), so ⌥+letter keeps typing special characters elsewhere. Keys are assigned per slot from a right-click menu.
- S2 "Ciclar entre ventanas de la app: si la app ya está delante, pulsar otra vez cambia de ventana."
  Assumption: needs Accessibility permission, requested only the first time it is used.
- S3 "Indicador de app abierta: el puntito actual se puede ampliar con el número de ventanas o un aviso de notificaciones."
  Assumption: window count from the window list (no permission); notification badge read from the Dock (Accessibility).
- S4 "Exportar e importar la configuración en JSON, para llevarla a otro Mac o compartirla."
- S5 "Varios grids (trabajo, ocio…), cambiando con ⌥⇥⇥ o según el monitor o el escritorio activo."
  Assumption: ⌥⇥ again already means "back to the red dot", so switching grids uses ⌥Space while open. Per-display grids supported; per-desktop (Space) is not, macOS has no public API for it.
- S6 "Cajas que no son apps: una URL, una carpeta, un script o un atajo de Shortcuts."
- S7 "Navegación con el ratón o el trackpad, con hover y clic, además de las flechas."
- S8 "Grupos en una caja: una caja abre un mini grid, por ejemplo "Navegadores", y entras con →."
  Assumption: → on a group slot enters it; ← from the first item leaves it.

## Tasks

- T0 pending work (free red dot, drag, crop, default app) — inline — done — cbcee90
- T1 S1 jump keys — inline — built, unit-tested logic, manual UI check pending — b11424e/99a0499
- T2 S2 cycle windows — inline — built, unit-tested logic, manual UI check pending — b11424e/99a0499
- T3 S3 window count + notification badge — inline — built, unit-tested logic, manual UI check pending — b11424e/99a0499
- T4 S4 JSON export/import — inline — built, unit-tested logic, manual UI check pending — b11424e/99a0499
- T5 S5 multiple grids — inline — built, unit-tested logic, manual UI check pending — b11424e/99a0499
- T6 S6 non-app items — inline — built, unit-tested logic, manual UI check pending — b11424e/99a0499
- T7 S7 mouse navigation — inline — built, unit-tested logic, manual UI check pending — b11424e/99a0499
- T8 S8 groups — inline — built, unit-tested logic, manual UI check pending — b11424e/99a0499

## Log

- L1 (2026-12-09) "antes crea un post para publicar mi app [...] Luego implementa esto: [the eight features above]"
- L2 Route: all inline, one writer (no parallel-unit reason: every task touches Switcher/AppStore). Risk: T2/T3 add an Accessibility permission request (item 2).
- L3 Evidence: 48 tests pass (`swift test`); `./build.sh` builds; legacy settings migrated to `hiveConfig` (4x6 grid, home (5,3), 7 items) after a defaults backup. Not verified by hand: mouse hover/click in the non-key panel, window cycling, Dock badges (need Accessibility), ⌥Space, jump keys.
