import SwiftUI

struct ContentView: View {
    @State private var signedIn = Prefs.shared.signedIn
    @State private var status = "Checking your status"
    @State private var showLogin = false

    @State private var enabled = Prefs.shared.enabled
    @State private var weekdays = Prefs.shared.weekdaysOnly
    @State private var inTime = ContentView.dateFrom(Prefs.shared.inTarget)
    @State private var outTime = ContentView.dateFrom(Prefs.shared.outTarget)
    @State private var variance = Double(Prefs.shared.varianceMin)
    @State private var comment = Prefs.shared.comment
    @State private var toast: String?

    var body: some View {
        NavigationView {
            Form {
                Section("Status") {
                    Text(signedIn ? status : "Not signed in")
                        .font(.headline)
                    if signedIn && !Prefs.shared.email.isEmpty {
                        Text(Prefs.shared.email).font(.caption).foregroundColor(.secondary)
                    }
                }

                Section {
                    Button("Clock in now") { punch(wantIn: true) }
                    Button("Clock out now") { punch(wantIn: false) }
                }

                Section("Automatic reminders") {
                    Toggle("On", isOn: $enabled)
                        .onChange(of: enabled) { value in Prefs.shared.enabled = value; Scheduler.reschedule() }
                    Toggle("Weekdays only", isOn: $weekdays)
                        .onChange(of: weekdays) { value in Prefs.shared.weekdaysOnly = value; Scheduler.reschedule() }
                    Text("At the set time you get a reminder with a Clock in or Clock out button. Tapping it punches on Keka without opening the app.")
                        .font(.caption).foregroundColor(.secondary)
                }

                Section("Timing") {
                    DatePicker("Clock in time", selection: $inTime, displayedComponents: .hourAndMinute)
                        .onChange(of: inTime) { value in Prefs.shared.inTarget = ContentView.hhmm(value); Scheduler.reschedule() }
                    DatePicker("Clock out time", selection: $outTime, displayedComponents: .hourAndMinute)
                        .onChange(of: outTime) { value in Prefs.shared.outTarget = ContentView.hhmm(value); Scheduler.reschedule() }
                    VStack(alignment: .leading) {
                        Text("Vary the time by \(Int(variance)) min")
                        Slider(value: $variance, in: 0...30, step: 1)
                            .onChange(of: variance) { value in Prefs.shared.varianceMin = Int(value); Scheduler.reschedule() }
                    }
                    TextField("Clock in note", text: $comment)
                        .onChange(of: comment) { value in Prefs.shared.comment = value }
                }

                Section {
                    Button(signedIn ? "Sign in to Keka again" : "Sign in to Keka") { showLogin = true }
                    if signedIn {
                        Button("Sign out", role: .destructive) {
                            Prefs.shared.clearSession()
                            signedIn = false
                            status = "Checking your status"
                        }
                    }
                }
            }
            .navigationTitle("Keka Auto Clock")
            .sheet(isPresented: $showLogin) {
                LoginView {
                    showLogin = false
                    signedIn = Prefs.shared.signedIn
                    refresh()
                }
            }
            .onAppear {
                Notifications.requestPermission()
                refresh()
            }
            .overlay(alignment: .bottom) {
                if let toast = toast {
                    Text(toast)
                        .padding(12)
                        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
                        .padding(.bottom, 24)
                }
            }
        }
    }

    private func punch(wantIn: Bool) {
        guard signedIn else { showToast("Sign in to Keka first"); return }
        showToast(wantIn ? "Clocking in" : "Clocking out")
        Task {
            let result = await KekaClient().run(wantIn: wantIn)
            await MainActor.run {
                showToast(resultText(result))
                refresh()
            }
        }
    }

    private func refresh() {
        guard signedIn else { return }
        Task {
            let r = await KekaClient().liveClockedIn()
            await MainActor.run {
                if r == true { status = "Clocked in" }
                else if r == false { status = "Clocked out" }
                else { status = "Status unavailable" }
            }
        }
    }

    private func showToast(_ text: String) {
        toast = text
        let shown = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            if toast == shown { toast = nil }
        }
    }

    private func resultText(_ r: KekaClient.Result) -> String {
        switch r {
        case .clockedIn: return "Clocked in"
        case .clockedOut: return "Clocked out"
        case .alreadyIn: return "Already clocked in"
        case .alreadyOut: return "Already clocked out"
        case .notLoggedIn: return "Sign in needed"
        case .statusFailed: return "Couldn't check status"
        case .failed: return "Couldn't clock. Try on Keka."
        }
    }

    static func dateFrom(_ hhmm: String) -> Date {
        let parts = hhmm.split(separator: ":")
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        comps.hour = parts.count == 2 ? Int(parts[0]) : 10
        comps.minute = parts.count == 2 ? Int(parts[1]) : 0
        return Calendar.current.date(from: comps) ?? Date()
    }

    static func hhmm(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", c.hour ?? 10, c.minute ?? 0)
    }
}
