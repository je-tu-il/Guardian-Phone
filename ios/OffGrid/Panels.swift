import Combine
#if OFFGRID_FAMILY_CONTROLS
import FamilyControls
#endif
import Foundation
import StoreKit
import SwiftUI

/// La page qui s'affiche quand on ouvre une app suivie sans temps restant.
struct StopView: View {
    @Environment(Store.self) private var store
    @State private var wait = 30

    var body: some View {
        ZStack {
            Sky.color(0).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 18) {
                Spacer()
                Text("C'est fini pour aujourd'hui.").font(.system(size: 44, weight: .bold))
                Text("Tu as passé \(Clock.text(store.log.used(on: .now, now: .now))) sur tes applis. Ton temps revient à minuit.").font(.title3)
                Spacer()
                if store.pact == nil { alone } else { withPartner }
                Button("Fermer") { store.showStop = false }
                    .frame(maxWidth: .infinity, minHeight: 48)
            }
            .foregroundStyle(.white)
            .padding(24)
        }
        .preferredColorScheme(.dark)
    }

    private var alone: some View {
        Button(wait > 0 ? "5 minutes de plus dans \(wait) s" : "5 minutes de plus") { store.grant(5) }
            .buttonStyle(MainButton())
            .disabled(wait > 0)
            .task {
                while wait > 0 {
                    try? await Task.sleep(for: .seconds(1))
                    if Task.isCancelled { return }
                    wait -= 1
                }
            }
    }

    @ViewBuilder private var withPartner: some View {
        if store.request != nil {
            HStack(spacing: 12) { ProgressView().tint(.white); Text("Demande envoyée. Le temps s'ajoute dès que ton partenaire accepte.") }
                .task {
                    while !Task.isCancelled, store.request != nil {
                        await store.sync()
                        try? await Task.sleep(for: .seconds(8))
                    }
                }
            ShareLink("Le prévenir par message", item: "Je t'ai demandé 15 minutes sur OffGrid, tu peux regarder ?").labelStyle(.titleOnly)
                .frame(maxWidth: .infinity, minHeight: 48)
        } else {
            Button("Demander 15 minutes à mon partenaire") { Task { await store.askForMore() } }.buttonStyle(MainButton())
        }
        if let problem = store.partnerProblem { Text(problem) }
    }
}

struct SetupView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text("\(number)").font(.title2.weight(.bold)).foregroundStyle(Color(hex: 0xC4561F))
            Text(text)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    var body: some View {
        @Bindable var store = store
        NavigationStack {
            List {
                Section {
                    Stepper("Limite : \(Clock.text(TimeInterval(store.log.quotaMinutes * 60))) par jour", value: $store.log.quotaMinutes, in: 10...480, step: 10)
                }
                Section {
                    step(1, "Touche App et choisis tes applis")
                    step(2, "Coche « Est ouverte », « Est fermée » et « Exécuter immédiatement »")
                    step(3, "Cherche OffGrid, touche « Compter mon temps »")
                    Button("Ouvrir Raccourcis") {
                        Task {
                            await store.allowNotifications()
                            if let url = URL(string: "shortcuts://create-automation") { openURL(url) }
                        }
                    }
                    .buttonStyle(MainButton())
                    .listRowSeparator(.hidden)
                } header: { Text("Une automatisation, une seule fois") } footer: {
                    Text(store.log.hasMeasures ? "C'est bon, OffGrid reçoit tes ouvertures." : "Si la page ne s'ouvre pas directement : onglet Automatisation, puis +. Ouvre ensuite une des applis choisies, la mesure démarre toute seule.")
                }
                if store.pact == nil { PasteInvite() }
            }
            .navigationTitle("Mesurer mes applis")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } } }
        }
    }
}

