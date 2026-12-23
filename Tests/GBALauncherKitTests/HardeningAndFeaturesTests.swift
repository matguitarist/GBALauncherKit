import Foundation
@testable import GBALauncherKit
import LauncherKit
import Testing

@Suite("GBALauncherKit Hardening & Features")
struct HardeningAndFeaturesTests {
    @Test func versionFeatureChecksRejectEmptyAndOldVersions() {
        #expect(!BuildRecipe.hasControllerMapping(version: ""))
        #expect(!BuildRecipe.hasControllerMapping(version: "2026.11.01"))
        #expect(!BuildRecipe.hasControllerMapping(version: "2026.12.02"))
        #expect(BuildRecipe.hasControllerMapping(version: "2026.12.02.2"))
        #expect(BuildRecipe.hasControllerMapping(version: "upstream-abcdef0"))

        #expect(!BuildRecipe.hasMetalEffects(version: ""))
        #expect(!BuildRecipe.hasMetalEffects(version: "2026.11.01"))
        #expect(!BuildRecipe.hasMetalEffects(version: "2026.12.02.2"))
        #expect(BuildRecipe.hasMetalEffects(version: "2026.12.02.3"))
        #expect(BuildRecipe.hasMetalEffects(version: "upstream-abcdef0"))
    }

    @Test func gameWithGameCodeIgnoresEmptyGameCode() {
        var broken = Game.fusion
        broken.rawValue = "broken"
        broken.gameCode = ""
        #expect(Game.with(gameCode: "AMTE", in: [broken]) == nil)
        #expect(Game.with(gameCode: "AMTE", in: [broken, .fusion]) == .fusion)
    }

    @Test func romCheckHandlesDuplicateGamesAndUppercaseHashes() throws {
        let data = Data(repeating: 0xAA, count: 0xC0)
        let hashUpper = ROMCheck.sha1(data).uppercased()
        var g = Game.fusion
        g.size = data.count
        g.sha1 = hashUpper
        let found = try ROMCheck.identify(data, games: [g, g], supported: [g: hashUpper])
        #expect(found.game == g)
        #expect(found.sha1 == hashUpper.lowercased())

        let rom = ROMCheck.ROM(url: URL(fileURLWithPath: "/tmp/a.gba"), game: g, kind: .file, member: "", sha1: hashUpper)
        #expect(rom.sha1 == hashUpper.lowercased())
    }

    @Test func displayAndSoundSettingsHandleEdgeCases() {
        let iniLinearOnly = IniFile(text: "[Launcher]\nlinear_filter = 1\n")
        #expect(DisplaySettings(config: iniLinearOnly).filter == .smooth)

        let iniFalseAudio = IniFile(text: "[Audio]\nenhanced = false\n")
        #expect(SoundSettings(config: iniFalseAudio).enhanced == false)

        let iniEmptyAudio = IniFile(text: "[Audio]\nenhanced =\n")
        #expect(SoundSettings(config: iniEmptyAudio).enhanced == false)

        let sw1 = GameSwitch(key: "z_opt", variable: "SHARED_VAR")
        let sw2 = GameSwitch(key: "a_opt", variable: "SHARED_VAR")
        var sound = SoundSettings()
        sound[sw1] = true
        sound[sw2] = true
        #expect(sound.environment["SHARED_VAR"] == "1")

        var out1 = IniFile(text: "")
        var out2 = IniFile(text: "")
        sound.apply(config: &out1)
        sound.apply(config: &out2)
        #expect(out1.text == out2.text)
    }

    @Test func saveImportOptionalRTCTrailerTrimming() throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: "GBARTCTest-\(UUID())", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let file = dir.appending(path: "flash.sav")
        try Data(repeating: 0x42, count: 131_072 + SaveImport.rtcTrailerBytes).write(to: file)

        #expect(throws: SaveImport.Problem.wrongSize(131_072 + 16)) {
            _ = try SaveImport.read(file, size: 131_072)
        }
        let trimmed = try SaveImport.read(file, size: 131_072, trimmingRTCTrailer: true)
        #expect(trimmed.count == 131_072)
    }

    @Test func buildToolsCaseInsensitiveStateAndPruneCaches() throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: "GBABuildTools-\(UUID())", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let tool = BuildRecipe.Tool(
            name: "demo", version: "1.0",
            url: URL(string: "https://example.com/demo.zip")!,
            sha256: "ABCDEF0123", executable: "demo"
        )
        let home = dir.appending(path: "demo-1.0", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        let exe = home.appending(path: "demo")
        try Data("#!/bin/sh\n".utf8).write(to: exe)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: exe.path)
        try Data("abcdef0123\n".utf8).write(to: home.appending(path: ".sha256"))
        #expect(BuildTools.toolState(tool, in: dir) == .ready)

        let keep = dir.appending(path: "libs-keepkey", directoryHint: .isDirectory)
        let stale = dir.appending(path: "libs-oldkey", directoryHint: .isDirectory)
        let partial = dir.appending(path: ".cmake.partial-123", directoryHint: .isDirectory)
        for d in [keep, stale, partial] {
            try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        }
        let removed = BuildTools.pruneCaches(in: dir, keepingLibrariesKey: "keepkey")
        #expect(Set(removed.map(\.lastPathComponent)) == ["libs-oldkey", ".cmake.partial-123"])
        #expect(FileManager.default.fileExists(atPath: keep.path))
    }

    @Test func metalEffectsPatchFixesRendererResetAndAllTextures() {
        #expect(BuildRecipe.metalEffects.contains("b->metal_effect_renderer = nullptr;"))
        #expect(BuildRecipe.metalEffects.contains("if (!t) return false;"))
        #expect(BuildRecipe.metalEffects.contains("[e->device hasUnifiedMemory]"))
    }
}
