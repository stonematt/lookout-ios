import Foundation
import Testing

@testable import Lookout

struct FormatTests {
  @Test func roundsTemperaturesToWholeDegrees() {
    #expect(Format.degrees(52.3) == "52°")
    #expect(Format.degrees(-2.6) == "−3°")
  }

  @Test func showsAMissingValueAsMissing() {
    #expect(Format.degrees(nil) == Format.missing)
    #expect(Format.inches(nil) == Format.missing)
  }

  @Test func showsRainInInches() {
    #expect(Format.inches(0.25) == "0.25 in")
    #expect(Format.inches(0) == "0.00 in")
  }

  @Test func wordsTheHour() {
    #expect(Format.hour(0) == "midnight")
    #expect(Format.hour(9) == "9 am")
    #expect(Format.hour(12) == "noon")
    #expect(Format.hour(22) == "10 pm")
  }

  @Test func wordsNowAgainstUsual() {
    #expect(Format.nowDelta(UsualNow(hour: 22, deltaF: 12)) == "+12° on usual for 10 pm")
    #expect(Format.nowDelta(UsualNow(hour: 23, deltaF: -1)) == "−1° on usual for 11 pm")
    #expect(Format.nowDelta(UsualNow(hour: 16, deltaF: 0)) == "at usual for 4 pm")
    #expect(Format.nowDelta(nil) == nil)
  }

  @Test func namesAServerByItsAddressWithoutTheScheme() {
    #expect(
      Format.server(URL(string: "https://lookout.stonecover.com")!) == "lookout.stonecover.com")
    #expect(Format.server(URL(string: "https://example.org/lookout")!) == "example.org/lookout")
    #expect(Format.server(URL(string: "https://example.org:8443")!) == "example.org:8443")
  }

  @Test func countsStations() {
    #expect(Format.stations(1) == "1 station")
    #expect(Format.stations(4) == "4 stations")
  }

  @Test func stampsAReadingInTheStationsTime() throws {
    let zone = try #require(TimeZone.station("America/Los_Angeles"))
    // 2025-12-11 15:05 in Los Angeles.
    #expect(Format.stamp(1_765_494_300_000, in: zone) == "Thu, Dec 11, 3:05 pm")
  }

  @Test func showsEveryTimeAsMissingInAZoneTheDeviceDoesNotKnow() {
    let ms: Int64 = 1_765_494_300_000
    let zone = TimeZone.station("Not/AZone")
    #expect(zone == nil)
    #expect(Format.stamp(ms, in: zone) == Format.missing)
    #expect(Format.clock(Date(snapshotMs: ms), in: zone) == Format.missing)
    #expect(Format.stationTime(ms, in: zone, builtAtMs: ms) == Format.missing)
    #expect(Format.spokenTime(Format.missing) == Format.spokenMissing)
  }
}