struct SettingsView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @AppStorage("offgrid.language.v1") private var language = "fr"
    @StateObject private var proStore = OffGridProStore()
    #if OFFGRID_FAMILY_CONTROLS
    @State private var picking = false
    #endif
    @State private var guide = false

    private var isEnglish: Bool { language == "en" }

    private var appVersion: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "2"
        return "\(short) (\(build))"
    }

    var body: some View {
        @Bindable var store = store
        NavigationStack {
            List {
                Section(isEnglish ? "Daily Limit" : "Limite par jour") {
                    Stepper(Clock.text(TimeInterval(store.log.quotaMinutes * 60)), value: $store.log.quotaMinutes, in: 10...480, step: 10)
                        .font(.title3.weight(.semibold))
                }

                Section(isEnglish ? "Sleep vs. Screen Time Insight" : "Bilan Sommeil & Temps d'écran") {
                    SleepScreenInsightView(
                        sleepSeconds: store.sleep,
                        screenSeconds: store.log.used(on: .now, now: .now),
                        allowedSeconds: store.log.allowed(on: .now),
                        hasScreenMeasures: store.log.hasMeasures,
                        isEnglish: isEnglish
                    )
                }

                Section {
                    Button(isEnglish ? "Review Shortcuts Automation Setup" : "Revoir les réglages de Raccourcis") { guide = true }
                } footer: {
                    Text(isEnglish
                         ? "OffGrid tracks your chosen apps locally via an Apple Shortcuts automation and shows a mindful pause screen when your daily budget ends."
                         : "OffGrid suit les applications choisies localement via une automatisation Raccourcis Apple et affiche un écran de pause une fois ta limite atteinte.")
                }

                #if OFFGRID_FAMILY_CONTROLS
                Section {
                    Button(store.hasBlockedApps ? "Modifier les applis bloquées" : "Bloquer aussi avec Temps d'écran") {
                        Task { if await store.authorizeBlocking() { picking = true } }
                    }
                } footer: {
                    Text(store.message ?? "Les applis choisies deviennent impossibles à ouvrir une fois la limite atteinte.")
                }
                #endif

                proSection

                Section(isEnglish ? "Language" : "Langue") {
                    Picker(isEnglish ? "Language" : "Langue", selection: $language) {
                        Text("Français").tag("fr")
                        Text("English").tag("en")
                    }
                    .pickerStyle(.segmented)
                }

                Section(isEnglish ? "Privacy & Legal" : "Confidentialité & Mentions") {
                    NavigationLink {
                        OffGridLegalView(isEnglish: isEnglish)
                    } label: {
                        Label(
                            isEnglish ? "Privacy Policy & Terms of Use" : "Confidentialité & Conditions d'utilisation",
                            systemImage: "hand.raised.fill"
                        )
                    }
                    LabeledContent("Version", value: appVersion)
                }
            }
            .navigationTitle(isEnglish ? "Settings" : "Réglages")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { store.message = nil; dismiss() } } }
            #if OFFGRID_FAMILY_CONTROLS
            .familyActivityPicker(isPresented: $picking, selection: $store.blocked)
            #endif
            .sheet(isPresented: $guide) { SetupView() }
        }
        .task {
            await proStore.loadProducts()
        }
        .task {
            await proStore.listenForTransactions()
        }
    }

    private var proSection: some View {
        Section("OffGrid Pro") {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("OffGrid Pro", systemImage: "sun.horizon.fill")
                        .font(.headline)
                        .foregroundStyle(Color(hex: 0xC4561F))
                    Spacer()
                    if proStore.isPro {
                        Text(isEnglish ? "ACTIVE" : "ACTIF")
                            .font(.caption2.weight(.black))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color(hex: 0xC4561F), in: Capsule())
                    }
                }

                Text(isEnglish
                     ? "Support independent development and unlock extended 30-day sleep & screen-time correlations, unlimited partner pledges, and priority features."
                     : "Soutiens le développement indépendant et débloque les analyses Sommeil vs Temps d'écran sur 30 jours, les pactes partenaires illimités et les futures fonctions.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                if !proStore.isPro {
                    Button {
                        Task { await proStore.purchase(productID: OffGridProStore.yearlyProductID, isEnglish: isEnglish) }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(isEnglish ? "Annual Pro (Best Value)" : "Pro Annuel (Meilleure offre)")
                                    .font(.subheadline.weight(.bold))
                                Text(isEnglish ? "Save over 40% vs. monthly" : "Plus de 40 % d'économie")
                                    .font(.caption2)
                                    .opacity(0.85)
                            }
                            Spacer()
                            Text("\(proStore.displayPrice(for: OffGridProStore.yearlyProductID, isEnglish: isEnglish))\(isEnglish ? "/yr" : "/an")")
                                .font(.headline)
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Color(hex: 0x17203A), in: RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                    .disabled(proStore.isLoading)

                    Button {
                        Task { await proStore.purchase(productID: OffGridProStore.monthlyProductID, isEnglish: isEnglish) }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(isEnglish ? "Monthly Pro" : "Pro Mensuel")
                                    .font(.subheadline.weight(.bold))
                                Text(isEnglish ? "Flexible monthly plan" : "Sans engagement")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(proStore.displayPrice(for: OffGridProStore.monthlyProductID, isEnglish: isEnglish))\(isEnglish ? "/mo" : "/mois")")
                                .font(.headline)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.35), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .disabled(proStore.isLoading)
                }

                Button {
                    Task { await proStore.restorePurchases(isEnglish: isEnglish) }
                } label: {
                    HStack {
                        Spacer()
                        if proStore.isLoading {
                            ProgressView()
                        } else {
                            Text(isEnglish ? "Restore Purchases" : "Restaurer les achats")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color(hex: 0xC4561F))
                        }
                        Spacer()
                    }
                    .frame(minHeight: 32)
                }
                .buttonStyle(.plain)
                .disabled(proStore.isLoading)

                if let status = proStore.statusMessage {
                    Text(status)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color(hex: 0xC4561F))
                }

                Text(isEnglish
                     ? "Subscriptions automatically renew unless cancelled at least 24 hours before the end of the current billing period. Payment is charged to your Apple Account. Manage or cancel anytime in iOS Settings > Apple Account > Subscriptions."
                     : "Les abonnements se renouvellent automatiquement sauf annulation au moins 24 h avant la fin de la période en cours. Le paiement est facturé sur votre compte Apple. Gérez ou annulez à tout moment dans Réglages iOS > Compte Apple > Abonnements.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
        }
    }
}

