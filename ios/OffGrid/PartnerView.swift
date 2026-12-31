import SwiftUI

struct PartnerView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var invite = Pact.new()
    @State private var leaving = false

    var body: some View {
        NavigationStack {
            List {
                if store.pact != nil { linked } else if store.search != nil { waiting } else { choices }
            }
            .navigationTitle("Partenaire")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } } }
            .task {
                if let sent = store.invite { invite = sent }
                while !Task.isCancelled {
                    await store.sync()
                    try? await Task.sleep(for: .seconds(12))
                }
            }
        }
    }

    @ViewBuilder private var choices: some View {
        Section {
            ShareLink(item: "Rejoins-moi sur OffGrid, on se tient l'un l'autre loin des écrans : \(invite.link)") {
                Text("Inviter quelqu'un que je connais").fontWeight(.semibold).frame(minHeight: 44)
            }
            .simultaneousGesture(TapGesture().onEnded { store.invite = invite })
        } footer: {
            Text(store.invite == nil ? "WhatsApp, Instagram, Messages… Vos deux téléphones se relient quand la personne touche le lien." : "Invitation prête. Vos téléphones se relieront dès que la personne aura touché le lien.")
        }
        Section {
            Button { Task { await store.findStranger() } } label: {
                Text(store.busy ? "Recherche…" : "Trouver un inconnu").fontWeight(.semibold).frame(minHeight: 44)
            }
            .disabled(store.busy)
        } footer: {
            Text("Quelqu'un dans le monde qui veut aussi décrocher. Vous voyez seulement le temps d'écran de l'autre, sans nom ni message.")
        }
        PasteInvite()
        if let problem = store.partnerProblem { Section { Text(problem) } }
    }

    private var waiting: some View {
        Section {
            HStack(spacing: 12) { ProgressView(); Text("On cherche quelqu'un…") }
            Button("Arrêter la recherche") { store.search = nil }
        } footer: {
            Text("Tu peux fermer OffGrid. La recherche reprend à chaque ouverture.")
        }
    }

    @ViewBuilder private var linked: some View {
        if let ask = store.incoming {
            Section {
                Text("Ton partenaire demande 15 minutes de plus.").font(.headline)
                Button("Accorder") { Task { await store.answer(ask, yes: true) } }
                Button("Refuser", role: .destructive) { Task { await store.answer(ask, yes: false) } }
            }
        }
        Section {
            if let peer = store.peer {
                HStack {
                    Text("Son temps aujourd'hui")
                    Spacer()
                    Text("\(Clock.text(TimeInterval(peer.used * 60))) sur \(Clock.text(TimeInterval(peer.allowed * 60)))").fontWeight(.semibold)
                }
                ProgressView(value: min(1, Double(peer.used) / Double(max(1, peer.allowed)))).tint(Color(hex: 0xE97A45))
            } else {
                Text("En attente de ses premières nouvelles.")
            }
        } footer: {
            Text(store.pact?.stranger == true ? "Partenaire inconnu, quelque part dans le monde." : "Vos téléphones sont reliés.")
        }
        if let pact = store.pact, !pact.stranger, store.peer == nil {
            Section { ShareLink("Renvoyer l'invitation", item: "Rejoins-moi sur OffGrid : \(pact.link)").labelStyle(.titleOnly) }
        }
        Section { Button("Changer de partenaire", role: .destructive) { leaving = true } }
            .confirmationDialog("Se séparer de ce partenaire ?", isPresented: $leaving, titleVisibility: .visible) {
                Button("Se séparer", role: .destructive) { store.leave() }
            }
    }
}

/// iOS n'affiche aucune alerte ici : la personne choisit elle-même de coller.
struct PasteInvite: View {
    @Environment(Store.self) private var store

    var body: some View {
        Section {
            HStack {
                Text("J'ai reçu une invitation")
                Spacer()
                PasteButton(payloadType: String.self) { texts in
                    let text = texts.joined(separator: " ")
                    Task { @MainActor in store.receive(text) }
                }
                .buttonBorderShape(.capsule)
            }
        }
    }
}

/// Une nuit notée à la main, quand Santé n'est pas accessible.
struct NightView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var start = Calendar.current.date(bySettingHour: 23, minute: 0, second: 0, of: .now.addingTimeInterval(-86_400)) ?? .now
    @State private var end = Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: .now) ?? .now

    var body: some View {
        NavigationStack {
            List {
                Section {
                    DatePicker("Couché", selection: $start)
                    DatePicker("Levé", selection: $end)
                } footer: {
                    Text(store.healthBlocked
                         ? "L'accès à Apple Santé n'est pas autorisé pour le moment. Tu peux l'activer dans Réglages > Santé ou noter ta nuit ci-dessus."
                         : "Aucune nuit récente n'a été trouvée dans Apple Santé. Autorise OffGrid dans Santé, ou note ta nuit ci-dessus.")
                }
                if end > start { Section { Row(title: "Nuit", value: Clock.text(end.timeIntervalSince(start))) } }
                Section("Sommeil & Temps d'écran") {
                    SleepScreenInsightView(
                        sleepSeconds: end > start ? end.timeIntervalSince(start) : store.sleep,
                        screenSeconds: store.log.used(on: .now, now: .now),
                        allowedSeconds: store.log.allowed(on: .now),
                        hasScreenMeasures: store.log.hasMeasures,
                        isEnglish: false
                    )
                }
            }
            .navigationTitle("Ma nuit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") { store.lastNight = Session(start: start, end: end); dismiss() }
                        .disabled(end <= start || end.timeIntervalSince(start) > 16 * 3600)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
