import Foundation

/// A battery save from another emulator, brought into a profile. Saves of the game's own size
/// (`Game.saveSize`) are written as-is by mGBA, RetroArch and the ports alike, so the file is used unchanged.
public enum SaveImport {
    /// The usual size: 32 KiB of SRAM.
    public static let size = 32_768

    public enum Problem: Error, Equatable, Sendable {
        case unreadable
        /// Not the game's save size, with the size it has.
        case wrongSize(Int)
    }

    /// Optional 16-byte RTC footer appended by mGBA/VBA-M to flash/SRAM saves.
    public static let rtcTrailerBytes = 16

    /// The save's bytes, when it's `size` bytes (or `size + 16` when `trimmingRTCTrailer` is true).
    /// Prefer `read(_:for:)`, which takes the game's own size.
    public static func read(_ url: URL, size: Int = SaveImport.size, trimmingRTCTrailer: Bool = false) throws(Problem) -> Data {
        guard let data = try? Data(contentsOf: url) else { throw .unreadable }
        if data.count == size { return data }
        if trimmingRTCTrailer, data.count == size + rtcTrailerBytes {
            return data.prefix(size)
        }
        throw .wrongSize(data.count)
    }

    /// The save's bytes, when it's `game`'s save size (`Game.saveSize`: 32 KiB of SRAM, 64 or 128 KiB of flash…).
    public static func read(_ url: URL, for game: Game, trimmingRTCTrailer: Bool = false) throws(Problem) -> Data {
        try read(url, size: game.saveSize, trimmingRTCTrailer: trimmingRTCTrailer)
    }

    /// Writes the save over the profile's, atomically. Back the old one up first (SaveBackup).
    public static func install(_ data: Data, as saveFile: URL) throws {
        try FileManager.default.createDirectory(at: saveFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: saveFile, options: .atomic)
    }

    /// Where the player's emulators keep a save for this game: next to the ROM, then the usual save
    /// folders. Only files that exist and are the game's save size, newest first.
    public static func candidates(for game: Game, rom: URL?, home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [URL] {
        var folders: [URL] = []
        if let rom { folders.append(rom.deletingLastPathComponent()) }
        folders += [
            "Emulation/Saves/gba",
            "ES-DE/saves/gba",
            "Library/Application Support/RetroArch/saves",
            "Library/Application Support/RetroArch/saves/mGBA",
            "Library/Application Support/OpenEmu/mGBA/Battery Saves",
        ].map { home.appending(path: $0, directoryHint: .isDirectory) }
        let names = GameArt.names(for: game, romFile: rom?.lastPathComponent)
        let fm = FileManager.default
        var found: [(url: URL, modified: Date)] = []
        var seen = Set<URL>()
        for folder in folders {
            for name in names {
                for ext in ["srm", "sav"] {
                    let file = folder.appending(path: "\(name).\(ext)")
                    guard !seen.contains(file),
                          let attrs = try? fm.attributesOfItem(atPath: file.path),
                          let size = (attrs[.size] as? NSNumber)?.intValue,
                          size == game.saveSize else { continue }
                    seen.insert(file)
                    let modified = (attrs[.modificationDate] as? Date) ?? .distantPast
                    found.append((file, modified))
                }
            }
        }
        return found.sorted { $0.modified > $1.modified }.map(\.url)
    }
}
