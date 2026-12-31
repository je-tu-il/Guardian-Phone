import SwiftUI

/// Le soleil descend à mesure que le temps est consommé. Limite atteinte : il fait nuit.
struct HomeView: View {
    @Environment(Store.self) private var store
    @State private var sheet: Panel?

    enum Panel: String, Identifiable {
        case setup, partner, settings, night
        var id: String { rawValue }
    }

    var body: some View {
        @Bindable var store = store
        TimelineView(.periodic(from: .now, by: 15)) { context in
            GeometryReader { screen in
                VStack(spacing: 0) {
                    SkyView(now: context.date, openSettings: { sheet = .settings })
                        .frame(height: screen.size.height * 0.56)
                    ScrollView { ground(now: context.date) }
                        .background(Color(.systemBackground))
                }
                .ignoresSafeArea(edges: .top)
            }
        }
        .sheet(item: $sheet) { panel in
            switch panel {
            case .setup: SetupView()
            case .partner: PartnerView()
            case .settings: SettingsView()
            case .night: NightView()
            }
        }
        .fullScreenCover(isPresented: $store.showStop) { StopView() }
        .alert("OffGrid", isPresented: Binding(get: { store.message != nil && sheet == nil }, set: { if !$0 { store.message = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(store.message ?? "")
        }
    }

    private var partner: String {
        if store.incoming != nil { return "Demande 15 min" }
        if let peer = store.peer { return "\(Clock.text(TimeInterval(peer.used * 60))) aujourd'hui" }
        if store.pact != nil { return "En attente" }
        if store.invite != nil { return "Invitation envoyée" }
        return store.search == nil ? "Choisir" : "Recherche…"
    }

    private func ground(now: Date) -> some View {
        VStack(spacing: 0) {
            if !store.log.hasMeasures {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Un seul réglage, une seule fois. Ensuite OffGrid s'occupe de tout.")
                    Button("Commencer") { sheet = .setup }.buttonStyle(MainButton())
                }
                .padding(20)
                Divider()
            } else {
                WeekView(log: store.log, now: now).padding(20)
                Divider()
            }
            if let sleep = store.sleep {
                Button { sheet = .night } label: { Row(title: "Sommeil", value: Clock.text(sleep)) }
            } else {
                Button { Task { if !(await store.connectHealth()) { sheet = .night } } } label: { Row(title: "Sommeil", value: "Ajouter") }
            }
            // Le partenaire vient après : d'abord mesurer, ensuite se faire aider.
            if store.log.hasMeasures || store.pact != nil || store.search != nil || store.invite != nil {
                Divider().padding(.leading, 20)
                Button { sheet = .partner } label: { Row(title: "Partenaire", value: partner) }
            }
        }
        .buttonStyle(.plain)
    }
}

struct Row: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).fontWeight(.semibold)
        }
        .padding(.horizontal, 20)
        .frame(minHeight: 60)
        .contentShape(Rectangle())
    }
}

struct SkyView: View {
    @Environment(Store.self) private var store
    let now: Date
    let openSettings: () -> Void

    var body: some View {
        let log = store.log
        let left = log.remaining(now: now)
        let share = log.hasMeasures ? left / max(1, log.allowed(on: now)) : 1
        let night = share <= 0
        GeometryReader { area in
            ZStack(alignment: .bottomLeading) {
                Sky.color(share)
                Circle()
                    .fill(night ? Color(hex: 0xE9ECF5) : Color(hex: 0xFFF6CF))
                    .frame(width: night ? 64 : 150)
                    .position(x: area.size.width * 0.72, y: night ? area.size.height * 0.3 : area.size.height * (0.32 + 0.68 * (1 - share)))
                    .animation(.easeInOut(duration: 0.8), value: share)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    if log.hasMeasures {
                        Text(night ? "Plus rien" : Clock.text(left))
                            .font(.system(size: 64, weight: .bold))
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)
                        Text(night ? "Ton temps revient à minuit." : "restantes sur \(Clock.text(log.allowed(on: now)))")
                            .font(.title3)
                    } else {
                        Text("OffGrid").font(.system(size: 52, weight: .bold))
                        Text("Aucune mesure pour l'instant").font(.title3)
                    }
                }
                .foregroundStyle(night ? .white : Sky.ink)
                .padding(20)
                .accessibilityElement(children: .combine)
            }
            .overlay(alignment: .topTrailing) {
                Button("Réglages", action: openSettings)
                    .fontWeight(.semibold)
                    .foregroundStyle(night ? .white : Sky.ink)
                    .frame(minWidth: 44, minHeight: 44)
                    .padding(.top, 58)
                    .padding(.trailing, 20)
            }
            .clipped()
        }
    }
}

enum Sky {
    static let ink = Color(hex: 0x1B1A2B)

    static func color(_ share: Double) -> Color {
        if share <= 0 { return Color(hex: 0x17203A) }
        let stops: [(Double, UInt32)] = [(0, 0xE97A45), (0.2, 0xF08A4B), (0.55, 0xF6CF86), (1, 0xBFE0EE)]
        let next = stops.firstIndex { $0.0 >= min(1, share) } ?? stops.count - 1
        guard next > 0 else { return Color(hex: stops[0].1) }
        let (a, b) = (stops[next - 1], stops[next])
        return Color(hex: a.1).mix(with: Color(hex: b.1), by: (min(1, share) - a.0) / (b.0 - a.0))
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

struct MainButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Color(hex: 0x17203A), in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.white.opacity(0.25)))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct WeekView: View {
    let log: UsageLog
    let now: Date

    var body: some View {
        let days = (0..<7).reversed().compactMap { Calendar.current.date(byAdding: .day, value: -$0, to: now) }
        let times = days.map { log.used(on: $0, now: now) }
        let highest = max(times.max() ?? 0, 60)
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                VStack(spacing: 6) {
                    Text(times[index] >= 60 ? "\(Int(times[index] / 60))" : " ").font(.caption)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(index == 6 ? Color(hex: 0xE97A45) : Color(.systemGray3))
                        .frame(height: max(3, 64 * times[index] / highest))
                    Text(day, format: .dateTime.weekday(.narrow)).font(.footnote)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(day.formatted(.dateTime.weekday(.wide))) : \(Clock.text(times[index]))")
            }
        }
        .frame(height: 112, alignment: .bottom)
    }
}