// MARK: - Sleep vs. Screen Time Insight

struct SleepScreenInsightView: View {
    let sleepSeconds: TimeInterval?
    let screenSeconds: TimeInterval
    let allowedSeconds: TimeInterval
    let hasScreenMeasures: Bool
    let isEnglish: Bool

    private var summaryText: String {
        switch (sleepSeconds, hasScreenMeasures) {
        case (let sleep?, true):
            let sleepHours = sleep / 3600
            let overQuota = screenSeconds > allowedSeconds
            if sleepHours >= 7.0 && !overQuota {
                return isEnglish
                    ? "Great balance: \(Clock.text(sleep)) of sleep and \(Clock.text(screenSeconds)) of tracked screen time today (within your \(Clock.text(allowedSeconds)) budget)."
                    : "Bel équilibre : \(Clock.text(sleep)) de sommeil et \(Clock.text(screenSeconds)) d'écran aujourd'hui (dans ta limite de \(Clock.text(allowedSeconds)))."
            } else if sleepHours < 7.0 && overQuota {
                return isEnglish
                    ? "Short night (\(Clock.text(sleep))) and daily screen budget reached (\(Clock.text(screenSeconds))). Stepping away early tonight can help you recover."
                    : "Nuit courte (\(Clock.text(sleep))) et budget écran atteint (\(Clock.text(screenSeconds))). Couper plus tôt ce soir t'aidera à récupérer."
            } else if sleepHours < 7.0 {
                return isEnglish
                    ? "Light night (\(Clock.text(sleep))), with \(Clock.text(screenSeconds)) of tracked screen time so far. Keeping screen use low tonight supports better rest."
                    : "Nuit courte (\(Clock.text(sleep))), pour \(Clock.text(screenSeconds)) d'écran mesuré. Garder un temps d'écran modéré ce soir favorisera ta récupération."
            } else {
                return isEnglish
                    ? "Solid rest (\(Clock.text(sleep))), though today's screen time (\(Clock.text(screenSeconds))) passed your \(Clock.text(allowedSeconds)) goal."
                    : "Bonne nuit (\(Clock.text(sleep))), mais ton temps d'écran (\(Clock.text(screenSeconds))) a dépassé ton objectif de \(Clock.text(allowedSeconds))."
            }
        case (let sleep?, false):
            return isEnglish
                ? "Last night: \(Clock.text(sleep)). Enable the Shortcuts automation to compare your sleep with your daily tracked app time."
                : "Dernière nuit : \(Clock.text(sleep)). Active l'automatisation Raccourcis pour comparer ton sommeil à ton temps d'écran quotidien."
        case (nil, true):
            return isEnglish
                ? "Tracked screen time today: \(Clock.text(screenSeconds)) of \(Clock.text(allowedSeconds)). Add your sleep (via Apple Health or manually) to see your daily balance."
                : "Temps d'écran mesuré aujourd'hui : \(Clock.text(screenSeconds)) sur \(Clock.text(allowedSeconds)). Ajoute ton sommeil (via Apple Santé ou manuellement) pour voir ton bilan."
        case (nil, false):
            return isEnglish
                ? "Connect Apple Health or log a night manually, and set up the Shortcuts automation to unlock your Sleep vs. Screen Time balance."
                : "Connecte Apple Santé (ou note une nuit) et configure l'automatisation Raccourcis pour suivre ton équilibre Sommeil / Temps d'écran."
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(isEnglish ? "Last Night" : "Sommeil")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(sleepSeconds.map { Clock.text($0) } ?? "—")
                        .font(.headline)
                }
                Divider().frame(height: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(isEnglish ? "Tracked Screen" : "Écran suivi")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(hasScreenMeasures ? Clock.text(screenSeconds) : "—")
                        .font(.headline)
                }
            }
            Text(summaryText)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - StoreKit 2 Manager (OffGrid Pro)

@MainActor
private final class OffGridProStore: ObservableObject {
    static let monthlyProductID = "com.jetuil.offgrid.pro.monthly"
    static let yearlyProductID = "com.jetuil.offgrid.pro.yearly"
    static let productIDs = [monthlyProductID, yearlyProductID]

