import CryptoKit
import Foundation

/// Calculs purs, testés dans OffGridTests. Aucune donnée n'est inventée :
/// sans mesure, l'application affiche qu'elle n'a rien mesuré.
nonisolated struct Session: Codable, Equatable, Sendable {
    var start: Date
    var end: Date
}

nonisolated struct Bonus: Codable, Equatable, Sendable {
    var date: Date
    var minutes: Int
}

nonisolated struct UsageLog: Codable, Equatable, Sendable {
    var quotaMinutes = 60
    var sessions: [Session] = []
    var openedAt: Date?
    var bonuses: [Bonus] = []

    /// Au-delà, la fermeture n'a sûrement pas été reçue : la session est ignorée plutôt que devinée.
    static let longestSession: TimeInterval = 3 * 3600

    var hasMeasures: Bool { openedAt != nil || !sessions.isEmpty }

    mutating func open(at now: Date) {
        finish(at: now)
        openedAt = now
    }

    mutating func close(at now: Date) {
        // En passant d'une app suivie à une autre, la fermeture peut arriver juste après l'ouverture.
        if let start = openedAt, now.timeIntervalSince(start) < 1.5 { return }
        finish(at: now)
    }

    private mutating func finish(at now: Date) {
        if let start = openedAt, now > start, now.timeIntervalSince(start) <= Self.longestSession {
            sessions.append(Session(start: start, end: now))
        }
        openedAt = nil
        sessions.removeAll { now.timeIntervalSince($0.end) > 30 * 86_400 }
        bonuses.removeAll { now.timeIntervalSince($0.date) > 30 * 86_400 }
    }

    func used(on day: Date, now: Date, calendar: Calendar = .current) -> TimeInterval {
        guard let bounds = calendar.dateInterval(of: .day, for: day) else { return 0 }
        var all = sessions
        if let start = openedAt, now > start, now.timeIntervalSince(start) <= Self.longestSession {
            all.append(Session(start: start, end: now))
        }
        return all.reduce(0) { total, session in
            total + max(0, min(session.end, bounds.end).timeIntervalSince(max(session.start, bounds.start)))
        }
    }

    func allowed(on day: Date, calendar: Calendar = .current) -> TimeInterval {
        let extra = bonuses.filter { calendar.isDate($0.date, inSameDayAs: day) }.reduce(0) { $0 + $1.minutes }
        return TimeInterval((quotaMinutes + extra) * 60)
    }

    func remaining(now: Date, calendar: Calendar = .current) -> TimeInterval {
        max(0, allowed(on: now, calendar: calendar) - used(on: now, now: now, calendar: calendar))
    }
}

nonisolated enum Sleep {
    /// La montre et l'iPhone enregistrent parfois la même nuit : les périodes qui se chevauchent comptent une fois.
    static func duration(_ intervals: [DateInterval]) -> TimeInterval {
        var total: TimeInterval = 0
        var end = Date.distantPast
        for interval in intervals.sorted(by: { $0.start < $1.start }) where interval.end > end {
            total += interval.end.timeIntervalSince(max(interval.start, end))
            end = interval.end
        }
        return total
    }
}

nonisolated enum PartnerCode {
    private static let letters = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")

    static func newKey() -> String { String((0..<8).map { _ in letters.randomElement() ?? "A" }) }
    static func newRequest() -> String { String(Int.random(in: 1000...9999)) }
    static func clean(_ key: String) -> String { key.uppercased().filter { letters.contains($0) } }

    /// Réponse à six chiffres que seul un téléphone connaissant la clé peut calculer.
    static func answer(key: String, request: String) -> String {
        let secret = SymmetricKey(data: Data(clean(key).utf8))
        let bytes = HMAC<SHA256>.authenticationCode(for: Data(request.utf8), using: secret)
        let number = bytes.prefix(4).reduce(UInt32(0)) { $0 << 8 | UInt32($1) } % 1_000_000
        let digits = String(number)
        return String(repeating: "0", count: 6 - digits.count) + digits
    }
}

nonisolated enum Clock {
    static func text(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds / 60)
        if minutes < 60 { return "\(minutes) min" }
        let rest = minutes % 60
        return rest == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(rest < 10 ? "0" : "")\(rest)"
    }
}
