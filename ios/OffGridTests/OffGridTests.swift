import Foundation
import Testing
@testable import OffGrid

struct OffGridTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
        return calendar
    }

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    @Test func countsRealTimeAndStopsAtTheLimit() {
        var log = UsageLog()
        #expect(!log.hasMeasures)
        log.open(at: date(23, 10))
        log.close(at: date(23, 10, 45))
        #expect(log.remaining(now: date(23, 12), calendar: calendar) == 15 * 60)
        log.open(at: date(23, 12))
        #expect(log.remaining(now: date(23, 12, 20), calendar: calendar) == 0)
        log.bonuses.append(Bonus(date: date(23, 12, 20), minutes: 15))
        #expect(log.remaining(now: date(23, 12, 20), calendar: calendar) == 10 * 60)
        log.close(at: date(23, 12, 20))
        #expect(log.remaining(now: date(24, 9), calendar: calendar) == 3600)
    }

    @Test func splitsMidnightAndIgnoresLostClosings() {
        var log = UsageLog()
        log.open(at: date(23, 23, 50))
        log.close(at: date(24, 0, 20))
        #expect(log.used(on: date(23, 12), now: date(24, 8), calendar: calendar) == 600)
        #expect(log.used(on: date(24, 12), now: date(24, 8), calendar: calendar) == 1200)
        log.open(at: date(24, 9))
        log.open(at: date(24, 15))
        #expect(log.sessions.count == 1)
    }

    @Test func switchingAppsKeepsCounting() {
        var log = UsageLog()
        log.open(at: date(23, 10))
        log.open(at: date(23, 10, 5))
        log.close(at: date(23, 10, 5).addingTimeInterval(0.4))
        #expect(log.openedAt == date(23, 10, 5))
        #expect(log.sessions.count == 1)
    }

    @Test func sleepOverlapsCountOnce() {
        let watch = DateInterval(start: date(23, 0), end: date(23, 4))
        let phone = DateInterval(start: date(23, 2), end: date(23, 6))
        let inside = DateInterval(start: date(23, 1), end: date(23, 2))
        #expect(Sleep.duration([phone, inside, watch]) == 6 * 3600)
    }

    @Test func partnerAnswerNeedsTheRightKey() {
        let answer = PartnerCode.answer(key: "ABCD2345", request: "4821")
        #expect(answer.count == 6)
        #expect(answer == PartnerCode.answer(key: "abcd 2345", request: "4821"))
        #expect(answer != PartnerCode.answer(key: "ABCD2346", request: "4821"))
    }

    @Test func readableDurations() {
        #expect(Clock.text(59) == "0 min")
        #expect(Clock.text(7 * 3600 + 5 * 60) == "7 h 05")
    }
}
