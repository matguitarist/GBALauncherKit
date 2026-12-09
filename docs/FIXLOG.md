# Fix log

## 2026-12-09 A zipped .agb or .bin ROM was "not a ROM"

Symptom: a ROM accepted as a plain .agb or .bin was refused with `zipWithoutROM` once zipped or put in a .7z.
Cause: `ROMCheck.check` looked for members ending in ".gba" only, while plain files used `romExtensions`.
Fix: archives use the same `romExtensions` through `ROMCheck.romMembers`; a .gba beside a .bin is still the one ROM.
Rule: one list of accepted extensions, used by every path that recognizes the same thing (plain file and archive).

## 2026-12-09 Cleaning up leftover ROMs could delete a folder named "rom-…"

Symptom: at launch, `GameLaunch.removeLeftoverROMs` deleted anything in its root whose name began with "rom-",
such as a "rom-hacks" folder.
Cause: the leftover test was `hasPrefix("rom-")`.
Fix: `prepareROM` and `removeLeftoverROMs` run on LauncherKit's `TemporaryROM` (`ROMFile` is its typealias), which
removes only folders named "rom-" and a UUID.
Rule: a cleanup that deletes by name matches the exact name its writer gives, in a folder only it uses.

## 2026-12-09 A ROM handed to the report zip went in

Symptom: `GameReport.makeZip` and `zipReport` zipped every file they were given, a .gba or .7z included, when a
launcher passed its own list rather than `GameReport.files`.
Cause: only `files(game:sessionLog:pid:)` left out ROMs; the zip itself trusted its caller.
Fix: `GameReport` now runs on LauncherKit's `ProblemReport`, whose zip leaves out ROMs, archives and generated
code itself (and names two files with the same name apart); `parseLine` and `GameLogParser` are LauncherKit's
`GameLog`.
Rule: a rule like "never a ROM" lives in the last step that writes, not only in the step that usually feeds it.

## 2026-12-09 Making a problem report froze the window

Symptom: the beach ball while "Report a Problem" zipped a large session log and coverage files.
Cause: `GameReport.makeZip` waits for /usr/bin/zip with `Shell.runSync`, and the apps call it from the main actor.
Fix: `GameReport.zipReport` (new, `@concurrent` async) runs zip with `Shell.run` off the caller's actor; `makeZip` stays for code that isn't async. A same-named async overload was tried: it stops async callers of `makeZip` without `await` from compiling, so the new one has its own name.
Rule: anything that waits on a process or the disk is async and off the main actor; adding an async version next to a sync one needs a new name, or it breaks the async callers of the old one.

## 2026-12-09 A 128 KiB flash save was refused on import

Symptom: importing a game's flash save said "wrongSize(131072)" unless the app remembered to pass `size:`.
Cause: `SaveImport.read(_:size:)` defaults to 32 KiB of SRAM while each `Game` knows its own `saveSize`.
Fix: `SaveImport.read(_:for:)` takes the game and checks its `saveSize`; the old one stays.
Rule: a value the data already carries (a game's save size) is read from the data, never defaulted to the common case.

## 2026-12-09 A recipe with no sources crashed on its title

Symptom: reading `BuildRecipe.title` of a recipe with an empty `sources` stopped the app with "Index out of range".
Cause: `title` fell back to `sources[0]`.
Fix: `titleSource` (new) is nil when there are no sources; `title` gives a placeholder named after the port then.
Rule: never subscript a collection that data can leave empty; use `first` and say what happens when it is nil.

## 2026-12-09 Clean-up left the ROM's generated code behind

Symptom: after a build, code generated from the ROM stayed in the build cache for a recipe whose generated folder isn't "generated/", and a title's own files under "generated/" were deleted.
Cause: `GameBuilder.cleanUp` removed a hard-coded `source/generated` while `generate` writes to `recipe.generatedFolder`.
Fix: `cleanUp` removes `recipe.generatedFolder`, the folder `generate` wrote.
Rule: the code that removes a folder takes its path from the same place as the code that writes it; never repeat a path as a literal.

## 2026-12-09 A replaced .gba ran without being checked

Symptom: after the player swapped the checked .gba for another file of the same name, the game started with it; only zipped ROMs said "changed".
Cause: `GameLaunch.prepareROM` re-hashed a ROM read out of an archive but passed a plain file on as it was.
Fix: `prepareROM` reads a plain .gba too and throws `.changed` when its SHA-1 differs from the checked one.
Rule: a check that guards a path holds for every kind of input; when one branch skips it (the "easy" plain-file case), the guarantee is gone.

## 2026-12-09 Cancelling a build while it downloaded its tools didn't stop it

Symptom: pressing Cancel while CMake or Ninja downloaded let the download run on, then the build failed with "fetch" or "damagedTool" instead of stopping.
Cause: `BuildTools.prepare` never passed its cancel flag to `tool(_:in:log:)`; DownloadKit stops only on its task's cancellation and tar ran without the flag. In `GameBuilder`, a tool's failure was reported before checking whether the player had cancelled.
Fix: `tool` takes `cancel`, checks it before downloading, stops the download through `BuildTools.cancellable` (the flag cancels the download's task) and passes it to tar. `checkout`, `smokeTest`, `run` and `libraries` throw `CancellationError` when the flag is set, whatever the tool printed.
Rule: every step that takes time gets the cancel, and a step that ends after a cancel reports the cancel, never a failure; bridge a cancel flag to task cancellation for APIs that only know tasks.

## 2026-12-09 A game log line with a strange time crashed the log viewer

Symptom: opening the game's log crashed the app with "Double value cannot be converted to Int because it is either infinite or NaN" when a line read "[host +infs]".
Cause: `GameReport.parseLine` took any text `Double(_:)` accepts ("inf", "nan", "1e300") as the time, and `elapsed` turned it into an `Int`, which traps.
Fix: `parseLine` keeps a time only when it is finite, 0 or more and under 1e9 seconds; any other line has no time of its own.
Rule: check a parsed number is finite and in range before `Int(_:)` or any other trapping conversion; text from a log or a file is never trusted to be sane.

## 2026-12-09 A reinstall that failed lost the profile and its saves

Symptom: reinstalling a game over a profile on a nearly full disk ended with "copyFailed" and no profile at all, saves included.
Cause: `ProfileBuilder.install` removed the old profile first, then moved the staging folder in; when the move failed nothing was left.
Fix: `install` swaps the staging folder in with `FileManager.replaceItemAt`, which keeps the old folder until the new one is in place.
Rule: never delete the thing you are replacing before the replacement is in place; swap it in one step (replaceItemAt) and let a failure leave the old one.

