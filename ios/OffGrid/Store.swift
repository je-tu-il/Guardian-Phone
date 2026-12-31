#if OFFGRID_FAMILY_CONTROLS
import FamilyControls
import ManagedSettings
#endif
import Foundation
import HealthKit
import Observation
import UserNotifications

@MainActor @Observable
final class Store {
    static let shared = Store()

    var log: UsageLog { didSet { save(log, "log") } }
    var pact: Pact? { didSet { save(pact, "pact") } }
    var invite: Pact? { didSet { save(invite, "invite") } }
    var search: Search? { didSet { save(search, "search") } }
    var peer: Note? { didSet { save(peer, "peer") } }
    var incoming: String? { didSet { save(incoming, "incoming") } }
    private var mailbox: Mailbox { didSet { save(mailbox, "mailbox") } }
    private let me: String
    var request: String? { didSet { save(request, "request") } }
    var bedtime: Date? { didSet { save(bedtime, "bedtime") } }
    var lastNight: Session? { didSet { save(lastNight, "lastNight") } }
    var healthAsked: Bool { didSet { save(healthAsked, "healthAsked") } }
    #if OFFGRID_FAMILY_CONTROLS
    var blocked: FamilyActivitySelection { didSet { save(blocked, "blocked"); applyShield() } }
    #endif

    var showStop = false
    var healthSleep: TimeInterval?
    var healthBlocked = false
    var message: String?
    var partnerProblem: String?
    var busy = false
    private var syncing = false
    /// Dernière fermeture notée par OffGrid lui-même : le signal qui suit est la même fermeture.
    private var settledAt = Date.distantPast

    private nonisolated struct Mailbox: Codable {
        var time = 0
        var last = ""
        var sent = Date.distantPast
    }

    private init() {
        log = Self.load("log") ?? UsageLog()
        pact = Self.load("pact")
        invite = Self.load("invite")
        search = Self.load("search")
        peer = Self.load("peer")
        incoming = Self.load("incoming")
        mailbox = Self.load("mailbox") ?? Mailbox()
        me = Self.load("me") ?? UUID().uuidString
        request = Self.load("request")
        bedtime = Self.load("bedtime")
        lastNight = Self.load("lastNight")
        healthAsked = Self.load("healthAsked") ?? false
        #if OFFGRID_FAMILY_CONTROLS
        blocked = Self.load("blocked") ?? FamilyActivitySelection()
        #endif
        save(me, "me")
    }

