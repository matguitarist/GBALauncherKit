import Foundation

/// One game a launcher builds and plays: a native port made with gbarecomp, played from one exact ROM.
/// Each launcher declares its games (`extension Game { static let … }`) and lists them where the kit
/// asks, as in `ROMCheck.check(_:games:)`. Two games are the same game when their `rawValue` is.
public struct Game: Hashable, Codable, Sendable, Identifiable {
    /// The id kept in profiles and folder names: "fusion", "minishCap".
    public var rawValue: String
    /// The game's name as the app shows it.
    public var name: String
    /// The supported ROM, as the welcome page names it: "Metroid Fusion (USA)".
    public var romName: String
    /// The cartridge header's game code. The first three letters are the game; the fourth the region.
    public var gameCode: String
    /// The ROM's size in bytes.
    public var size: Int
    /// The SHA-1 of the one accepted ROM, in lowercase hex.
    public var sha1: String
    /// How retroachievements.org knows the ROM: the MD5 of the whole file.
    public var retroAchievementsHash: String
    /// The file name the game and the build expect for a ROM unpacked from an archive.
    public var fileName: String
    /// The battery save inside a profile's `game/saves/`, as the port names it.
    public var saveFileName: String
    /// The native port's name, its repository's and its executable's.
    public var port: String
    /// The names front-ends and No-Intro give the supported ROM, used to find the player's art and saves.
    public var releaseNames: [String]
    /// The battery save's size in bytes, as the port and emulators write it: 32 KiB of SRAM for the
    /// Metroids, 8 KiB of EEPROM for The Minish Cap.
    public var saveSize: Int
    /// The game's own on/off sound options, written to config.ini and passed as variables.
    public var soundSwitches: [GameSwitch]

    public var id: String { rawValue }

    public init(rawValue: String, name: String, romName: String, gameCode: String, size: Int, sha1: String,
                retroAchievementsHash: String, fileName: String, saveFileName: String, port: String,
                releaseNames: [String], saveSize: Int = 32_768, soundSwitches: [GameSwitch] = []) {
        self.rawValue = rawValue
        self.name = name
        self.romName = romName
        self.gameCode = gameCode
        self.size = size
        self.sha1 = sha1.lowercased()
        self.retroAchievementsHash = retroAchievementsHash.lowercased()
        self.fileName = fileName
        self.saveFileName = saveFileName
        self.port = port
        self.releaseNames = releaseNames
        self.saveSize = saveSize
        self.soundSwitches = soundSwitches
    }

    public static func == (a: Game, b: Game) -> Bool { a.rawValue == b.rawValue }
    public func hash(into hasher: inout Hasher) { hasher.combine(rawValue) }

    /// The game a cartridge header's code belongs to, in any region.
    public static func with(gameCode code: String, in games: [Game]) -> Game? {
        games.first { $0.gameCode.count >= 3 && code.count == 4 && code.hasPrefix($0.gameCode.prefix(3)) }
    }

    /// True for a file of the right size and hash. The hash is compared without regard to case.
    public func matches(size: Int, sha1 hash: String) -> Bool {
        size == self.size && hash.lowercased() == sha1
    }
}

/// A game's own on/off option that a launcher's patch adds: kept in config.ini's [Launcher] as `key`
/// (1 or 0) and passed to the game as the variable `variable`=1 when on.
public struct GameSwitch: Hashable, Codable, Sendable {
    public var key: String
    public var variable: String

    public init(key: String, variable: String) {
        self.key = key
        self.variable = variable
    }
}
