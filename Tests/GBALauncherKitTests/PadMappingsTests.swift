import ControllerKit
import Foundation
import Testing
@testable import GBALauncherKit

struct PadMappingsTests {
    private let stadia = ConnectedController(name: "Stadia Controller"), pro = ConnectedController(name: "Pro Controller")

    private func withGame(_ body: (URL) throws -> Void) throws {
        let game = FileManager.default.temporaryDirectory.appending(path: "PadMappings-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: game, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: game) }
        try body(game)
    }

    @Test func eachControllerGetsItsOwnButtonsWhenTheGameStarts() throws {
        try withGame { game in
            var mappings = PadMappings.read(game: game)
            #expect(mappings[stadia] == PadMapping())
            var swapped = PadMapping()
            swapped.sources[.a] = "b"
            swapped.sources[.b] = "a"
            mappings[stadia] = swapped
            try mappings.write(game: game, controller: stadia)
            #expect(PadMapping.read(game: game) == swapped)

            try PadMappings.prepareLaunch(game: game, controller: pro)
            #expect(PadMapping.read(game: game) == PadMapping())
            try PadMappings.prepareLaunch(game: game, controller: stadia)
            #expect(PadMapping.read(game: game) == swapped)
            // Turned on after the game starts: the one used last is the best guess.
            try PadMappings.prepareLaunch(game: game, controller: nil)
            #expect(PadMapping.read(game: game) == swapped)
            #expect(PadMappings.read(game: game)[stadia] == swapped)
        }
    }

    @Test func anOlderProfileKeepsItsButtons() throws {
        try withGame { game in
            try Data("[mapping]\na           = b\nb           = a\nup2         = lefty-\n".utf8).write(to: GameSettingsFiles.input(game: game))
            try PadMappings.prepareLaunch(game: game, controller: pro)
            #expect(!FileManager.default.fileExists(atPath: GameSettingsFiles.controllers(game: game).path))
            var mappings = PadMappings.read(game: game)
            #expect(mappings[pro].sources[.a] == "b" && mappings[nil].sources[.b] == "a")
            mappings[pro] = PadMapping()
            try mappings.write(game: game, controller: pro)
            let text = try String(contentsOf: GameSettingsFiles.input(game: game), encoding: .utf8)
            #expect(text.contains("up2         = lefty-") && PadMapping.read(game: game) == PadMapping())
        }
    }
}
