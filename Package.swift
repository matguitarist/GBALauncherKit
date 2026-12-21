// swift-tools-version: 6.2
import PackageDescription

/// What my Game Boy Advance launchers share: a game's ROM check, its build from pinned sources with
/// gbarecomp on the player's Mac, profiles and saves, and the game's own settings files. Each launcher
/// brings its games, their recipes and their patches.
let package = Package(
    name: "GBALauncherKit",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "GBALauncherKit", targets: ["GBALauncherKit"]),
    ],
    dependencies: [
        // Which controller is connected, and a choice kept for each model, shared by my apps.
        .package(url: "https://github.com/matguitarist/ControllerKit", from: "0.7.0"),
        // Profile names and files, save backups, temporary ROMs, problem reports, game logs and .ini files, shared by
        // my game launchers. 0.4.0 brings GameLog, IniFile and the stricter TemporaryROM cleanup: tag it first.
        .package(url: "https://github.com/matguitarist/LauncherKit", from: "0.6.1"),
        .package(url: "https://github.com/matguitarist/LogKit", from: "0.6.0"),
        .package(url: "https://github.com/matguitarist/ProcessKit", from: "0.2.1"),
        .package(url: "https://github.com/matguitarist/ArchiveKit", from: "0.3.2"),
        .package(url: "https://github.com/matguitarist/DownloadKit", from: "0.4.0"),
        .package(url: "https://github.com/matguitarist/ShaderKit", from: "0.2.1"),
        .package(url: "https://github.com/matguitarist/PictureKit", from: "0.4.0"),
    ],
    targets: [
        .target(name: "GBALauncherKit", dependencies: [.product(name: "ControllerKit", package: "ControllerKit"),
                                                       .product(name: "LauncherKit", package: "LauncherKit"),
                                                       .product(name: "LogKit", package: "LogKit"),
                                                       .product(name: "ProcessKit", package: "ProcessKit"),
                                                       .product(name: "ArchiveKit", package: "ArchiveKit"),
                                                       .product(name: "DownloadKit", package: "DownloadKit"),
                                                       .product(name: "ShaderKit", package: "ShaderKit"),
                                                       .product(name: "PictureKit", package: "PictureKit")]),
        .testTarget(name: "GBALauncherKitTests", dependencies: ["GBALauncherKit", .product(name: "ControllerKit", package: "ControllerKit"),
                                                                .product(name: "ProcessKit", package: "ProcessKit"),
                                                                .product(name: "DownloadKit", package: "DownloadKit"),
                                                                .product(name: "LogKit", package: "LogKit"),
                                                                .product(name: "ShaderKit", package: "ShaderKit")]),
    ]
)
