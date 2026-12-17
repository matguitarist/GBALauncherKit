@_exported import LauncherKit

// Profile names, copying a profile, keeping its saves, and save backups come from LauncherKit.

public extension SaveLayout {
    /// The GBA ports write their battery save as `<game>_usa.sav` in `saves/` (other emulators' `.srm` is accepted
    /// too). The player's settings are kept beside the saves when a profile is deleted. A copy leaves out the build
    /// kept for Roll Back and a rebuild in progress.
    static let gba = SaveLayout(
        folder: "saves",
        settings: ["config.ini", "keybinds.ini", "input.ini", "controllers.json"],
        isBackup: { names in names.contains { $0.hasSuffix(".sav") || $0.hasSuffix(".srm") || $0.hasSuffix(".srm.bak") } })
}
