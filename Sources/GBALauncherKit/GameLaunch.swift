import Foundation
import ControllerKit
import LauncherKit

/// How a launcher starts its gbarecomp port (S-005).
public enum GameLaunch {
    /// Straight into the game with the player's ROM and the profile's save, skipping the game's own
    /// launcher. `--bios-hle` runs gbarecomp's BIOS stand-in, so no BIOS file is needed (research [V]).
    public static func arguments(rom: URL, save: URL, extra: [String] = []) -> [String] {
        ["--rom", rom.path, "--bios-hle", "--save", save.path, "--no-launcher"] + extra
    }

    /// Has the game see only `controller`, the one in use. The game plays with SDL's first controller, and SDL
    /// numbers them in no set order, so with two connected it could take the other one. Empty without a
    /// controller, or one whose hardware macOS doesn't list; two of the same model both stay.
    public static func controllerEnvironment(_ controller: ConnectedController?) -> [String: String] {
        guard let hardware = controller?.hardware else { return [:] }
        return ControllerHardware.sdlEnvironment(only: [hardware])
    }

    /// The game reads only a plain .gba on disk. A plain file is passed where it is. One in a .zip or
    /// .7z is unpacked into a private folder under `root` (mode 700) for this run only; `discard`
    /// deletes it when the game quits. The owner's rule: never a lasting copy (CLAUDE.md).
    /// LauncherKit's `TemporaryROM`; `temporaryFolder` is its `folder`.
    public typealias ROMFile = TemporaryROM

    public enum ROMProblem: Error, Equatable, Sendable {
        /// The ROM isn't where it was (moved, renamed, disk unplugged).
        case missing
        /// It's there but no longer the checked ROM.
        case changed
        /// The temporary copy couldn't be written.
        case unwritable
    }

    /// Prepares the ROM for one run, or for a build. `rom.sha1` is the hash it had when it was checked; a ROM
    /// that no longer has it, plain or in an archive, throws `.changed`. `root` must be a folder only for these
    /// copies (such as "<data>/RunROM"): `removeLeftoverROMs` cleans it.
    public static func prepareROM(_ rom: ROMCheck.ROM, root: URL) async throws(ROMProblem) -> ROMFile {
        let expectedHash = rom.sha1.lowercased()
        let fm = FileManager.default
        guard fm.fileExists(atPath: rom.url.path) else { throw .missing }
        if rom.kind == .file {
            // Checked again like one in an archive: the file may have been replaced since.
            let task: Task<Result<ROMFile, ROMProblem>, Never> = Task.detached(priority: .userInitiated) {
                guard let bytes = try? Data(contentsOf: rom.url, options: .mappedIfSafe) else { return .failure(.missing) }
                guard ROMCheck.sha1(bytes) == expectedHash else { return .failure(.changed) }
                return .success(.inPlace(rom.url))
            }
            return try await task.value.get()
        }
        guard let bytes = try? await ROMCheck.read(rom.member, in: rom.url, kind: rom.kind) else { throw .missing }
        guard ROMCheck.sha1(bytes) == expectedHash else { throw .changed }

        do {
            return try TemporaryROM.write(bytes, name: rom.game.fileName, root: root)
        } catch {
            throw .unwritable
        }
    }

    /// Removes temporary ROM folders a crash or a forced quit left behind. Called at launch. Only the folders
    /// `prepareROM` makes ("rom-" and a UUID) go: a "rom-hacks" folder stays.
    public static func removeLeftoverROMs(in root: URL) {
        TemporaryROM.removeLeftovers(in: root)
    }
}

extension TemporaryROM {
    /// The private folder holding the temporary copy, nil when the ROM is passed in place: GameLaunch.ROMFile's name
    /// for `folder`.
    public var temporaryFolder: URL? { folder }
}
