import Foundation
import ProcessKit
import LogKit
import Testing
@testable import GBALauncherKit

/// S-007. A made-up game folder with the files the game leaves after a run.
@Suite struct GameReportTests {
    static func tempFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: "GameReportTests-\(UUID())", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    @Test func aFailureIsAnExitCodeOrANewCrashFile() {
        #expect(!GameReport.isFailure(status: 0, stoppedByUser: false, crashFilesBefore: [], after: []))
        #expect(GameReport.isFailure(status: 6, stoppedByUser: false, crashFilesBefore: [], after: []))
        #expect(GameReport.isFailure(status: 0, stoppedByUser: false, crashFilesBefore: ["crash_report_1.json"],
                                     after: ["crash_report_1.json", "crash_report_2.json"]))
        #expect(!GameReport.isFailure(status: 0, stoppedByUser: false, crashFilesBefore: ["crash_report_1.json"], after: ["crash_report_1.json"]),
                "an old crash file isn't this run's")
        #expect(!GameReport.isFailure(status: 15, stoppedByUser: true, crashFilesBefore: [], after: ["crash_report_2.json"]),
                "Stop is never a failure")
    }

    @Test func crashFilesAreFound() throws {
        let game = try Self.tempFolder()
        defer { try? FileManager.default.removeItem(at: game) }
        for name in ["crash_report_20261119.json", "crash_minidump_1.dmp", "config.ini", "crash_report.txt"] {
            try Data().write(to: game.appending(path: name))
        }
        #expect(GameReport.crashFiles(in: game) == ["crash_report_20261119.json", "crash_minidump_1.dmp"])
    }

    @Test func theReportHoldsTheDiagnosticsAndNeverTheROM() throws {
        let game = try Self.tempFolder()
        defer { try? FileManager.default.removeItem(at: game) }
        try FileManager.default.createDirectory(at: game.appending(path: "diagnostics"), withIntermediateDirectories: true)
        let names = ["diagnostics/last_run.json", "recomp_coverage_AMTE.json", "recomp_master_misses_AMTE.toml.frag", "crash_report_1.json",
                     "config.ini", "Metroid Fusion (USA).gba", "diagnostics/rom.gba"]
        for name in names { try Data("x".utf8).write(to: game.appending(path: name)) }
        let session = game.appending(path: "session.log")
        try Data("host_window: open display=0\n".utf8).write(to: session)

        let files = GameReport.files(game: game, sessionLog: session, pid: 1).map(\.lastPathComponent)
        #expect(files == ["session.log", "last_run.json", "crash_report_1.json", "recomp_coverage_AMTE.json"])

        let out = game.appending(path: "out", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let zip = try GameReport.makeZip(files: GameReport.files(game: game, sessionLog: session, pid: 1), about: "Metroid Advance Launcher Plus 0.1.0", in: out, port: Game.fusion.port)
        #expect(zip.lastPathComponent.hasPrefix("MetroidFusionRecomp report"))
        let inZip = try Shell.runSync("/usr/bin/zipinfo", ["-1", zip.path]).check().lines
        #expect(inZip.contains("about.txt") && inZip.contains("recomp_coverage_AMTE.json") && inZip.count == 5)
        #expect(!inZip.contains { $0.hasSuffix(".gba") })
        #expect(throws: GameReport.Failure.nothingToReport) { try GameReport.makeZip(files: [], about: "", in: out, port: Game.fusion.port) }
    }

    /// A ROM handed straight to the zip, not through `files`, still stays out of the report.
    @Test func theZipLeavesOutARomItIsGiven() async throws {
        let game = try Self.tempFolder()
        defer { try? FileManager.default.removeItem(at: game) }
        let log = game.appending(path: "session.log"), rom = game.appending(path: "Game.GBA"), zipped = game.appending(path: "rom.7z")
        for url in [log, rom, zipped] { try Data("x".utf8).write(to: url) }
        let sync = try GameReport.makeZip(files: [log, rom, zipped], about: "about", in: game, port: "Port")
        #expect(try Shell.runSync("/usr/bin/zipinfo", ["-1", sync.path]).check().lines.sorted() == ["about.txt", "session.log"])
        let async = try await GameReport.zipReport(files: [log, rom], about: "about", in: game, port: "Port")
        #expect(try Shell.runSync("/usr/bin/zipinfo", ["-1", async.path]).check().lines.sorted() == ["about.txt", "session.log"])
        #expect(throws: GameReport.Failure.nothingToReport) { try GameReport.makeZip(files: [rom], about: "", in: game, port: "Port") }
    }

    @MainActor @Test func theReportIsZippedWithoutHoldingTheMainActor() async throws {
        let game = try Self.tempFolder()
        defer { try? FileManager.default.removeItem(at: game) }
        let log = game.appending(path: "session.log")
        try Data("[host +0.1s] hello\n".utf8).write(to: log)
        let zip = try await GameReport.zipReport(files: [log], about: "about", in: game, port: Game.fusion.port)
        #expect(try Shell.runSync("/usr/bin/zipinfo", ["-1", zip.path]).check().lines.sorted() == ["about.txt", "session.log"])
        await #expect(throws: GameReport.Failure.nothingToReport) { try await GameReport.zipReport(files: [], about: "", in: game, port: "x") }
    }

    @Test func aTimeThatIsntOneIsLeftOut() {
        for tag in ["+infs", "+nans", "+1e300s", "+-5s", "+1e9s"] {
            let line = GameReport.parseLine("[host \(tag)] renderer initialized")
            #expect(line?.time == nil, "\(tag)")
            #expect(line?.message == "renderer initialized")
        }
        #expect(GameReport.parseLine("[host +999999999.5s] x")?.time == "277777:46:39")
    }

    @Test func theGamesLinesAreRead() {
        let host = GameReport.parseLine("[host +0.083s] renderer initialized: sdl")
        #expect(host == ParsedLine(time: "00:00:00", level: .info, source: "host", message: "renderer initialized: sdl"))
        #expect(GameReport.parseLine("[host +812.410s] fatal: x")?.time == "00:13:32")
        let document = GameReport.parser.parse("[sm] session\n[host +61.5s] a\n[mods] b\n\n")
        #expect(document.entries.map(\.time) == ["00:00:00", "00:01:01", "00:01:01"])
        #expect(GameReport.parseLine("[mods] intro skip: 1/1 hooks")?.source == "mods")
        #expect(GameReport.parseLine("[Launcher] ROM unreadable: '/x.sfc'")?.level == .error)
        #expect(GameReport.parseLine("[Launcher] Warning: continuing anyway")?.level == .warning)
        #expect(GameReport.parseLine("SM renderer: native=0")?.source == "")
        #expect(GameReport.parseLine("   ") == nil)
    }
}
