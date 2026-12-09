# Fix log

## 2026-12-09 A reinstall that failed lost the profile and its saves

Symptom: reinstalling a game over a profile on a nearly full disk ended with "copyFailed" and no profile at all, saves included.
Cause: `ProfileBuilder.install` removed the old profile first, then moved the staging folder in; when the move failed nothing was left.
Fix: `install` swaps the staging folder in with `FileManager.replaceItemAt`, which keeps the old folder until the new one is in place.
Rule: never delete the thing you are replacing before the replacement is in place; swap it in one step (replaceItemAt) and let a failure leave the old one.

