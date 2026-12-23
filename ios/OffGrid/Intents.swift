import AppIntents

/// Actions proposées dans l'app Raccourcis. Les automatisations « App ouverte » et « App fermée » les lancent.
nonisolated struct AppOpenedIntent: AppIntent {
    static let title: LocalizedStringResource = "App ouverte"
    static let description = IntentDescription("Compte le temps, et affiche OffGrid si ta limite est atteinte.")

    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { [.background, .foreground(.dynamic)] }

    @MainActor
    func perform() async throws -> some IntentResult {
        if Store.shared.appOpened() {
            if #available(iOS 26.0, *) {
                try await continueInForeground(alwaysConfirm: false)
            } else {
                Store.shared.notifyStop()
            }
        }
        return .result()
    }
}

nonisolated struct AppClosedIntent: AppIntent {
    static let title: LocalizedStringResource = "App fermée"
    static let description = IntentDescription("Arrête de compter le temps.")

    @MainActor
    func perform() async throws -> some IntentResult {
        Store.shared.appClosed()
        return .result()
    }
}

nonisolated struct BedtimeIntent: AppIntent {
    static let title: LocalizedStringResource = "Je me couche"
    static let description = IntentDescription("Note l'heure du coucher.")

    @MainActor
    func perform() async throws -> some IntentResult {
        Store.shared.goToBed()
        return .result()
    }
}

nonisolated struct WakeUpIntent: AppIntent {
    static let title: LocalizedStringResource = "Je me lève"
    static let description = IntentDescription("Note l'heure du lever et calcule la nuit.")

    @MainActor
    func perform() async throws -> some IntentResult {
        Store.shared.wakeUp()
        return .result()
    }
}
