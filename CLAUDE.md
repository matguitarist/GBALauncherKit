# GBALauncherKit

A Swift package with what my Game Boy Advance launchers share. Extracted from Metroid Advance Launcher
Plus (~/Developer/MetroidAdvanceLauncherPlus) on 2026-12-03, for the Minish Cap and Mega Man Zero launchers.

- `Game` is data, not an enum: each launcher declares `extension Game { static let … }` and passes its
  list where the kit asks (`ROMCheck.check(_:games:)`). Equality is by `rawValue`.
- Nothing here names a particular game. Game-specific patches, recipes and credits stay in the launcher.
- A change to a patch's text changes what players build: launchers bump their recipe version for it.
- Test: `swift test`. Any app using it then runs its own build, tests, self-test and snapshots.
- Never a ROM, BIOS or ROM-generated code in this repo or its tests.
- Keep the public API additive: a new name or overload, never a changed signature (an async twin of a sync
  function gets its own name, as `GameReport.zipReport` next to `makeZip`).
- A cancel (`Shell.CancelFlag` or the task) is reported as `CancellationError`, never as a step's failure.
- Bugs fixed and their rules: `docs/FIXLOG.md`, newest first.
