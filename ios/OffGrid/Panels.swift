import FamilyControls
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