    @Published private(set) var products: [StoreKit.Product] = []
    @Published private(set) var isPro = false
    @Published private(set) var isLoading = false
    @Published var statusMessage: String?

    enum VerificationFailure: Error {
        case unverified
    }

    func product(for id: String) -> StoreKit.Product? {
        products.first { $0.id == id }
    }

    func displayPrice(for id: String, isEnglish: Bool) -> String {
        if let product = product(for: id) {
            return product.displayPrice
        }
        if id == Self.yearlyProductID {
            return isEnglish ? "€19.99" : "19,99 €"
        }
        return isEnglish ? "€2.99" : "2,99 €"
    }

    func loadProducts() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let loaded = try await StoreKit.Product.products(for: Self.productIDs)
            products = loaded.sorted { $0.id < $1.id }
        } catch {
            // Fallback pricing remains visible when offline or unconfigured.
        }
        await refreshEntitlements()
    }

    func listenForTransactions() async {
        for await result in StoreKit.Transaction.updates {
            if let transaction = try? verify(result) {
                await transaction.finish()
                await refreshEntitlements()
            }
        }
    }

    func refreshEntitlements() async {
        var unlocked = false
        for await result in StoreKit.Transaction.currentEntitlements {
            if let transaction = try? verify(result),
               Self.productIDs.contains(transaction.productID),
               transaction.revocationDate == nil {
                unlocked = true
            }
        }
        isPro = unlocked
    }

    func purchase(productID: String, isEnglish: Bool) async {
        statusMessage = nil
        if product(for: productID) == nil {
            await loadProducts()
        }
        guard let target = product(for: productID) else {
            statusMessage = isEnglish
                ? "App Store products are currently unavailable. Check your connection and try again."
                : "Les offres App Store sont momentanément indisponibles. Vérifie ta connexion et réessaie."
            return
        }

        isLoading = true
        defer { isLoading = false }
        do {
            let result = try await target.purchase()
            switch result {
            case .success(let verification):
                let transaction = try verify(verification)
                await transaction.finish()
                await refreshEntitlements()
                statusMessage = isEnglish ? "Thank you! OffGrid Pro is active." : "Merci ! OffGrid Pro est activé."
            case .userCancelled:
                break
            case .pending:
                statusMessage = isEnglish ? "Purchase pending approval." : "Achat en attente de validation."
            @unknown default:
                break
            }
        } catch {
            statusMessage = isEnglish
                ? "Purchase could not be completed. Please try again."
                : "L'achat n'a pas pu être finalisé. Réessaie."
        }
    }

    func restorePurchases(isEnglish: Bool) async {
        statusMessage = nil
        isLoading = true
        defer { isLoading = false }
        do {
            try await StoreKit.AppStore.sync()
            await refreshEntitlements()
            statusMessage = isPro
                ? (isEnglish ? "Purchases restored. OffGrid Pro is active." : "Achats restaurés. OffGrid Pro est actif.")
                : (isEnglish ? "No previous OffGrid Pro subscription found." : "Aucun abonnement OffGrid Pro précédent trouvé.")
        } catch {
            statusMessage = isEnglish
                ? "Could not restore purchases right now."
                : "Impossible de restaurer les achats pour le moment."
        }
    }

    private func verify<T>(_ result: StoreKit.VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw VerificationFailure.unverified
        case .verified(let safe):
            return safe
        }
    }
}

