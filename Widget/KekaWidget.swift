import WidgetKit
import SwiftUI
import AppIntents

// MARK: - Intents (iOS 17 interactive widget buttons run in-place, without opening the app)

/// One-tap clock in / out. Reads the session from the shared App Group, punches on Keka,
/// then reloads the widget so the status updates.
struct ClockPunchIntent: AppIntent {
    static var title: LocalizedStringResource = "Clock in or out on Keka"

    @Parameter(title: "Clock in") var wantIn: Bool

    init() {}
    init(wantIn: Bool) { self.wantIn = wantIn }

    func perform() async throws -> some IntentResult {
        _ = await KekaClient().run(wantIn: wantIn)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

/// Re-check status (used when the status could not be fetched).
struct RefreshStatusIntent: AppIntent {
    static var title: LocalizedStringResource = "Refresh Keka status"

    func perform() async throws -> some IntentResult {
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

// MARK: - Timeline

enum ClockState {
    case clockedIn
    case clockedOut
    case offDay(String)
    case signedOut
    case unavailable
}

struct ClockEntry: TimelineEntry {
    let date: Date
    let state: ClockState
}

struct ClockProvider: TimelineProvider {
    func placeholder(in context: Context) -> ClockEntry {
        ClockEntry(date: Date(), state: .clockedOut)
    }

    func getSnapshot(in context: Context, completion: @escaping (ClockEntry) -> Void) {
        if context.isPreview {
            completion(ClockEntry(date: Date(), state: .clockedOut))
            return
        }
        Task { completion(ClockEntry(date: Date(), state: await currentState())) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ClockEntry>) -> Void) {
        Task {
            let entry = ClockEntry(date: Date(), state: await currentState())
            let next = Calendar.current.date(byAdding: .minute, value: 20, to: Date())
                ?? Date().addingTimeInterval(1200)
            completion(Timeline(entries: [entry], policy: .after(next)))
        }
    }

    private func currentState() async -> ClockState {
        let prefs = Prefs.shared
        guard prefs.signedIn, !prefs.baseUrl.isEmpty else { return .signedOut }
        if let reason = WorkdayRules.offDayReason() { return .offDay(reason) }
        switch await KekaClient().liveClockedIn() {
        case .some(true): return .clockedIn
        case .some(false): return .clockedOut
        case .none: return .unavailable
        }
    }
}

// MARK: - View

struct ClockWidgetView: View {
    let entry: ClockEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "clock.badge.checkmark")
                    .foregroundStyle(.teal)
                Text("Keka")
                    .font(.caption).fontWeight(.semibold)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            content
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .containerBackground(for: .widget) {
            LinearGradient(colors: [Color(.systemBackground), Color(.secondarySystemBackground)],
                           startPoint: .top, endPoint: .bottom)
        }
    }

    @ViewBuilder private var content: some View {
        switch entry.state {
        case .clockedIn:
            statusRow(color: .green, text: "Clocked in")
            punchButton(wantIn: false, title: "Clock out", icon: "stop.circle.fill", tint: .red)
        case .clockedOut:
            statusRow(color: .red, text: "Clocked out")
            punchButton(wantIn: true, title: "Clock in", icon: "play.circle.fill", tint: .green)
        case .offDay(let reason):
            statusRow(color: .gray, text: reason)
            Text("No clocking today")
                .font(.caption2).foregroundStyle(.secondary)
        case .signedOut:
            statusRow(color: .orange, text: "Not signed in")
            Text("Open the app to sign in")
                .font(.caption2).foregroundStyle(.secondary)
        case .unavailable:
            statusRow(color: .gray, text: "Status unavailable")
            Button(intent: RefreshStatusIntent()) {
                Label("Retry", systemImage: "arrow.clockwise")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
    }

    private func statusRow(color: Color, text: String) -> some View {
        HStack(spacing: 8) {
            Circle().fill(color).frame(width: 12, height: 12)
            Text(text)
                .font(.headline)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
        }
    }

    private func punchButton(wantIn: Bool, title: String, icon: String, tint: Color) -> some View {
        Button(intent: ClockPunchIntent(wantIn: wantIn)) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(tint)
    }
}

// MARK: - Widget

struct KekaWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "KekaClockWidget", provider: ClockProvider()) { entry in
            ClockWidgetView(entry: entry)
        }
        .configurationDisplayName("Keka Clock")
        .description("See your clock status and punch in or out with one tap.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct KekaWidgetBundle: WidgetBundle {
    var body: some Widget {
        KekaWidget()
    }
}
