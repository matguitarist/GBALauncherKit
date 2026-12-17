import ControllerKit
import Foundation

/// A button mapping for each controller model, in the launcher's controllers.json. The game knows one mapping
/// (input.ini), so `write` and `prepareLaunch` put there the one for the controller in use.
public struct PadMappings: Equatable, Sendable {
    private var store: PerController<[String: String]>

    /// Every controller starts from `shared`.
    public init(shared: PadMapping = PadMapping()) { store = PerController(shared: Self.plain(shared)) }

    /// The mapping of a controller, or the shared one for a controller without its own and for nil.
    public subscript(controller: ConnectedController?) -> PadMapping {
        get {
            var mapping = PadMapping()
            for (key, source) in store[controller] { if let button = GBAButton(rawValue: key) { mapping.sources[button] = source } }
            return mapping
        }
        set { store[controller] = Self.plain(newValue) }
    }

    private static func plain(_ mapping: PadMapping) -> [String: String] {
        Dictionary(uniqueKeysWithValues: mapping.sources.map { ($0.key.rawValue, $0.value) })
    }

    /// A profile without controllers.json starts from its input.ini, so nobody's buttons change.
    public static func read(game: URL) -> PadMappings {
        guard let data = try? Data(contentsOf: GameSettingsFiles.controllers(game: game)),
              let store = try? JSONDecoder().decode(PerController<[String: String]>.self, from: data)
        else { return PadMappings(shared: .read(game: game)) }
        var mappings = PadMappings()
        mappings.store = store
        return mappings
    }

    /// Saves every mapping, and gives the game the one for `controller`, or for the last one used without one.
    public mutating func write(game: URL, controller: ConnectedController?) throws {
        store.use(controller)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(store).write(to: GameSettingsFiles.controllers(game: game), options: .atomic)
        var mapping = PadMapping()
        for (key, source) in store.lastUsedValue { if let button = GBAButton(rawValue: key) { mapping.sources[button] = source } }
        try mapping.write(game: game)
    }

    /// Before a game starts: its input.ini gets the mapping of the controller in use. A profile whose mappings
    /// were never changed has no controllers.json, and is left as it is.
    public static func prepareLaunch(game: URL, controller: ConnectedController?) throws {
        guard FileManager.default.fileExists(atPath: GameSettingsFiles.controllers(game: game).path) else { return }
        var mappings = read(game: game)
        try mappings.write(game: game, controller: controller)
    }
}