// MARK: - Privacy Policy & Terms (Apple Guideline 5.1.3 Compliant)

private struct OffGridLegalView: View {
    let isEnglish: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Group {
                    Text(isEnglish ? "Privacy Policy" : "Politique de confidentialité")
                        .font(.title3.weight(.bold))

                    Text(isEnglish
                         ? "OffGrid is built around strict privacy. We do not require an account, do not collect analytics or ad identifiers, and never sell user data."
                         : "OffGrid est conçu autour d'une confidentialité stricte. Aucun compte n'est requis, aucune donnée analytique ou publicitaire n'est collectée, et aucune donnée n'est vendue.")

                    Text(isEnglish
                         ? "Apple HealthKit Data (Guideline 5.1.3): If you choose to grant read-only access to Sleep Analysis data from Apple Health, OffGrid uses it strictly on-device to display your last night's sleep duration and your Sleep vs. Screen Time balance. HealthKit sleep data is NEVER uploaded to any server, NEVER shared with your accountability partner or any third party, and NEVER used for advertising, marketing, or data mining."
                         : "Données Apple Santé / HealthKit (Directive 5.1.3) : Si tu choisis d'autoriser l'accès en lecture seule au Sommeil dans Apple Santé, OffGrid l'utilise uniquement sur ton appareil pour afficher ta dernière nuit et ton bilan Sommeil vs Temps d'écran. Les données HealthKit ne sont JAMAIS envoyées sur un serveur, JAMAIS partagées avec ton partenaire ou un tiers, et JAMAIS utilisées pour la publicité, le marketing ou le profilage.")
                        .fontWeight(.medium)

                    Text(isEnglish
                         ? "• Screen Time Tracking: Sessions and daily quotas are stored strictly on-device in UserDefaults.\n• Accountability Partner (Optional): If you link with a friend or anonymous partner, messages are end-to-end encrypted (AES-GCM / Curve25519) and contain ONLY numeric screen-time minutes and +15 min grant signals — no free-form chat, no names, no photos, and no sleep data.\n• Purchases: Optional OffGrid Pro subscriptions are handled exclusively by Apple via StoreKit 2."
                         : "• Suivi du temps d'écran : Les sessions et quotas journaliers sont stockés localement sur ton appareil via UserDefaults.\n• Partenaire d'engagement (optionnel) : Si tu te relies à un proche ou un partenaire anonyme, les échanges sont chiffrés de bout en bout (AES-GCM / Curve25519) et ne contiennent QUE des compteurs chiffrés de minutes et demandes de +15 min — aucun message libre, aucun nom, aucune photo et aucune donnée de sommeil.\n• Achats : Les abonnements optionnels OffGrid Pro sont gérés exclusivement par Apple via StoreKit 2.")
                }

                Divider()

                Group {
                    Text(isEnglish ? "Terms of Use" : "Conditions d'utilisation")
                        .font(.title3.weight(.bold))

                    Text(isEnglish
                         ? "OffGrid is a personal digital-wellbeing companion and does not provide medical advice. Subscriptions renew automatically unless cancelled at least 24 hours before the end of the current period in your Apple Account settings, under Apple's Standard EULA."
                         : "OffGrid est un compagnon personnel de bien-être numérique et ne fournit aucun avis médical. Les abonnements se renouvellent automatiquement sauf annulation au moins 24 h avant l'échéance dans les réglages de votre compte Apple, conformément au contrat EULA standard d'Apple.")
                }
            }
            .font(.subheadline)
            .padding(20)
        }
        .navigationTitle(isEnglish ? "Privacy & Terms" : "Confidentialité & CGU")
        .navigationBarTitleDisplayMode(.inline)
    }
}
