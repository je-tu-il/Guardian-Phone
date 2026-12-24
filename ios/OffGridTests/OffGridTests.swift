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

    @Test func oneSignalForOpeningAndClosing() {
        var log = UsageLog()
        let opened = log.toggle(at: date(23, 10))
        #expect(opened == true)
        let closed = log.toggle(at: date(23, 10, 10))
        #expect(closed == false)
        #expect(log.used(on: date(23, 12), now: date(23, 12), calendar: calendar) == 600)
        // Passer d'une app suivie à l'autre : deux signaux, le compte continue.
        let reopened = log.toggle(at: date(23, 11))
        #expect(reopened == true)
        let leftFirst = log.toggle(at: date(23, 11, 5))
        #expect(leftFirst == false)
        let enteredSecond = log.toggle(at: date(23, 11, 5).addingTimeInterval(0.2))
        #expect(enteredSecond == true)
        #expect(log.openedAt != nil)
        // Fermeture perdue depuis la veille : le signal suivant est une ouverture.
        let nextDay = log.toggle(at: date(24, 9))
        #expect(nextDay == true)
    }

    @Test func invitationIsFoundInsideAMessage() throws {
        let pact = Pact.new()
        #expect(pact.secret.count == 22)
        #expect(Pact.read("Rejoins-moi sur OffGrid : \(pact.link) !") == pact)
        #expect(Pact.read("offgrid://rejoindre#\(pact.secret)") == pact)
        #expect(Pact.read("https://exemple.fr/#\(pact.secret)") == nil)
        #expect(Pact.read("Salut !") == nil)
    }

    @Test func onlyThePartnerReadsTheNotes() throws {
        let pact = Pact.new(), note = Note(kind: .ask, from: "a", id: "42", used: 61, allowed: 60)
        let text = try #require(pact.seal(note))
        #expect(pact.open(text) == note)
        #expect(Pact.new().open(text) == nil)
        #expect(pact.topic != Pact.new().topic)
    }

    @Test func twoStrangersFindTheSameSecret() throws {
        let one = Search(), two = Search()
        let left = try #require(one.pact(with: two.offer))
        #expect(left == two.pact(with: one.offer))
        #expect(left.secret.count == 22)
        #expect(one.pact(with: "n'importe quoi") == nil)
    }

    @Test func relayAnswersAreRead() {
        let text = "{\"id\":\"x\",\"time\":1,\"event\":\"open\"}\n{\"id\":\"y\",\"time\":2,\"event\":\"message\",\"message\":\"abc\"}\n"
        #expect(Relay.parse(Data(text.utf8)).map(\.id) == ["y"])
    }

    @Test func readableDurations() {
        #expect(Clock.text(59) == "0 min")
        #expect(Clock.text(7 * 3600 + 5 * 60) == "7 h 05")
    }
}