    private static func load<T: Decodable>(_ key: String) -> T? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }

    private func save<T: Encodable>(_ value: T, _ key: String) {
        UserDefaults.standard.set(try? JSONEncoder().encode(value), forKey: key)
    }

    // MARK: Temps d'écran

    /// Appelé par le raccourci à l'ouverture d'une app suivie. Renvoie vrai s'il faut arrêter.
    func appOpened(now: Date = .now) -> Bool {
        let left = log.remaining(now: now)
        guard left > 0 else {
            log.close(at: now)
            showStop = true
            applyShield()
            return true
        }
        log.open(at: now)
        warn(in: left)
        return false
    }

    /// Appelé par l'automatisation unique, à l'ouverture comme à la fermeture.
    func appToggled(now: Date = .now) -> Bool {
        if now.timeIntervalSince(settledAt) < 3 { return false }
        if log.toggle(at: now) { return stopIfOver(now: now) }
        appClosed(now: now)
        return false
    }

    private func stopIfOver(now: Date) -> Bool {
        let left = log.remaining(now: now)
        if left > 0 { warn(in: left); return false }
        log.openedAt = nil
        settledAt = now
        showStop = true
        applyShield()
        return true
    }

    /// OffGrid est à l'écran : aucune application suivie ne peut l'être.
    func settle(now: Date = .now) {
        guard log.openedAt != nil else { return }
        appClosed(now: now)
        settledAt = now
    }

    func appClosed(now: Date = .now) {
        log.close(at: now)
        if log.openedAt == nil {
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["limit"])
        }
        applyShield()
    }

    func grant(_ minutes: Int) {
        log.bonuses.append(Bonus(date: .now, minutes: minutes))
        request = nil
        showStop = false
        applyShield()
    }

    // MARK: Partenaire

    func askForMore() async {
        let id = UUID().uuidString
        if await send(.ask, id: id) { request = id; partnerProblem = nil } else { partnerProblem = "Pas de connexion. Réessaie." }
    }

    func answer(_ id: String, yes: Bool) async {
        if yes, !(await send(.grant, id: id)) { partnerProblem = "Pas de connexion. Réessaie."; return }
        incoming = nil
    }

    func receive(_ text: String) {
        guard let pact = Pact.read(text) else { partnerProblem = "Aucune invitation trouvée dans ce texte."; return }
        join(pact)
    }

    func join(_ new: Pact) {
        guard new != pact else { return }
        leave()
        pact = new
        Task { await sync() }
    }

    func leave() {
        pact = nil; invite = nil; search = nil; peer = nil; incoming = nil; request = nil; partnerProblem = nil
        mailbox = Mailbox()
    }

    /// Prend la proposition la plus récente encore libre, sinon dépose la sienne.
    func findStranger() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        let mine = Search()
        do {
            for line in try await Relay.read(Search.lobby, since: "11h").reversed() {
                guard let offer = line.message, let found = mine.pact(with: offer) else { continue }
                let claims = Search.claims(offer)
                guard try await Relay.read(claims).isEmpty else { continue }
                try await Relay.send(mine.offer, to: claims)
                // Deux personnes ont pu répondre en même temps : la première gagne, des deux côtés.
                if try await Relay.read(claims).first?.message == mine.offer { join(found); return }
            }
            try await Relay.send(mine.offer, to: Search.lobby)
            search = mine
            partnerProblem = nil
        } catch {
            partnerProblem = "Pas de connexion. Réessaie."
        }
    }

    /// Lit les nouvelles du partenaire et donne les siennes, au plus toutes les 30 minutes.
    func sync() async {
        guard !syncing else { return }
        syncing = true
        defer { syncing = false }
        // L'invité a touché le lien : son premier message suffit à relier les deux téléphones.
        if let invite, pact == nil, let first = try? await Relay.read(invite.topic).first?.message, invite.open(first) != nil {
            leave()
            pact = invite
        }
        if let search, pact == nil {
            if let other = try? await Relay.read(Search.claims(search.offer)).first?.message, let found = search.pact(with: other) {
                leave()
                pact = found
            } else if Date.now.timeIntervalSince(search.date) > 11 * 3600 {
                self.search = nil
                await findStranger()
            }
        }
        guard let pact, var lines = try? await Relay.read(pact.topic, since: mailbox.time == 0 ? "all" : "\(mailbox.time)"), pact == self.pact else { return }
        if let seen = lines.firstIndex(where: { $0.id == mailbox.last }) { lines.removeFirst(seen + 1) }
        for line in lines {
            mailbox.time = line.time
            mailbox.last = line.id
            guard let note = line.message.flatMap(pact.open), note.from != me else { continue }
            peer = note
            switch note.kind {
            case .status: break
            case .ask where Date.now.timeIntervalSince1970 - Double(line.time) < 3600:
                incoming = note.id
                notify("partner", "Ton partenaire demande 15 minutes", "Ouvre OffGrid pour accepter ou refuser.")
            case .ask: break
            case .grant where note.id == request: grant(15)
            case .grant: break
            }
        }
        if Date.now.timeIntervalSince(mailbox.sent) > 1800 { _ = await send(.status) }
    }

    private func send(_ kind: Note.Kind, id: String = "") async -> Bool {
        guard let pact else { return false }
        let note = Note(kind: kind, from: me, id: id, used: Int(log.used(on: .now, now: .now) / 60), allowed: Int(log.allowed(on: .now) / 60))
        guard let text = pact.seal(note), (try? await Relay.send(text, to: pact.topic)) != nil else { return false }
        mailbox.sent = .now
        return true
    }

    // MARK: Notifications

    func allowNotifications() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
    }

    private func warn(in seconds: TimeInterval) {
        let content = UNMutableNotificationContent()
        content.title = "Ton temps est écoulé"
        content.body = "Ferme l'application. La prochaine ouverture affichera OffGrid."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, seconds), repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "limit", content: content, trigger: trigger))
    }

    /// Avant iOS 26, un raccourci ne peut pas ouvrir l'app seulement quand c'est nécessaire.
    func notifyStop() {
        notify("stop", "Plus de temps aujourd'hui", "Ta limite de \(Clock.text(log.allowed(on: .now))) est atteinte.")
    }

    private func notify(_ id: String, _ title: String, _ body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
    }

    // MARK: Sommeil

    var sleep: TimeInterval? {
        if let healthSleep { return healthSleep }
        guard let lastNight, Date.now.timeIntervalSince(lastNight.end) < 86_400 else { return nil }
        return lastNight.end.timeIntervalSince(lastNight.start)
    }

    func goToBed(now: Date = .now) { bedtime = now }

    func wakeUp(now: Date = .now) {
        if let bedtime, now.timeIntervalSince(bedtime) > 1800, now.timeIntervalSince(bedtime) < 16 * 3600 {
            lastNight = Session(start: bedtime, end: now)
        }
        bedtime = nil
    }

    /// Renvoie vrai si une nuit a été lue. Sinon l'écran propose de la noter à la main.
    func connectHealth() async -> Bool {
        guard HKHealthStore.isHealthDataAvailable() else { return false }
        do {
            try await HKHealthStore().requestAuthorization(toShare: [], read: [HKCategoryType(.sleepAnalysis)])
            healthAsked = true
            await readSleep()
            return healthSleep != nil
        } catch {
            // Autorisation Apple Santé indisponible ou non accordée.
            healthBlocked = true
            return false
        }
    }

    func readSleep() async {
        guard healthAsked, HKHealthStore.isHealthDataAvailable() else { return }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        guard let evening = calendar.date(byAdding: .hour, value: -6, to: today),
              let noon = calendar.date(byAdding: .hour, value: 14, to: today) else { return }
        let window = HKQuery.predicateForSamples(withStart: evening, end: noon, options: [])
        let query = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: window)],
            sortDescriptors: []
        )
        guard let samples = try? await query.result(for: HKHealthStore()) else { return }
        let asleep = Set(HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue))
        let total = Sleep.duration(samples.filter { asleep.contains($0.value) }.map { DateInterval(start: $0.startDate, end: $0.endDate) })
        healthSleep = total > 0 ? total : nil
    }

    // MARK: Blocage Temps d'écran (FamilyControls, activé lorsque l'entitlement est présent)

    #if OFFGRID_FAMILY_CONTROLS
    var hasBlockedApps: Bool { !blocked.applicationTokens.isEmpty || !blocked.categoryTokens.isEmpty }

    func authorizeBlocking() async -> Bool {
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            return true
        } catch {
            message = "Le blocage Temps d'écran n'est pas autorisé sur cet appareil. La page d'arrêt via Raccourcis reste active."
            return false
        }
    }

    func applyShield() {
        guard AuthorizationCenter.shared.authorizationStatus == .approved else { return }
        let settings = ManagedSettingsStore()
        let stop = log.hasMeasures && log.remaining(now: .now) <= 0
        settings.shield.applications = stop && !blocked.applicationTokens.isEmpty ? blocked.applicationTokens : nil
        settings.shield.applicationCategories = stop && !blocked.categoryTokens.isEmpty ? .specific(blocked.categoryTokens) : nil
    }
    #else
    var hasBlockedApps: Bool { false }

    func applyShield() {}
    #endif
}
