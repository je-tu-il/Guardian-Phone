import FamilyControls
import Foundation
import HealthKit
import ManagedSettings
import Observation
import UserNotifications

@MainActor @Observable
final class Store {
    static let shared = Store()

    var log: UsageLog { didSet { save(log, "log") } }
    var myKey: String { didSet { save(myKey, "myKey") } }
    var partnerKey: String { didSet { save(partnerKey, "partnerKey") } }
    var request: String? { didSet { save(request, "request") } }
    var bedtime: Date? { didSet { save(bedtime, "bedtime") } }
    var lastNight: Session? { didSet { save(lastNight, "lastNight") } }
    var healthAsked: Bool { didSet { save(healthAsked, "healthAsked") } }
    var blocked: FamilyActivitySelection { didSet { save(blocked, "blocked"); applyShield() } }

    var showStop = false
    var healthSleep: TimeInterval?
    var message: String?

    private init() {
        log = Self.load("log") ?? UsageLog()
        myKey = Self.load("myKey") ?? PartnerCode.newKey()
        partnerKey = Self.load("partnerKey") ?? ""
        request = Self.load("request")
        bedtime = Self.load("bedtime")
        lastNight = Self.load("lastNight")
        healthAsked = Self.load("healthAsked") ?? false
        blocked = Self.load("blocked") ?? FamilyActivitySelection()
        save(myKey, "myKey")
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

    func askForMore() {
        if request == nil { request = PartnerCode.newRequest() }
    }

    func accept(_ answer: String) -> Bool {
        guard let request, answer.filter(\.isNumber) == PartnerCode.answer(key: myKey, request: request) else { return false }
        grant(15)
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
        let content = UNMutableNotificationContent()
        content.title = "Plus de temps aujourd'hui"
        content.body = "Ta limite de \(Clock.text(log.allowed(on: .now))) est atteinte."
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "stop", content: content, trigger: nil))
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

    func connectHealth() async {
        guard HKHealthStore.isHealthDataAvailable() else {
            message = "Santé n'existe pas sur cet appareil."
            return
        }
        do {
            try await HKHealthStore().requestAuthorization(toShare: [], read: [HKCategoryType(.sleepAnalysis)])
            healthAsked = true
            await readSleep()
            if healthSleep == nil {
                message = "Aucune nuit trouvée. Vérifie que Santé enregistre ton sommeil et qu'OffGrid peut le lire."
            }
        } catch {
            message = "Santé refuse l'accès avec cette installation. Utilise les raccourcis « Je me couche » et « Je me lève »."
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

    // MARK: Blocage par Apple (compte développeur payant et accord d'Apple nécessaires)

    var hasBlockedApps: Bool { !blocked.applicationTokens.isEmpty || !blocked.categoryTokens.isEmpty }

    func authorizeBlocking() async -> Bool {
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            return true
        } catch {
            message = "Apple ne permet pas le blocage complet avec cette installation. La page d'arrêt, elle, fonctionne."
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
}
