import Foundation
import ProcessKit
import Testing
@testable import GBALauncherKit

/// S-001, S-040. Made-up ROMs stand in for the real one: the bytes are never in the repo.
/// Set FUSION_ROM_PATH or ZERO_MISSION_ROM_PATH to the player's own ROM (a .gba, .zip or .7z) to check it too.
@Suite struct ROMCheckTests {
    /// An 8 MB GBA ROM with a valid header: a title, a game code, the fixed byte and the complement check.
    static func fakeROM(title: String = "METROID4USA", code: String = "AMTE", size: Int = 8_388_608, fill: UInt8 = 0) -> Data {
        var data = Data(repeating: fill, count: size)
        data.replaceSubrange(0xA0..<0xAC, with: Array((title + String(repeating: "\0", count: 12)).utf8.prefix(12)))
        data.replaceSubrange(0xAC..<0xB0, with: Array(code.utf8.prefix(4)))
        data[0xB2] = 0x96
        var sum = 0
        for i in 0xA0...0xBC { sum &-= Int(data[i]) }
        data[0xBD] = UInt8(truncatingIfNeeded: sum &- 0x19)
        return data
    }

    static func expect(_ data: Data, toFailWith problem: ROMCheck.Problem, sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(throws: problem, sourceLocation: sourceLocation) { try ROMCheck.identify(data, games: Game.allCases) }
    }

    @Test func eachGamesROMIsAcceptedAsThatGame() throws {
        let fusion = Self.fakeROM()
        let found = try ROMCheck.identify(fusion, games: Game.allCases, supported: [.fusion: ROMCheck.sha1(fusion)])
        #expect(found.game == .fusion && found.sha1 == ROMCheck.sha1(fusion))
        let zero = Self.fakeROM(title: "ZEROMISSIONE", code: "BMXE")
        #expect(try ROMCheck.identify(zero, games: Game.allCases, supported: [.zeroMission: ROMCheck.sha1(zero)]).game == .zeroMission)
    }

    @Test func theGamesAreKnownByTheirCodeInAnyRegion() {
        #expect(Game.with(gameCode: "AMTE", in: Game.allCases) == .fusion && Game.with(gameCode: "AMTJ", in: Game.allCases) == .fusion)
        #expect(Game.with(gameCode: "BMXE", in: Game.allCases) == .zeroMission && Game.with(gameCode: "BMXP", in: Game.allCases) == .zeroMission)
        #expect(Game.with(gameCode: "AZLE", in: Game.allCases) == nil && Game.with(gameCode: "AMT", in: Game.allCases) == nil)
    }

    @Test func sha1IsLowercaseHex() {
        #expect(ROMCheck.sha1(Data("abc".utf8)) == "a9993e364706816aba3e25717850c26c9cd0d89d")
    }

    @Test func eachWrongFileGetsItsReason() {
        Self.expect(Self.fakeROM(fill: 1), toFailWith: .patched(.fusion))
        Self.expect(Self.fakeROM(size: 16 * 1024 * 1024), toFailWith: .patched(.fusion))  // an expanded hack
        Self.expect(Self.fakeROM(code: "AMTP"), toFailWith: .otherVersion(.fusion))
        Self.expect(Self.fakeROM(code: "AMTJ"), toFailWith: .otherVersion(.fusion))
        Self.expect(Self.fakeROM(title: "ZEROMISSIONE", code: "BMXE", fill: 1), toFailWith: .patched(.zeroMission))
        Self.expect(Self.fakeROM(title: "ZEROMISSIONP", code: "BMXP"), toFailWith: .otherVersion(.zeroMission))
        Self.expect(Self.fakeROM(title: "ZELDA", code: "AZLE"), toFailWith: .otherGame("ZELDA"))
        Self.expect(Data(repeating: 0, count: 8_388_608), toFailWith: .notROM)
        Self.expect(Data("not a rom".utf8), toFailWith: .wrongSize)
        Self.expect(Data(repeating: 0, count: 32 * 1024 * 1024 + 1), toFailWith: .wrongSize)
    }

    static func tempFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: "ROMCheckTests-\(UUID())", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    @Test func otherFileTypesAreRefused() async throws {
        let folder = try Self.tempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let text = folder.appending(path: "notes.txt")
        try Data("x".utf8).write(to: text)
        await #expect(throws: ROMCheck.Problem.notROM) { try await ROMCheck.check(text, games: Game.allCases) }
    }

    @Test func aZipIsReadWithoutUnpacking() async throws {
        let folder = try Self.tempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let rom = folder.appending(path: "Metroid Fusion (USA).gba")
        try Self.fakeROM(fill: 2).write(to: rom)
        let zip = folder.appending(path: "Fusion.zip")
        _ = try Shell.runSync("/usr/bin/zip", ["-q", "-j", zip.path, rom.path]).check()
        try FileManager.default.removeItem(at: rom)
        // A made-up ROM is Metroid Fusion (USA) by its header but not by its bytes.
        await #expect(throws: ROMCheck.Problem.patched(.fusion)) { try await ROMCheck.check(zip, games: Game.allCases) }
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == ["Fusion.zip"])

        let empty = folder.appending(path: "Empty.zip")
        let other = folder.appending(path: "readme.txt")
        try Data("x".utf8).write(to: other)
        _ = try Shell.runSync("/usr/bin/zip", ["-q", "-j", empty.path, other.path]).check()
        await #expect(throws: ROMCheck.Problem.zipWithoutROM) { try await ROMCheck.check(empty, games: Game.allCases) }
    }

    /// A .agb or .bin is accepted in a .zip as it is on its own; beside a .gba, the .gba is the ROM.
    @Test func aZipHoldsAnyOfTheROMExtensions() async throws {
        let folder = try Self.tempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        func zip(_ name: String, _ members: [String: Data]) throws -> URL {
            let inside = folder.appending(path: "\(name)-files", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: inside, withIntermediateDirectories: true)
            for (member, data) in members { try data.write(to: inside.appending(path: member)) }
            let zip = folder.appending(path: "\(name).zip")
            _ = try Shell.runSync("/usr/bin/zip", ["-q", "-j", zip.path] + members.keys.sorted().map { inside.appending(path: $0).path }).check()
            return zip
        }
        let rom = Self.fakeROM(fill: 2)
        for ext in ["agb", "bin", "GBA"] {
            let archive = try zip(ext, ["Metroid Fusion (USA).\(ext)": rom])
            await #expect(throws: ROMCheck.Problem.patched(.fusion), "\(ext)") { try await ROMCheck.check(archive, games: Game.allCases) }
        }
        let withExtra = try zip("extra", ["Metroid Fusion (USA).gba": rom, "bios.bin": Data("x".utf8)])
        await #expect(throws: ROMCheck.Problem.patched(.fusion)) { try await ROMCheck.check(withExtra, games: Game.allCases) }
        let two = try zip("two", ["a.gba": rom, "b.gba": rom])
        await #expect(throws: ROMCheck.Problem.zipWithSeveralROMs) { try await ROMCheck.check(two, games: Game.allCases) }
    }

    @Test(arguments: [(Game.fusion, "FUSION_ROM_PATH"), (Game.zeroMission, "ZERO_MISSION_ROM_PATH")])
    func thePlayersROM(game: Game, variable: String) async throws {
        guard let path = ProcessInfo.processInfo.environment[variable] else { return }
        let rom = try await ROMCheck.check(URL(fileURLWithPath: path), games: Game.allCases)
        #expect(rom.game == game && rom.sha1 == game.sha1)
    }
}
