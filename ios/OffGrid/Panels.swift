import FamilyControls
import SwiftUI

/// La page qui s'affiche quand on ouvre une app suivie sans temps restant.
struct StopView: View {
    @Environment(Store.self) private var store
    @State private var answer = ""
    @State private var wrong = false
    @State private var wait = 30

    var body: some View {
        ZStack {
            Sky.color(0).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 18) {
                Spacer()
                Text("C'est fini pour aujourd'hui.").font(.system(size: 44, weight: .bold))
                Text("Tu as passé \(Clock.text(store.log.used(on: .now, now: .now))) sur tes applis. Ton temps revient à minuit.").font(.title3)
                Spacer()
                if store.partnerKey.isEmpty { alone } else { withPartner }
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
        if let request = store.request {
            ShareLink(item: "Tu m'accordes 15 minutes de plus ? Dans OffGrid, ouvre Partenaire et tape \(request).") {
                Text("Envoyer ma demande")
            }
            .buttonStyle(MainButton())
            TextField("Réponse à 6 chiffres", text: $answer)
                .keyboardType(.numberPad)
                .font(.title2.monospacedDigit())
                .padding(14)
                .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                .onChange(of: answer) { _, value in
                    let digits = value.filter(\.isNumber)
                    wrong = digits.count >= 6 && !store.accept(digits)
                }
            if wrong { Text("Ce code ne correspond pas. Redemande-le à ton partenaire.") }
        } else {
            Button("Demander 15 minutes à mon partenaire") { store.askForMore() }.buttonStyle(MainButton())
        }
    }
}

struct SetupView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            List {
                Section("1. Quand j'ouvre une appli") {
                    Text("Dans Raccourcis, onglet Automatisation, touche + puis App.")
                    Text("Choisis tes applis à limiter. Garde seulement « Est ouverte » et coche « Exécuter immédiatement ».")
                    Text("Ajoute l'action OffGrid « App ouverte ».")
                }
                Section("2. Quand je la ferme") {
                    Text("Refais la même chose avec « Est fermée » et l'action OffGrid « App fermée ».")
                }
                Section {
                    Button("Ouvrir Raccourcis") {
                        Task {
                            await store.allowNotifications()
                            if let url = URL(string: "shortcuts://") { openURL(url) }
                        }
                    }
                } footer: {
                    Text(store.log.hasMeasures ? "C'est bon, OffGrid reçoit tes ouvertures." : "Ouvre ensuite une des applis choisies : la mesure démarre toute seule.")
                }
            }
            .navigationTitle("Mesurer mes applis")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } } }
        }
    }
}

struct PartnerView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var request = ""

    private var recap: String {
        let days = (0..<7).compactMap { Calendar.current.date(byAdding: .day, value: -$0, to: .now) }
        let total = days.reduce(0) { $0 + store.log.used(on: $1, now: .now) }
        let sleep = store.sleep.map { " Dernière nuit : \(Clock.text($0))." } ?? ""
        return "Mes 7 derniers jours sur OffGrid : \(Clock.text(total)) d'applis, \(Clock.text(store.log.used(on: .now, now: .now))) aujourd'hui.\(sleep)"
    }

    var body: some View {
        @Bindable var store = store
        NavigationStack {
            List {
                Section {
                    HStack {
                        Text(store.myKey).font(.title2.monospaced().weight(.bold)).textSelection(.enabled)
                        Spacer()
                        ShareLink("Envoyer", item: "Ma clé OffGrid : \(store.myKey)").labelStyle(.titleOnly)
                    }
                } header: { Text("Ma clé") } footer: {
                    Text("Envoie-la à la personne qui pourra t'accorder du temps.")
                }
                Section("Sa clé") {
                    TextField("8 caractères", text: $store.partnerKey)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .font(.title3.monospaced())
                }
                if PartnerCode.clean(store.partnerKey).count == 8 {
                    Section {
                        TextField("Code reçu, 4 chiffres", text: $request).keyboardType(.numberPad)
                        if request.filter(\.isNumber).count == 4 {
                            Text(PartnerCode.answer(key: store.partnerKey, request: request.filter(\.isNumber)))
                                .font(.largeTitle.monospacedDigit().weight(.bold))
                                .textSelection(.enabled)
                        }
                    } header: { Text("Lui accorder 15 minutes") } footer: {
                        Text("Envoie la réponse à 6 chiffres seulement si tu es d'accord.")
                    }
                }
                if store.log.hasMeasures {
                    Section { ShareLink("Envoyer mon bilan de la semaine", item: recap).labelStyle(.titleOnly) }
                }
            }
            .navigationTitle("Partenaire")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } } }
        }
    }
}

struct SettingsView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var picking = false
    @State private var guide = false

    var body: some View {
        @Bindable var store = store
        NavigationStack {
            List {
                Section("Limite par jour") {
                    Stepper(Clock.text(TimeInterval(store.log.quotaMinutes * 60)), value: $store.log.quotaMinutes, in: 10...480, step: 10)
                        .font(.title3.weight(.semibold))
                }
                Section { Button("Revoir les réglages de Raccourcis") { guide = true } }
                Section {
                    Button(store.hasBlockedApps ? "Modifier les applis bloquées" : "Bloquer aussi avec Temps d'écran") {
                        Task { if await store.authorizeBlocking() { picking = true } }
                    }
                } footer: {
                    Text(store.message ?? "Les applis choisies deviennent impossibles à ouvrir une fois la limite atteinte.")
                }
            }
            .navigationTitle("Réglages")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { store.message = nil; dismiss() } } }
            .familyActivityPicker(isPresented: $picking, selection: $store.blocked)
            .sheet(isPresented: $guide) { SetupView() }
        }
    }
}
