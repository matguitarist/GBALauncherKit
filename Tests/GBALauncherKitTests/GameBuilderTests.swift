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
}
