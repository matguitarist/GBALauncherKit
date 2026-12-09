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
- Built on LauncherKit (re-exported): `IniFile`, `TemporaryROM` (behind `GameLaunch.ROMFile`), `ProblemReport` and
  `GameLog` (behind `GameReport`) live there. Fix them there, never copy them back; GBA keeps its names as thin
  wrappers and typealiases so launchers build unchanged.
- A change that needs a new LauncherKit: tag LauncherKit first, then raise `from:` here. Until then build with
  `swift package edit LauncherKit --path ~/Developer/LauncherKit` (README); never commit `.swiftpm/` or `Packages/`.
- Live tests: `GBA_LIVE=1` (or the old `FUSION_LIVE=1`).
- Bugs fixed and their rules: `docs/FIXLOG.md`, newest first.
