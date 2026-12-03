import GBALauncherKit

/// Two real games' data (never a ROM) for the tests: what Metroid Advance Launcher Plus declares.
extension Game {
    static let fusion = Game(
        rawValue: "fusion", name: "Metroid Fusion", romName: "Metroid Fusion (USA)", gameCode: "AMTE", size: 8_388_608,
        sha1: "ca33f4348c2c05dd330d37b97e2c5a69531dfe87", retroAchievementsHash: "af5040fc0f579800151ee2a683e2e5b5",
        fileName: "Metroid Fusion (USA).gba", saveFileName: "metroid_fusion_usa.sav", port: "MetroidFusionRecomp",
        releaseNames: ["Metroid Fusion (USA)", "Metroid Fusion (USA, Australia)"])

    static let zeroMission = Game(
        rawValue: "zeroMission", name: "Metroid Zero Mission", romName: "Metroid: Zero Mission (USA)", gameCode: "BMXE", size: 8_388_608,
        sha1: "5de8536afe1f0078ee6fe1089f890e8c7aa0a6e8", retroAchievementsHash: "ebbce58109988b6da61ebb06c7a432d5",
        fileName: "Metroid - Zero Mission (USA).gba", saveFileName: "metroid_zero_mission_usa.sav", port: "MetroidZeroMissionRecomp",
        releaseNames: ["Metroid - Zero Mission (USA, Australia)", "Metroid - Zero Mission (USA)"],
        soundSwitches: [.quietLowHealth, .clearerMusic])

    static let allCases: [Game] = [.fusion, .zeroMission]
}

extension GameSwitch {
    static let quietLowHealth = GameSwitch(key: "quiet_low_health", variable: "MZM_QUIET_LOW_HEALTH")
    static let clearerMusic = GameSwitch(key: "music_21khz", variable: "MZM_MUSIC_21KHZ")
}
