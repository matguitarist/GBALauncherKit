# Fix log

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

