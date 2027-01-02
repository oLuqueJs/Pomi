import Foundation
import Testing
@testable import PomiCore

private let cfg = Engine.Config(focus: 100, short: 20, long: 50, cycle: 2)

@Test func pauseKeepsRemaining() {
    var e = Engine(config: cfg)
    e.start(at: 1000)
    #expect(e.remaining(at: 1030) == 70)
    e.pause(at: 1030)
    #expect(e.remaining(at: 9999) == 70)
    e.start(at: 2000)
    #expect(e.finishIfDue(at: 2069) == nil)
    #expect(e.finishIfDue(at: 2070)?.phase == .focus)
}

@Test func fullCycle() {
    var e = Engine(config: cfg)
    var seen: [Phase] = [], t = 0.0
    for _ in 0..<5 {
        seen.append(e.phase)
        e.start(at: t); t += 1000
        #expect(e.finishIfDue(at: t) != nil)
        #expect(e.isIdle)
    }
    #expect(seen == [.focus, .short, .focus, .long, .focus])
    #expect(e.completed == 1)
}

@Test func skipDoesNotCount() {
    var e = Engine(config: cfg)
    e.skip()
    #expect(e.phase == .short && e.completed == 0)
}

@Test func extendAndConfig() {
    var e = Engine(config: cfg)
    e.start(at: 0)
    e.extend(by: 60, at: 0)
    #expect(e.remaining(at: 0) == 160 && e.fraction(at: 0) == 1)
    e.update(.init(focus: 10, short: 1, long: 1, cycle: 4))
    #expect(e.total == 160)
    e.reset()
    #expect(e.total == 10)
}

@Test func extendNeverOverflowsClock() {
    var e = Engine(config: .init(focus: 99 * 60, short: 1, long: 1, cycle: 4))
    e.start(at: 0)
    for _ in 0..<5 { e.extend(by: 60, at: 0) }
    #expect(e.remaining(at: 0) == Engine.maxRemaining)
}

@Test func leavingLongBreakStartsNewCycle() {
    var e = Engine(config: .init(focus: 1, short: 1, long: 1, cycle: 1))
    e.start(at: 0)
    #expect(e.finishIfDue(at: 1) != nil)
    #expect(e.phase == .long && e.completed == 1)
    e.select(.focus)
    #expect(e.completed == 0)
}

@Test func shrinkingCycleClampsProgress() {
    var e = Engine(config: .init(focus: 1, short: 1, long: 1, cycle: 4))
    for t in 0..<4 { e.start(at: Double(t) * 10); _ = e.finishIfDue(at: Double(t) * 10 + 5) }
    #expect(e.completed == 2 && e.phase == .focus)
    e.update(.init(focus: 1, short: 1, long: 1, cycle: 2))
    #expect(e.completed == 0)
}

@Test func settingsSurviveMissingAndBrokenData() {
    #expect(Settings.load(from: Data(#"{"focus":40}"#.utf8)).focus == 40)
    #expect(Settings.load(from: Data(#"{"focus":40}"#.utf8)).short == 5)
    #expect(Settings.load(from: Data("lixo".utf8)) == Settings())
    var s = Settings(); s.setMinutes(500, for: .focus)
    #expect(s.focus == 99)
}

@Test func removedVizKeepsOtherSettings() {
    let s = Settings.load(from: Data(#"{"viz":"liquid","focus":40,"theme":"nord"}"#.utf8))
    #expect(s.viz == .ring && s.focus == 40 && s.theme == "nord")
}

@Test func streak() {
    var h = History()
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    for i in [1, 2, 4] { h.record(60, on: now.addingTimeInterval(Double(-i) * 86400)) }
    #expect(h.streak(from: now) == 2)
    h.record(60, on: now)
    #expect(h.streak(from: now) == 3)
    #expect(h.last(7, from: now).sessions == 4)
}

@Test(arguments: Theme.all.map(\.id)) func themesAreLegible(id: String) {
    let p = Theme.all.first { $0.id == id }!.palette
    #expect(Palette.contrast(p.ink, p.background) >= 4.5)
    for f in Phase.allCases { #expect(Palette.contrast(p.fill(f), p.background) >= 3, "\(f)") }
}

@Test func versionPrecedence() throws {
    let order = ["1.0.0", "1.1.0-beta.1", "1.1.0-beta.2", "1.1.0-beta.10", "1.1.0-local", "1.1.0", "1.1.1", "1.10.0", "2.0.0"]
    let versions = try order.map { try #require(Version($0)) }
    #expect(versions.shuffled().sorted() == versions)
    #expect(versions.map(\.description) == order)
    #expect(Version("v1.1.0") == Version("1.1.0"))
    for bad in ["", "1.0", "a.b.c", "1.-2.0", "1.0.0.0"] { #expect(Version(bad) == nil) }
}

@Test func releasePackageComesOnlyFromTheRepository() throws {
    func release(_ base: String) throws -> Release {
        let json = """
        {"tag_name":"v1.2.0","assets":[
          {"name":"Pomi-1.2.0-macos-arm64.zip","browser_download_url":"\(base)/Pomi-1.2.0-macos-arm64.zip"},
          {"name":"SHA256SUMS.txt","browser_download_url":"\(base)/SHA256SUMS.txt"}]}
        """
        return try JSONDecoder().decode(Release.self, from: Data(json.utf8))
    }
    let good = try release("https://github.com/o/r/releases/download/v1.2.0")
    #expect(good.package(repository: "o/r", arch: "arm64")?.archive.name == "Pomi-1.2.0-macos-arm64.zip")
    #expect(good.package(repository: "o/r", arch: "x86_64") == nil)
    let foreign = try release("https://example.com")
    #expect(foreign.package(repository: "o/r", arch: "arm64") == nil)

    let sum = String(repeating: "ab", count: 32)
    #expect(Release.checksum(of: "a.zip", in: "\(sum)  a.zip\n") == sum)
    #expect(Release.checksum(of: "b.zip", in: "\(sum)  a.zip\n") == nil)
    #expect(Release.checksum(of: "a.zip", in: "1234  a.zip\n") == nil)
}
