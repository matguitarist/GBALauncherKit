# GBALauncherKit

What my Game Boy Advance launchers share, so each new one starts thin. Each launcher brings its games,
their recipes and patches; the kit does the rest:

- **Game**: a game as plain data: its one accepted ROM (size, SHA-1, header code), its port, save file
  name, release names, RetroAchievements hash and its own sound switches.
- **ROMCheck**: the player's ROM from a .gba, .zip or .7z, read where it is; never copied.
- **BuildRecipe, BuildTools, GameBuilder**: building a gbarecomp port on the player's Mac from sources
  pinned to commits, with CMake, Ninja, SDL2 and FreeType fetched or built under the launcher's data
  folder (SHA-256 checked), never Homebrew. `BuildRecipe.gbarecompSources` is the tested gbarecomp.
- **Shared patches**: controller buttons from input.ini, ShaderKit's Metal effects, and the sprite
  colour fix for gbarecomp's PPU.
- **ProfileBuilder, ProfileFiles, SaveBackup, SaveImport**: profiles with their saves.
- **GameSettings, Controls, EffectSettings**: the game's own config.ini, keybinds.ini and input.ini.
- **GameLaunch, GameReport, GameArt**: starting the game, a problem report, and the player's own art.

Used by [Metroid Advance Launcher Plus](https://github.com/matguitarist/MetroidAdvanceLauncherPlus).

## Rules it keeps

- Never copies, ships, uploads or downloads a ROM, a BIOS, or code generated from a ROM. A zipped ROM
  is unpacked into a private temporary folder (mode 700) and deleted after use.
- The game links only macOS's libraries and the SDL2 beside it.

## Tests

`swift test`. The fixtures are two games' public data (names, hashes), never a ROM.

## License

MIT. The game ports and gbarecomp it builds keep their own licenses (gbarecomp: PolyForm Noncommercial 1.0.0).
