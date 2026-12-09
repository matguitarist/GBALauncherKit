import Foundation
import ProcessKit
import Testing
@testable import GBALauncherKit

struct GameBuilderTests {
    @Test func ninjaProgressIsRead() {
        #expect(GameBuilder.ninjaProgress("[12/138] Building CXX object x.o") ?? (0, 0) == (12, 138))
        #expect(GameBuilder.ninjaProgress("[0/0] nothing") == nil)
        #expect(GameBuilder.ninjaProgress("-- Configuring done") == nil)
    }

    @Test func gameIsTheSameByItsID() {
        var renamed = Game.fusion
        renamed.name = "Another name"
        #expect(renamed == .fusion && Set([renamed, .fusion]).count == 1)
        #expect(Game.with(gameCode: "AMTJ", in: Game.allCases) == .fusion)
        #expect(Game.with(gameCode: "AZLE", in: Game.allCases) == nil)
        #expect(Game.fusion.matches(size: 8_388_608, sha1: Game.fusion.sha1.uppercased()))
    }

    @Test func profileInfoKeepsTheGameAsItsID() throws {
        let info = ProfileBuilder.Info(game: .zeroMission, version: "2026.12.03.1", romSHA1: Game.zeroMission.sha1)
        #expect(info.game == "zeroMission")
        #expect(ProfileBuilder.Info(version: "1", romSHA1: "x").game == nil)
    }

    static func tempFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: "GameBuilderTests-\(UUID())", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    static func cancelled() -> Shell.CancelFlag {
        let flag = Shell.CancelFlag()
        flag.cancel()
        return flag
    }

    @Test func aCancelledFetchIsACancelNotAFetchFailure() async throws {
        let folder = try Self.tempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let source = BuildRecipe.Source(name: "nowhere", repository: folder.appending(path: "no-such-repository"),
                                        commit: String(repeating: "a", count: 40), path: "")
        await #expect(throws: CancellationError.self) {
            try await GameBuilder.checkout(source, into: folder.appending(path: "source"), cancel: Self.cancelled(), log: { _ in })
        }
    }

    @Test func aCancelledToolDownloadIsACancelNotAFetchFailure() async throws {
        let folder = try Self.tempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        // Nothing listens on port 9: without the cancel this is a fetch failure.
        let tool = BuildRecipe.Tool(name: "nothing", version: "1", url: URL(string: "http://127.0.0.1:9/nothing.zip")!,
                                    sha256: String(repeating: "0", count: 64), executable: "nothing")
        await #expect(throws: CancellationError.self) {
            try await BuildTools.tool(tool, in: folder, cancel: Self.cancelled(), log: { _ in })
        }
    }

    @Test func cleanUpRemovesTheRecipesGeneratedCode() throws {
        let work = try Self.tempFolder()
        defer { try? FileManager.default.removeItem(at: work) }
        let recipe = BuildRecipe(game: .fusion, version: "test", sources: [], patches: [], generatedFolder: "port/cart")
        let tools = GameBuilder.Toolchain(cmake: URL(filePath: "/usr/bin/false"), ninja: URL(filePath: "/usr/bin/false"), prefix: work)
        let builder = GameBuilder(recipe: recipe, work: work, tools: tools)
        let fm = FileManager.default
        for path in ["port/cart/func_0001.cpp", "generated/README.md", "CMakeLists.txt"] {
            let file = builder.source.appending(path: path)
            try fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data().write(to: file)
        }
        try fm.createDirectory(at: builder.gameBuild, withIntermediateDirectories: true)
        builder.cleanUp()
        #expect(!fm.fileExists(atPath: builder.source.appending(path: "port/cart").path), "the code generated from the ROM is gone")
        #expect(!fm.fileExists(atPath: builder.gameBuild.path))
        #expect(fm.fileExists(atPath: builder.source.appending(path: "generated/README.md").path), "the title's own files stay")
        #expect(fm.fileExists(atPath: builder.source.appending(path: "CMakeLists.txt").path))
    }

    @Test func aRecipeWithNoSourcesHasNoTitleAndDoesntCrash() {
        let recipe = BuildRecipe(game: .fusion, version: "test", sources: [], patches: [])
        #expect(recipe.titleSource == nil)
        #expect(recipe.title.name == Game.fusion.port)
        let one = BuildRecipe.Source(name: "port", repository: URL(string: "https://example.com/port")!, commit: "abc", path: "sub")
        #expect(BuildRecipe(game: .fusion, version: "test", sources: [one], patches: []).title == one)
    }

    @Test func aCancelDuringADownloadStopsIt() async throws {
        let flag = Shell.CancelFlag()
        let started = ContinuousClock.now
        Task { try? await Task.sleep(for: .milliseconds(200)); flag.cancel() }
        await #expect(throws: CancellationError.self) {
            try await BuildTools.cancellable(flag) { try await Task.sleep(for: .seconds(30)); return 1 }
        }
        #expect(ContinuousClock.now - started < .seconds(5))
        #expect(try await BuildTools.cancellable(Shell.CancelFlag()) { 7 } == 7)
    }

    @Test func aCancelledSmokeTestIsACancelNotAFailedGame() async throws {
        let work = try Self.tempFolder()
        defer { try? FileManager.default.removeItem(at: work) }
        let recipe = BuildRecipe(game: .fusion, version: "test", sources: [], patches: [])
        let tools = GameBuilder.Toolchain(cmake: URL(filePath: "/usr/bin/false"), ninja: URL(filePath: "/usr/bin/false"), prefix: work)
        let builder = GameBuilder(recipe: recipe, work: work, tools: tools)
        let game = builder.gameBuild.appending(path: recipe.executable)
        try FileManager.default.createDirectory(at: builder.gameBuild, withIntermediateDirectories: true)
        try Data("#!/bin/sh\nsleep 30\n".utf8).write(to: game)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: game.path)
        await #expect(throws: CancellationError.self) {
            try await builder.smokeTest(rom: work.appending(path: "rom.gba"), cancel: Self.cancelled(), log: { _ in })
        }
    }
}
