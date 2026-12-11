import Foundation

/// The exact sources a launcher builds a game from: one commit of each repository, its patches, and a
/// version the player sees. A recipe is tested on the owner's Mac before it ships.
public struct BuildRecipe: Codable, Equatable, Sendable {
    /// One repository at one commit, checked out at `path` inside the title's folder ("" for the title).
    public struct Source: Codable, Equatable, Sendable {
        public var name: String
        public var repository: URL
        public var commit: String
        public var path: String

        public init(name: String, repository: URL, commit: String, path: String) {
            self.name = name
            self.repository = repository
            self.commit = commit
            self.path = path
        }
    }

    /// A change we make to the title, as a unified diff applied at its root with `git apply`.
    public struct Patch: Codable, Equatable, Sendable {
        public var name: String
        public var diff: String

        public init(name: String, diff: String) {
            self.name = name
            self.diff = diff
        }
    }

    /// The game it builds.
    public var game: Game
    /// "2026.12.02": the day the recipe was tested.
    public var version: String
    public var sources: [Source]
    public var patches: [Patch]
    /// The build tools (S-002).
    public var cmake: Tool
    public var ninja: Tool
    /// Libraries the game links, built from source so it never needs Homebrew (S-002).
    public var libraries: [Library]
    /// What `gba_recompile` gets besides the ROM and the output folder, with paths from the title's folder.
    public var generatorArguments: [String]
    /// True when the title's CMake reads the ROM from its own folder (Metroid Zero Mission's does, to find
    /// its stack variants). A link to the player's ROM goes there for the build and is removed after.
    public var romInSource: Bool
    /// Where the title's CMake looks for the code generated from the ROM, from its folder: the Metroids'
    /// "generated/cart", Minish Cap's "generated".
    public var generatedFolder: String = "generated/cart"
    /// Markdown changelog for this tested recipe, shown in RebuildBanner's What's New sheet.
    public var notes: String = ""

    public init(game: Game, version: String, sources: [Source], patches: [Patch], generatorArguments: [String] = ["--config", "game.toml"],
                romInSource: Bool = false, generatedFolder: String = "generated/cart", notes: String = "",
                cmake: Tool = BuildRecipe.cmake, ninja: Tool = BuildRecipe.ninja,
                libraries: [Library] = BuildRecipe.bundledLibraries) {
        self.game = game
        self.generatorArguments = generatorArguments
        self.romInSource = romInSource
        self.generatedFolder = generatedFolder
        self.notes = notes
        self.version = version
        self.sources = sources
        self.patches = patches
        self.cmake = cmake
        self.ninja = ninja
        self.libraries = libraries
    }

    /// The title's own repository, checked out first; the others go inside it. nil when there are no sources.
    public var titleSource: Source? { sources.first { $0.path.isEmpty } ?? sources.first }

    /// `titleSource`, or a placeholder named after the game's port (no repository, no commit) when the
    /// recipe has no sources, so a recipe still being written never crashes the app.
    public var title: Source {
        titleSource ?? Source(name: game.port, repository: URL(filePath: "/dev/null"), commit: "", path: "")
    }

    /// The game's executable, as CMake builds it.
    public var executable: String { game.port }

    /// The build folder's name: one per game and recipe.
    public var folderName: String { "\(game.rawValue)-\(version)" }
}

extension BuildRecipe {
    /// gbarecomp at the commit these launchers are tested on, its submodules, recomp-ui and toml++: what
    /// every title builds with. A title's recipe lists its own repository first, then these.
    public static let gbarecompSources: [Source] = [
            Source(name: "gbarecomp", repository: URL(string: "https://github.com/mstan/gbarecomp")!, commit: "63af0aecbd9bf644d1a1c006c1d82bbc6ea9ea71", path: "gbarecomp"),
            Source(name: "arm-recomp-core", repository: URL(string: "https://github.com/mstan/arm-recomp-core")!, commit: "ef8e2778364ee6d618ebe255a8bf656756d35fdd", path: "gbarecomp/external/arm-recomp-core"),
            Source(name: "rbengine", repository: URL(string: "https://github.com/RetroPortingToolKit/rbengine")!, commit: "2a03e73693acee0fb78076ea058642c931bef12e", path: "gbarecomp/external/rbengine"),
            Source(name: "recomp-net", repository: URL(string: "https://github.com/RetroPortingToolKit/recomp-net")!, commit: "8c76fb643339144a3a84d5ba8f5defe6250dcd26", path: "gbarecomp/external/recomp-net"),
            Source(name: "recomp-audio-core", repository: URL(string: "https://github.com/mstan/recomp-audio-core")!, commit: "40d04b4eedb93a154160c6afc0be624cc0ee7501", path: "gbarecomp/external/shared-cores/recomp-audio-core"),
            Source(name: "recomp-diagnostics-core", repository: URL(string: "https://github.com/mstan/recomp-diagnostics-core")!, commit: "7ffe0fb430004d3e25e84440cc2198543b3842cf", path: "gbarecomp/external/shared-cores/recomp-diagnostics-core"),
            Source(name: "recomp-input-core", repository: URL(string: "https://github.com/mstan/recomp-input-core")!, commit: "9eb46f920365d14f544c28b653cfe07e21687670", path: "gbarecomp/external/shared-cores/recomp-input-core"),
            Source(name: "recomp-mod-core", repository: URL(string: "https://github.com/mstan/recomp-mod-core")!, commit: "7bf874d692243bba04edba9c277bb6b28153a5d8", path: "gbarecomp/external/shared-cores/recomp-mod-core"),
            Source(name: "recomp-persistence-core", repository: URL(string: "https://github.com/mstan/recomp-persistence-core")!, commit: "6d5d4a17284a1871087d6c06575c505b8de29ba2", path: "gbarecomp/external/shared-cores/recomp-persistence-core"),
            Source(name: "recomp-presentation-core", repository: URL(string: "https://github.com/mstan/recomp-presentation-core")!, commit: "44f71f7c556f5954b1f499250c57586d0488c1fd", path: "gbarecomp/external/shared-cores/recomp-presentation-core"),
            Source(name: "recomp-ui", repository: URL(string: "https://github.com/mstan/recomp-ui")!, commit: "6374aae201b930c97425718249f5d39b2275ca13", path: "recomp-ui"),
            Source(name: "toml++", repository: URL(string: "https://github.com/marzer/tomlplusplus")!, commit: "30172438cee64926dc41fdd9c11fb3ba5b2ba9de", path: ".deps/tomlplusplus"),
    ]
}
