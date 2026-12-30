import SwiftUI

func number(_ x: Double, _ digits: Int = 2) -> String { String(format: "%.*f", digits, x) }
func money(_ x: Int) -> String { number(Double(x) / 100) + " PLN" }
func time(_ x: Int) -> String { String(format: "%02d:%02d", x / 60, x % 60) }
let gold = Color(red: 1, green: 0.76, blue: 0.16)
let panelBg = Color.white.opacity(0.055)
let windowBg = Color(red: 0.075, green: 0.095, blue: 0.13)
let sheetBg = Color(red: 0.09, green: 0.11, blue: 0.15)

enum AppConfig {
    static var testMode: Bool {
        ProcessInfo.processInfo.arguments.contains("--test-mode") ||
        ProcessInfo.processInfo.environment["TAXI_TEST_MODE"] == "1"
    }

    static var reduceMotionOverride: Bool {
        ProcessInfo.processInfo.arguments.contains("--reduce-motion") ||
        ProcessInfo.processInfo.environment["TAXI_REDUCE_MOTION"] == "1"
    }
}

@main struct Taxi: App {
    var body: some Scene {
        Window("Taxi Simulator • 0.38 PREVIEW", id: "taxi") {
            Dashboard().preferredColorScheme(.dark)
        }
        .defaultSize(width: 1180, height: 780)
    }
}

// MARK: - Local Micro-Animation SwiftUI Helpers (v0.38 PREVIEW — Pure Presentation)

private extension UIMotionPolicy {
    var pressAnimation: Animation? {
        allowsMotion ? .easeOut(duration: Self.pressDurationSeconds) : nil
    }
    var selectionAnimation: Animation? {
        allowsMotion ? .easeOut(duration: Self.selectionDurationSeconds) : nil
    }
    var disclosureAnimation: Animation? {
        allowsMotion ? .easeOut(duration: Self.disclosureDurationSeconds) : nil
    }
    var stateTransitionAnimation: Animation? {
        allowsMotion ? .easeOut(duration: Self.stateTransitionDurationSeconds) : nil
    }
    var meterAnimation: Animation? {
        allowsMotion ? .easeInOut(duration: Self.meterDurationSeconds) : nil
    }
    var highlightAnimation: Animation? {
        allowsMotion ? .easeOut(duration: Self.highlightDurationSeconds) : nil
    }
}

private struct UIMotionPolicyKey: EnvironmentKey {
    static let defaultValue = UIMotionPolicy(reduceMotion: false, testMode: false)
}

private extension EnvironmentValues {
    var uiMotionPolicy: UIMotionPolicy {
        get { self[UIMotionPolicyKey.self] }
        set { self[UIMotionPolicyKey.self] = newValue }
    }
}

private struct MetricPulseHighlight: ViewModifier, Animatable {
    var progress: Double
    let active: Bool
    let color: Color
    let cornerRadius: CGFloat
    let maxFillOpacity: Double
    let maxStrokeOpacity: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let intensity = active ? UIMotionPolicy.pulseEnvelope(at: progress) : 0.0
        content
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(color.opacity(maxFillOpacity * intensity))
                    .allowsHitTesting(false)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(color.opacity(maxStrokeOpacity * intensity), lineWidth: 1.5)
                    .allowsHitTesting(false)
            )
    }
}

private struct CalmMeterBar: View {
    @Environment(\.uiMotionPolicy) private var motionPolicy
    let value: Double
    let tint: Color

    var body: some View {
        let fraction = UIMotionPolicy.normalizedMeterFraction(for: value)
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.11))
                Capsule()
                    .fill(tint)
                    .frame(width: fraction > 0 ? max(3, proxy.size.width * fraction) : 0)
                    .animation(motionPolicy.meterAnimation, value: fraction)
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}

private struct PrimaryAction: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.uiMotionPolicy) private var motionPolicy
    func makeBody(configuration: Configuration) -> some View {
        let pressed = isEnabled && configuration.isPressed
        configuration.label.fontWeight(.semibold).foregroundStyle(.black)
            .padding(.horizontal, 16).padding(.vertical, 8)
            .background(gold.opacity(isEnabled ? (pressed ? 0.82 : 1) : 0.4), in: RoundedRectangle(cornerRadius: 8))
            .contentShape(RoundedRectangle(cornerRadius: 8))
            .scaleEffect(motionPolicy.effectivePressScale(isPressed: pressed))
            .animation(motionPolicy.pressAnimation, value: pressed)
    }
}

private struct EndDayAction: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.uiMotionPolicy) private var motionPolicy
    func makeBody(configuration: Configuration) -> some View {
        let pressed = isEnabled && configuration.isPressed
        configuration.label.fontWeight(.semibold).foregroundStyle(.white.opacity(isEnabled ? 1 : 0.45))
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(Color.white.opacity(isEnabled ? (pressed ? 0.22 : 0.14) : 0.06), in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(gold.opacity(isEnabled ? (pressed ? 0.72 : 0.55) : 0.2), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 8))
            .scaleEffect(motionPolicy.effectivePressScale(isPressed: pressed))
            .animation(motionPolicy.pressAnimation, value: pressed)
    }
}

private struct SkipAction: ButtonStyle {
    @Environment(\.uiMotionPolicy) private var motionPolicy
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.fontWeight(.semibold).foregroundStyle(.black)
            .padding(.horizontal, 12).padding(.vertical, 4)
            .background(gold.opacity(configuration.isPressed ? 0.82 : 1), in: RoundedRectangle(cornerRadius: 5))
            .contentShape(RoundedRectangle(cornerRadius: 5))
            .scaleEffect(motionPolicy.effectivePressScale(isPressed: configuration.isPressed))
            .animation(motionPolicy.pressAnimation, value: configuration.isPressed)
    }
}

private struct SubtleShortcut: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.uiMotionPolicy) private var motionPolicy
    func makeBody(configuration: Configuration) -> some View {
        let pressed = isEnabled && configuration.isPressed
        configuration.label
            .font(.caption)
            .foregroundStyle(.secondary.opacity(isEnabled ? 1 : 0.45))
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(Color.white.opacity(isEnabled ? (pressed ? 0.14 : 0.06) : 0.03), in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.white.opacity(isEnabled ? (pressed ? 0.22 : 0.12) : 0.05), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 6))
            .scaleEffect(motionPolicy.effectivePressScale(isPressed: pressed))
            .animation(motionPolicy.pressAnimation, value: pressed)
    }
}

private struct RideOfferAction: ButtonStyle {
    @Environment(\.uiMotionPolicy) private var motionPolicy
    let allowed: Bool
    func makeBody(configuration: Configuration) -> some View {
        let pressed = allowed && configuration.isPressed
        configuration.label
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(allowed ? gold.opacity(pressed ? 0.23 : 0.14) : Color.gray.opacity(0.10), in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(allowed ? gold.opacity(pressed ? 0.72 : 0.45) : Color.white.opacity(0.08), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 8))
            .scaleEffect(motionPolicy.effectivePressScale(isPressed: pressed))
            .animation(motionPolicy.pressAnimation, value: pressed)
            .animation(motionPolicy.selectionAnimation, value: allowed)
    }
}

private struct TactilePlainAction: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.uiMotionPolicy) private var motionPolicy
    func makeBody(configuration: Configuration) -> some View {
        let pressed = isEnabled && configuration.isPressed
        configuration.label
            .opacity(pressed ? 0.84 : 1.0)
            .scaleEffect(motionPolicy.effectivePressScale(isPressed: pressed))
            .animation(motionPolicy.pressAnimation, value: pressed)
    }
}

struct Dashboard: View {
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion

    @State private var session = ActiveGameSession()
    @State private var ui = DashboardPresentation()
    @State private var notice = ""

    @State private var scores = [Score]()
    @State private var rankingError = false

    @State private var weekSim = WeekSimulation(testMode: AppConfig.testMode)
    @State private var mapClock = MapAnimationClock()
    @State private var simTask: Task<Void, Never>?
    @State private var cooldownActive = false
    @State private var cooldownTask: Task<Void, Never>?

    init(
        session: ActiveGameSession = ActiveGameSession(),
        ui: DashboardPresentation = DashboardPresentation(),
        notice: String = "",
        scores: [Score] = [],
        weekSim: WeekSimulation = WeekSimulation(testMode: AppConfig.testMode),
        mapClock: MapAnimationClock = MapAnimationClock()
    ) {
        _session = State(initialValue: session)
        _ui = State(initialValue: ui)
        _notice = State(initialValue: notice)
        _scores = State(initialValue: scores)
        _weekSim = State(initialValue: weekSim)
        _mapClock = State(initialValue: mapClock)
    }

    var g: Game { session.game }
    var finalResult: Result? { session.finalResult }
    var saved: Bool { session.finalResultSaved }
    var saveError: String? { session.finalResultSaveError }
    var busy: Bool { weekSim.isSimulating || session.isBlockedByStartup }
    var simLocked: Bool { busy || cooldownActive }
    var reduceMotion: Bool { systemReduceMotion || AppConfig.reduceMotionOverride }
    var motionPolicy: UIMotionPolicy { UIMotionPolicy(reduceMotion: reduceMotion, testMode: AppConfig.testMode || weekSim.durationSeconds == 0) }
    var now: Double { ProcessInfo.processInfo.systemUptime }

    // MARK: - Simulation & Session Lifecycle

    func armCooldown() {
        guard weekSim.cooldownSeconds > 0 else { return }
        cooldownActive = true
        cooldownTask?.cancel()
        let delay = UInt64((weekSim.cooldownSeconds * 1_000_000_000).rounded())
        cooldownTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: delay)
            guard !Task.isCancelled else { return }
            cooldownActive = false
            cooldownTask = nil
        }
    }

    func cancelSimulation() {
        simTask?.cancel()
        simTask = nil
        cooldownTask?.cancel()
        cooldownTask = nil
        cooldownActive = false
        mapClock.stop()
        weekSim.cancel()
    }

    func requestNewGame() {
        guard !weekSim.isSimulating else { return }
        if session.requiresConfirmationForNewGame {
            ui.showNewGameConfirm = true
        } else {
            restart(confirmed: true)
        }
    }

    func restart(confirmed: Bool) {
        cancelSimulation()
        guard session.startNewGame(confirmed: confirmed) else {
            ui.showNewGameConfirm = false
            return
        }
        ui.resetForNewGame()
        notice = ""
        scores = []
        rankingError = false
    }

    func reloadScores() {
        do {
            scores = try Score.load(in: session.resultsFolder)
            rankingError = false
        } catch {
            rankingError = true
        }
    }

    func saveResult() {
        let wasDone = g.done
        if session.retrySaveFinalResult() {
            if g.done && !wasDone {
                ui.syncForYearComplete(game: g)
            }
            if session.finalResultSaved {
                reloadScores()
            }
        }
    }

    @discardableResult
    func mutateGame(_ action: (inout Game) -> Void) -> Bool {
        guard !busy else { return false }
        let before = DashboardActionSnapshot(game: g)
        let committed = session.apply(action)
        if committed {
            let after = DashboardActionSnapshot(game: g)
            ui.feedback.recordCommittedChange(from: before, to: after, allowsMotion: motionPolicy.allowsMotion)
        }
        return committed
    }

    func run(_ action: (inout Game) -> Void) {
        guard !busy else { return }
        let wasDone = g.done
        let count = g.traces.count
        let before = DashboardActionSnapshot(game: g)
        guard session.apply(action) else { return }
        let after = DashboardActionSnapshot(game: g)
        ui.feedback.recordCommittedChange(from: before, to: after, allowsMotion: motionPolicy.allowsMotion)
        let exhausted = g.traces.dropFirst(count).filter { $0.reason == .exhausted }
        notice = exhausted.isEmpty ? "" : "Energy depleted. Shift ended: " +
            exhausted.map { Game.days[$0.day] + " after " + time($0.minutes) }.joined(separator: ", ")
        if g.done && !wasDone {
            mapClock.stop()
            ui.syncForYearComplete(game: g)
            if session.finalResultSaved {
                reloadScores()
            }
        }
    }

    func startWeekSimulation() {
        guard !session.isBlockedByStartup else { return }
        let startTime = now
        switch weekSim.begin(canSimulate: !g.done, now: startTime) {
        case .ignored:
            return
        case .immediate:
            mapClock.stop()
            run { $0.simulateWeek() }
        case .waiting(let token):
            mapClock.start(token: token, now: startTime)
            simTask?.cancel()
            simTask = Task { @MainActor in
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    guard !Task.isCancelled else { return }
                    if weekSim.tick(token: token, now: now) {
                        simTask = nil
                        mapClock.stop()
                        armCooldown()
                        run { $0.simulateWeek() }
                        return
                    }
                }
            }
        }
    }

    func skipWeekSimulation() {
        guard !session.isBlockedByStartup, weekSim.skip(now: now) else { return }
        simTask?.cancel()
        simTask = nil
        mapClock.stop()
        armCooldown()
        run { $0.simulateWeek() }
    }

    // MARK: - Formatting & Read-Only Helpers

    var restTitle: String {
        if g.day < 6 { return "Rest & next day" }
        return g.week == 52 ? "Finish year" : "Rest & start next week"
    }

    var serviceTitle: String {
        if g.day < 6 { return "Complete service & next day" }
        return g.week == 52 ? "Complete service & finish year" : "Complete service & next week"
    }

    var serviceCostShort: String {
        g.activeServiceCostGrosz == 0 ? "0 PLN (incl.)" : "\(g.activeServiceCostGrosz / 100) PLN"
    }

    var netCarValueColor: Color {
        switch g.activeFinancing {
        case .rental: return .secondary
        case .owned, .loan:
            if g.netCarValueGrosz < 0 { return .orange }
            if g.netCarValueGrosz > 0 { return .mint }
            return .secondary
        }
    }

    var carAssetSummaryText: String {
        switch g.activeFinancing {
        case .owned: return "\(money(g.netCarValueGrosz)) (\(number(g.activeCarResaleRatePercent, 1))% · \(number(g.activeCarOdometerKm, 1)) km)"
        case .rental: return "0.00 PLN (rental)"
        case .loan: return "\(money(g.netCarValueGrosz)) (mkt \(money(g.carMarketValueGrosz)))"
        }
    }

    func financingTerms(_ financing: VehicleFinancing) -> String {
        switch financing {
        case .owned: return "Own car"
        case .rental: return "Rent \(Vehicle.rentalGrosz / 100)/shift"
        case .loan: return "Loan \(Vehicle.installmentGrosz / 100)/mo"
        }
    }

    func vehicleHelp(_ option: Vehicle) -> String {
        switch option {
        case .easy: return "Start: Own Yaris Basic (100%) · No financing · Insurance 200 PLN/mo (Corolla 250, Camry 300) · Service 600 PLN (900/1200) · Post-start rules depend only on active financing & car"
        case .medium: return "Start: Rental Corolla Comfort (105%) · \(Vehicle.rentalGrosz / 100) PLN/shift · Insurance & service included (0 separate) · Can end rental and buy Yaris/Corolla/Camry for cash at month start"
        case .hard: return "Start: Loan Camry Premium (110%) · 95,000 PLN principal (0% simplified), \(Vehicle.installmentGrosz / 100) PLN/mo installment, voluntary prepayments on month day 1 · Insurance \(Vehicle.hardInsuranceGrosz / 100) PLN/mo · Service \(Vehicle.hardServiceGrosz / 100) PLN · Switches to Owned on full payoff"
        }
    }

    var activeVehicleHelp: String {
        switch g.activeFinancing {
        case .owned:
            return "Starting level: \(g.vehicle.rawValue) (ranking) · Active financing: Owned (0 PLN/mo) · \(g.activeCar.rawValue) (\(g.activeCar.tariff) \(g.activeCar.farePercent)%) · Insurance \(g.activeMonthlyInsuranceGrosz / 100) PLN/mo · Service \(g.activeServiceCostGrosz / 100) PLN"
        case .rental:
            return "Starting level: \(g.vehicle.rawValue) (ranking) · Active financing: Rental (\(Vehicle.rentalGrosz / 100) PLN/shift) · \(g.activeCar.rawValue) (\(g.activeCar.tariff) \(g.activeCar.farePercent)%) · Insurance & service included (0 PLN)"
        case .loan:
            return "Starting level: \(g.vehicle.rawValue) (ranking) · Active financing: Loan · Balance \(money(g.loanBalanceGrosz)) · Installment \(money(g.currentMonthLoanInstallmentCapGrosz))/mo (\(Rules.loanInterestRatePercent)% simplified) · \(g.activeCar.rawValue) (\(g.activeCar.tariff) \(g.activeCar.farePercent)%) · Insurance \(g.activeMonthlyInsuranceGrosz / 100) PLN/mo · Service \(g.activeServiceCostGrosz / 100) PLN"
        }
    }

    var vehicleButtonHasWarning: Bool {
        !g.done && (g.isServiceToday || g.servicePending || g.wearPercent >= 90)
    }

    var vehicleButtonHasReadyAction: Bool {
        !g.done && (g.hasAffordableUpgradeNow || g.hasLoanPrepaymentAvailableNow)
    }

    // MARK: - Main Screen: Header

    func header(width: CGFloat) -> some View {
        let compact = width < 1040
        return HStack(spacing: compact ? 8 : 12) {
            HStack(spacing: 9) {
                Text("TAXI")
                    .font(.title3.bold().italic())
                    .foregroundColor(.black)
                    .padding(.horizontal, 7).padding(.vertical, 5)
                    .background(gold, in: RoundedRectangle(cornerRadius: 6))
                VStack(alignment: .leading, spacing: 1) {
                    Text(g.done ? "Year summary" : Game.days[g.day])
                        .font(.headline.bold())
                    Text("\(Season.monthName(g.monthIndex + 1)) \(g.monthIndex + 1)/12 · W\(g.week)/52")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .frame(minWidth: compact ? 165 : 190, alignment: .leading)

            HStack(spacing: 6) {
                if g.canSetVehicle {
                    ForEach(Vehicle.allCases, id: \.self) { option in
                        let isSelected = g.vehicle == option
                        Button {
                            guard !busy else { return }
                            mutateGame { $0.setVehicle(option) }
                        } label: {
                            Text(compact ? option.rawValue : "\(option.rawValue) · \(financingTerms(option.startingFinancing))")
                                .font(.caption.bold())
                                .padding(.vertical, 5).padding(.horizontal, compact ? 8 : 9)
                                .foregroundColor(isSelected ? .black : .primary)
                                .background(isSelected ? gold : Color.white.opacity(0.11), in: RoundedRectangle(cornerRadius: 6))
                                .contentShape(RoundedRectangle(cornerRadius: 6))
                                .animation(motionPolicy.selectionAnimation, value: isSelected)
                        }
                        .buttonStyle(TactilePlainAction())
                        .disabled(busy)
                        .accessibilityValue(isSelected ? "Selected" : "")
                        .help(vehicleHelp(option))
                    }
                } else {
                    Label("\(g.vehicle.rawValue) · \(financingTerms(g.activeFinancing))", systemImage: "lock.fill")
                        .font(.caption.bold())
                        .padding(.horizontal, 9).padding(.vertical, 5)
                        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 6))
                        .lineLimit(1)
                        .help(activeVehicleHelp)
                }

                Spacer(minLength: 4)

                Button { ui.openFinances() } label: {
                    Label("Finances", systemImage: "chart.bar.doc.horizontal")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered).controlSize(.small)
                .disabled(session.isBlockedByStartup)
                .help("Open full financial breakdown, taxes, monthly/weekly reports and transaction ledgers")

                Button { ui.openVehicle() } label: {
                    HStack(spacing: 4) {
                        Label("Vehicle", systemImage: "car.side")
                            .font(.caption.weight(.semibold))
                        if vehicleButtonHasWarning {
                            Circle().fill(Color.orange).frame(width: 6, height: 6)
                        } else if vehicleButtonHasReadyAction {
                            Circle().fill(gold).frame(width: 6, height: 6)
                        }
                    }
                }
                .buttonStyle(.bordered).controlSize(.small)
                .disabled(session.isBlockedByStartup)
                .help("Open vehicle details: odometer, wear, service schedule, valuation, loan & car market")
            }
            .frame(maxWidth: .infinity)

            VStack(alignment: .trailing, spacing: 2) {
                if !g.done {
                    HStack(spacing: 6) {
                        Label(g.today.weather.rawValue, systemImage: g.today.weather.symbol)
                            .font(.caption.bold())
                        Text("·").foregroundStyle(.secondary)
                        Text("Demand \(g.todayDemand)%")
                            .font(.caption.bold()).foregroundStyle(gold)
                        if g.todaySurge > 0 {
                            Text("+\(g.todaySurge)%")
                                .font(.caption2.bold())
                                .foregroundStyle(.black)
                                .padding(.horizontal, 4).padding(.vertical, 1)
                                .background(gold, in: RoundedRectangle(cornerRadius: 4))
                                .help("High-demand surge adds +\(g.todaySurge)% to class-adjusted fares today.")
                        }
                    }
                    .lineLimit(1)

                    if let s = g.shift {
                        let ridesToday = g.log.filter { $0.week == g.week && $0.day == g.day }.count
                        Text("\(s.name) \(time(g.clock)) · \(time(g.elapsed))/\(time(g.shiftLimit)) · \(ridesToday) rides")
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    } else if g.isServiceToday {
                        Label("Mandatory Service Day", systemImage: "wrench.and.screwdriver.fill")
                            .font(.caption.bold()).foregroundStyle(.orange).lineLimit(1)
                    } else {
                        let baseOcc = Double(min(100, g.todayDemand))
                        let effOcc = g.todayEffectiveOccupancy
                        let occColor: Color = effOcc > baseOcc + 1e-9 ? .mint : (effOcc < baseOcc - 1e-9 ? .orange : .secondary)
                        Text("Eff. occupancy \(number(effOcc, 1))%")
                            .font(.caption).foregroundStyle(occColor).lineLimit(1)
                            .help("Effective occupancy modifies ride wait time from Demand and driver rating (4.2 neutral). Raw Demand remains the sole source of surge.")
                    }
                } else {
                    Text("Final rating \(number(g.rating, 2)) / 5")
                        .font(.caption.bold()).foregroundStyle(gold)
                    Text("\(g.finishedShifts) shifts · \(number(g.odometerKm, 1)) km")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .frame(minWidth: compact ? 205 : 235, alignment: .trailing)
        }
        .frame(height: 44)
    }

    // MARK: - Main Screen: Player Panel (Left — Symmetric with Weekly Calendar)

    func meter(_ name: String, _ value: Double, _ tint: Color, _ label: String? = nil) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                Text(name).font(.caption).foregroundStyle(.secondary)
                Spacer(minLength: 2)
                Text(number(value, 1) + "%").font(.caption.bold()).foregroundStyle(tint)
            }
            CalmMeterBar(value: value, tint: tint)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(label ?? name)
        .accessibilityValue(number(value) + "%")
    }

    func tierButton(_ title: String, _ field: WritableKeyPath<Lifestyle, Tier>?, _ tier: Tier) -> some View {
        let food = field == \Lifestyle.food
        let selected = field.map { g.lifestyle[keyPath: $0] } ?? g.housing
        let price = field == nil ? tier.housingPlan.grosz : (food ? tier.foodPlan.grosz : tier.entertainmentPlan.grosz)
        let unit = field == nil ? "per game month" : "per day"
        let hint = field == nil
            ? "Sleep quality affects overnight energy and fatigue relief. Choose before each month starts."
            : (food ? "Base energy restored after work" : "Fatigue relief after work and on days off")
        let active = selected == tier
        let amount = String(price / 100)
        let background: Color = active ? gold : Color.white.opacity(0.10)
        let enabled = !busy && (field == nil ? g.canSetHousing : g.canSetLifestyle)
        return Button {
            guard !busy else { return }
            guard let field else { mutateGame { $0.setHousing(tier) }; return }
            var choice = g.lifestyle
            choice[keyPath: field] = tier
            mutateGame { $0.setLifestyle(choice) }
        } label: {
            Text(amount).bold().frame(maxWidth: .infinity, minHeight: 20)
                .foregroundStyle(active ? Color.black : Color.white)
                .background(background, in: RoundedRectangle(cornerRadius: 4))
                .contentShape(Rectangle())
                .animation(motionPolicy.selectionAnimation, value: active)
        }
        .buttonStyle(TactilePlainAction())
        .disabled(!enabled)
        .accessibilityLabel("\(title) \(tier.rawValue) \(amount) PLN \(unit)")
        .accessibilityValue(active ? "Selected" : "")
        .help(tier.rawValue + " · " + hint)
    }

    func tierColumn(_ title: String, _ field: WritableKeyPath<Lifestyle, Tier>) -> some View {
        let food = field == \Lifestyle.food
        let selected = g.lifestyle[keyPath: field]
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Text(title).bold()
                Spacer(minLength: 2)
                Text(food ? "+\(Int(selected.foodPlan.energy))" : "\(Int(selected.entertainmentPlan.relief * 100))%")
                    .foregroundStyle(.mint)
            }.font(.caption)
            HStack(spacing: 4) {
                ForEach(Tier.allCases, id: \.self) { tier in
                    tierButton(title, field, tier)
                }
            }.font(.caption)
        }
    }

    var housingRow: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text("Housing · PLN/mo").bold()
                if !g.canSetHousing { Image(systemName: "lock.fill").font(.caption2).foregroundStyle(.secondary) }
                Spacer()
                Text(number(100 * g.housing.housingPlan.quality, g.housing == .standard ? 1 : 0) + "% sleep")
                    .foregroundStyle(.mint)
            }.font(.caption)
            HStack(spacing: 4) {
                ForEach(Tier.allCases, id: \.self) { tier in
                    tierButton("Housing", nil, tier)
                }
            }.font(.caption)
        }
    }

    func player(width: CGFloat) -> some View {
        let compact = width < 365
        let cash = g.disposableBalanceGrosz
        let monthCash = g.month.living?.disposableBalanceGrosz ?? 0
        let estSleep = Rules.sleepRecovery(g.fatigue, food: g.lifestyle.food, housing: g.housing)
        let ratingColor: Color = g.rating > Rules.neutralRating ? .mint : (g.rating < Rules.neutralRating ? .orange : gold)

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Player", systemImage: "person.fill").font(.headline)
                Spacer()
                if !g.done {
                    Text(g.canSetLifestyle ? "W\(g.week) · Budget open" : "W\(g.week)")
                        .font(.caption)
                        .foregroundStyle(g.canSetLifestyle ? gold : .secondary)
                }
            }

            // Hero Cash Card — always visible at a glance
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Cash").font(.caption).foregroundStyle(.secondary)
                    Text(money(cash))
                        .font(.title3.bold())
                        .foregroundStyle(cash < 0 ? Color.orange : gold)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 2) {
                    if !g.done {
                        Text("Month \(money(monthCash))")
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Button { ui.openFinances() } label: {
                        Text("Finances ▸").font(.caption.weight(.semibold)).foregroundStyle(gold)
                    }
                    .buttonStyle(.plain)
                    .disabled(session.isBlockedByStartup)
                    .help("View full income, costs, taxes and period reports")
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 8)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.white.opacity(0.08), lineWidth: 1))
            .modifier(MetricPulseHighlight(
                progress: Double(ui.feedback.cashPulseCount),
                active: ui.feedback.cashDirection != .none && motionPolicy.allowsMotion,
                color: ui.feedback.cashDirection == .negative ? .orange : .mint,
                cornerRadius: 8,
                maxFillOpacity: UIMotionPolicy.highlightMaxFillOpacity,
                maxStrokeOpacity: UIMotionPolicy.highlightMaxStrokeOpacity
            ))
            .animation(motionPolicy.highlightAnimation, value: ui.feedback.cashPulseCount)

            // Core Vitals: Energy & Long-term Fatigue
            HStack(spacing: 10) {
                meter("Energy", g.energy, gold)
                meter(compact ? "Fatigue" : "Long-term fatigue", g.fatigue, .orange, "Long-term fatigue")
            }

            // Reputation & Sleep Recovery
            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    Image(systemName: "star.fill").font(.caption).foregroundStyle(ratingColor)
                    Text("Rating").font(.caption).foregroundStyle(.secondary)
                    Text("\(number(g.rating, 2)) / 5").font(.caption.bold()).foregroundStyle(ratingColor)
                }
                .padding(.horizontal, 4).padding(.vertical, 2)
                .modifier(MetricPulseHighlight(
                    progress: Double(ui.feedback.ratingPulseCount),
                    active: ui.feedback.ratingDirection != .none && motionPolicy.allowsMotion,
                    color: ui.feedback.ratingDirection == .negative ? .orange : .mint,
                    cornerRadius: 5,
                    maxFillOpacity: UIMotionPolicy.highlightMaxFillOpacity,
                    maxStrokeOpacity: UIMotionPolicy.highlightMaxStrokeOpacity
                ))
                .animation(motionPolicy.highlightAnimation, value: ui.feedback.ratingPulseCount)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Driver rating")
                .accessibilityValue("\(number(g.rating, 2)) out of 5")
                .help("Driver rating (1–5, neutral 4.2, max 4.8). Updates once after shifts with ≥1 ride from pre-sleep fatigue and adjusts effective occupancy & ride wait times.")

                Spacer(minLength: 4)

                if !g.done {
                    Text("Sleep +\(number(estSleep, 1))")
                        .font(.caption.bold()).foregroundStyle(.mint)
                        .help("Estimated overnight energy recovery after work based on current fatigue, food and housing.")
                }
            }

            Divider()

            if !g.done {
                // Collapsible Living & Sleep controls (pure presentation toggle — zero engine mutation)
                VStack(alignment: .leading, spacing: 6) {
                    Button {
                        ui.toggleLivingControls()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "chevron.right")
                                .font(.caption2.bold()).foregroundStyle(.secondary)
                                .rotationEffect(.degrees(ui.showLivingControls ? 90 : 0))
                                .animation(motionPolicy.disclosureAnimation, value: ui.showLivingControls)
                            Text("Living")
                                .font(.caption.bold())
                            Text("\(DashboardProjection.shortTierLabel(g.housing)) · \(DashboardProjection.shortTierLabel(g.lifestyle.food)) · \(DashboardProjection.shortTierLabel(g.lifestyle.entertainment))")
                                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            if !g.canSetLifestyle {
                                Image(systemName: "lock.fill").font(.caption2).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 4)
                            Text("\(g.plannedCosts / 100)/mo")
                                .font(.caption).foregroundStyle(.secondary)
                            Text(ui.showLivingControls ? "Hide" : (g.canSetLifestyle ? "Edit" : "Show"))
                                .font(.caption2.bold())
                                .foregroundStyle(g.canSetLifestyle && !ui.showLivingControls ? gold : .secondary)
                        }
                        .padding(.horizontal, 8).padding(.vertical, 6)
                        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 7))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(TactilePlainAction())
                    .accessibilityLabel("Living and sleep budget")
                    .accessibilityValue(ui.showLivingControls ? "Expanded" : "Collapsed")
                    .help("Show or hide monthly Housing and weekly Food & Entertainment choices (pure view toggle).")

                    if ui.showLivingControls {
                        VStack(alignment: .leading, spacing: 5) {
                            housingRow
                            HStack(spacing: 8) {
                                tierColumn("Food", \.food)
                                tierColumn("Leisure", \.entertainment)
                            }
                        }
                        .padding(.horizontal, 4)
                        .transition(motionPolicy.allowsMotion ? .opacity.combined(with: .move(edge: .top)) : .identity)
                    } else if g.loanBalanceGrosz > 0 {
                        Button { ui.openVehicle() } label: {
                            HStack(spacing: 6) {
                                Text("Loan balance").font(.caption).foregroundStyle(.secondary)
                                Spacer()
                                Text(money(g.loanBalanceGrosz)).font(.caption.bold()).foregroundStyle(.orange)
                                Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 8).padding(.vertical, 5)
                            .background(Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(TactilePlainAction())
                        .disabled(session.isBlockedByStartup)
                        .transition(motionPolicy.allowsMotion ? .opacity : .identity)
                        .help("Open Vehicle details to inspect loan terms, net car value and prepayment eligibility.")
                    } else if g.estimatedMonthTaxGrosz > 0 {
                        Button { ui.openFinances(tab: .overview) } label: {
                            HStack(spacing: 6) {
                                Text("Est. month tax (12%)").font(.caption).foregroundStyle(.secondary)
                                Spacer()
                                Text(money(g.estimatedMonthTaxGrosz)).font(.caption.bold()).foregroundStyle(.orange)
                                Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 8).padding(.vertical, 5)
                            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(TactilePlainAction())
                        .disabled(session.isBlockedByStartup)
                        .transition(motionPolicy.allowsMotion ? .opacity : .identity)
                        .help("Current month 12% tax preview — settled once at month end, not deducted from Cash yet.")
                    }
                }
                .clipped()
                .animation(motionPolicy.disclosureAnimation, value: ui.showLivingControls)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Year complete").font(.callout.bold())
                    Text("\(g.finishedShifts) shifts · \(time(g.totalMinutes)) h · \(number(g.odometerKm, 1)) km")
                        .font(.caption).foregroundStyle(.secondary)
                    Text("Services \(g.serviceRecords.count) (\(money(g.year.serviceGrosz ?? 0))) · Tax \(money(g.year.taxGrosz ?? 0))")
                        .font(.caption).foregroundStyle(.secondary)
                    if g.servicePending {
                        Text("Service pending after year end").font(.caption.bold()).foregroundStyle(.orange)
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, compact ? 10 : 12).padding(.vertical, 10)
        .frame(minWidth: width, maxWidth: width, maxHeight: .infinity, alignment: .topLeading)
        .background(panelBg, in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Main Screen: Rides & Central Primary Actions

    var rides: some View {
        let alerts = DashboardProjection.mainAlerts(for: g)
        let showInlineAlerts = alerts.filter { $0.kind != .serviceToday }

        return VStack(spacing: 8) {
            HStack {
                Label("Rides", systemImage: "car.fill").font(.headline)
                Spacer()
                Text("\(g.activeCar.rawValue) · \(g.activeCar.tariff) (\(g.activeCar.farePercent)%)")
                    .font(.caption.bold()).foregroundStyle(gold)
                    .lineLimit(1).minimumScaleFactor(0.85)
            }

            // Compact Vehicle Summary Strip (1 line — full vehicle details on demand!)
            Button { ui.openVehicle() } label: {
                HStack(spacing: 5) {
                    Text(g.activeFinancing.rawValue)
                        .font(.caption2.bold())
                        .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(
                            (g.activeFinancing != g.vehicle.startingFinancing ? Color.mint : Color.white).opacity(0.14),
                            in: RoundedRectangle(cornerRadius: 4)
                        )
                        .foregroundStyle(g.activeFinancing != g.vehicle.startingFinancing ? Color.mint : Color.primary)
                    Text("Wear \(number(g.wearPercent, 0))%")
                        .font(.caption)
                        .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                        .foregroundStyle(g.wearPercent >= 90 || g.servicePending || g.isServiceToday ? Color.orange : Color.secondary)
                    Text("·").foregroundStyle(.secondary)
                    Text(g.isServiceToday || g.servicePending
                         ? "Svc \(DashboardProjection.nextServiceDayText(for: g))"
                         : "Svc \(number(g.remainingToServiceKm, 0)) km")
                        .font(.caption)
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .foregroundStyle(g.isServiceToday || g.servicePending ? Color.orange : Color.secondary)
                    Spacer(minLength: 2)
                    Text("Vehicle ▸")
                        .font(.caption2.bold()).foregroundStyle(.secondary)
                        .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                }
                .padding(.horizontal, 8).padding(.vertical, 6)
                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 7))
                .contentShape(Rectangle())
            }
            .buttonStyle(TactilePlainAction())
            .disabled(session.isBlockedByStartup)
            .help("Active car: \(g.activeCar.rawValue) (\(g.activeCar.tariff) \(g.activeCar.farePercent)%) · Odo \(number(g.activeCarOdometerKm, 1)) km · Click to inspect financing, service, valuation & market.")

            // Important Warnings & Ready Action Pills — ALWAYS visible even when details are collapsed!
            if !showInlineAlerts.isEmpty {
                VStack(spacing: 4) {
                    ForEach(showInlineAlerts) { alert in
                        switch alert.kind {
                        case .carMarketReady:
                            Button { ui.openCarMarket(for: g) } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: g.activeFinancing == .rental ? "cart.fill" : "arrow.up.circle.fill")
                                        .foregroundStyle(gold)
                                    Text(alert.title).font(.caption.bold()).foregroundStyle(gold)
                                    Spacer(minLength: 2)
                                    Text("Open ▸").font(.caption2.bold()).foregroundStyle(gold)
                                }
                                .padding(.horizontal, 8).padding(.vertical, 5)
                                .background(gold.opacity(0.12), in: RoundedRectangle(cornerRadius: 7))
                                .overlay(RoundedRectangle(cornerRadius: 7).stroke(gold.opacity(0.45), lineWidth: 1))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(TactilePlainAction())
                            .disabled(busy)
                            .help(alert.detail)

                        case .loanPrepayReady:
                            Button { ui.openLoanRepayment(for: g) } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "banknote.fill").foregroundStyle(gold)
                                    Text(alert.title).font(.caption.bold()).foregroundStyle(gold)
                                    Spacer(minLength: 2)
                                    Text("Open ▸").font(.caption2.bold()).foregroundStyle(gold)
                                }
                                .padding(.horizontal, 8).padding(.vertical, 5)
                                .background(gold.opacity(0.12), in: RoundedRectangle(cornerRadius: 7))
                                .overlay(RoundedRectangle(cornerRadius: 7).stroke(gold.opacity(0.45), lineWidth: 1))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(TactilePlainAction())
                            .disabled(busy)
                            .help(alert.detail)

                        case .servicePending, .serviceSoon, .serviceToday:
                            HStack(spacing: 6) {
                                Image(systemName: "wrench.and.screwdriver.fill").foregroundStyle(.orange)
                                Text(alert.title).font(.caption.bold()).foregroundStyle(.orange)
                                Spacer(minLength: 2)
                                Text(alert.kind == .servicePending ? "Mandatory" : serviceCostShort)
                                    .font(.caption2).foregroundStyle(.orange.opacity(0.9))
                            }
                            .padding(.horizontal, 8).padding(.vertical, 5)
                            .background(Color.orange.opacity(0.13), in: RoundedRectangle(cornerRadius: 7))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.orange.opacity(0.45), lineWidth: 1))
                            .help(alert.detail)
                        }
                    }
                }
            }

            Spacer(minLength: 0)

            // Central Primary Gameplay Actions
            ZStack {
                if let s = g.shift {
                    let batch = g.seed
                    VStack(spacing: 6) {
                        ForEach(Array(g.offers.enumerated()), id: \.offset) { i, r in
                            let allowed = !busy && g.canDrive(i)
                            let directCost = DashboardProjection.rideDirectCostGrosz(ride: r)
                            let net = DashboardProjection.rideNetGrosz(ride: r)
                            let energyCost = DashboardProjection.rideEnergyCost(ride: r, shift: s)

                            Button { run { $0.drive(i, batch: batch) } } label: {
                                VStack(spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text("\(r.time) min · \(number(r.km, 1)) km").font(.callout.bold())
                                        Spacer(minLength: 4)
                                        Text(money(r.fare)).font(.callout.bold())
                                    }
                                    HStack(spacing: 6) {
                                        Text("Wait \(r.wait)m · Cost \(money(directCost)) · −\(number(energyCost, 1))% E")
                                            .font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.85)
                                        Spacer(minLength: 4)
                                        Text(g.canDrive(i) ? "Drive →" : "Won’t fit")
                                            .font(.caption2.bold())
                                            .foregroundColor(allowed ? gold : .secondary)
                                    }
                                }
                            }
                            .buttonStyle(RideOfferAction(allowed: allowed))
                            .disabled(!allowed)
                            .keyboardShortcut(!busy && i == g.firstAvailable ? KeyboardShortcut(.return, modifiers: .command) : nil)
                            .help(g.canDrive(i)
                                  ? "Drive \(r.minutes) min + wait \(r.wait) min · Fare \(money(r.fare)) − Fuel \(money(r.fuel)) − Corp. fee \(money(r.fee)) = Net \(money(net)) · Energy −\(number(energyCost, 1))%"
                                  : "Not enough remaining shift time or energy")
                        }

                        Button("End day · Wait \(g.shiftLimit - g.elapsed) min") { run { $0.finish() } }
                            .buttonStyle(EndDayAction())
                            .disabled(busy)
                            .help("End today's shift and wait remaining time")
                    }
                    .transition(motionPolicy.allowsMotion ? .opacity : .identity)
                } else if g.isServiceToday {
                    VStack(spacing: 8) {
                        Label("Service Day", systemImage: "wrench.and.screwdriver.fill")
                            .font(.title3.bold()).foregroundStyle(.orange)
                        Text(g.activeServiceCostGrosz > 0
                             ? "Mandatory · \(money(g.activeServiceCostGrosz)) · No driving"
                             : "Mandatory · Included in rental (0 PLN) · No driving")
                            .font(.callout.bold()).foregroundStyle(.orange.opacity(0.95))
                        Text("Rests like Day off · Resets 15,000 km counter")
                            .font(.caption).foregroundStyle(.secondary)
                        Button(serviceTitle) { run { $0.completeServiceDay() } }
                            .buttonStyle(PrimaryAction())
                            .disabled(busy)
                            .keyboardShortcut(!busy ? KeyboardShortcut(.return, modifiers: .command) : nil)
                            .help("Complete mandatory Service Day without driving (⌘ Return)")
                    }
                    .transition(motionPolicy.allowsMotion ? .opacity : .identity)
                } else if let s = g.plan[g.day].shift {
                    VStack(spacing: 8) {
                        Text(s.name + " shift").font(.title3.bold())
                        Text("\(time(s.start * 60)) – \(time(s.start * 60 + s.availableMinutes(energy: g.energy)))")
                            .font(.callout).foregroundStyle(.secondary)
                        Button("Start today's shift") { run { $0.startToday() } }
                            .buttonStyle(PrimaryAction())
                            .disabled(busy)
                            .keyboardShortcut(!busy ? KeyboardShortcut(.return, modifiers: .command) : nil)
                            .help("Start today's shift (⌘ Return)")
                    }
                    .transition(motionPolicy.allowsMotion ? .opacity : .identity)
                } else {
                    VStack(spacing: 8) {
                        Text("Day off").font(.title3.bold())
                        Button(restTitle) { run { $0.simulateDay() } }
                            .buttonStyle(PrimaryAction())
                            .disabled(busy)
                            .keyboardShortcut(!busy ? KeyboardShortcut(.return, modifiers: .command) : nil)
                        if g.day < 6 && g.plan[g.day...].allSatisfy({ $0 == .off }) {
                            Button(g.week == 52 ? "Finish year" : "Finish week") { startWeekSimulation() }
                                .buttonStyle(SubtleShortcut())
                                .disabled(simLocked)
                            Text("Rest for all remaining days this week.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .transition(motionPolicy.allowsMotion ? .opacity : .identity)
                }
            }
            .animation(motionPolicy.stateTransitionAnimation, value: DashboardProjection.ridesVisualPhase(for: g))

            Spacer(minLength: 0)
        }
        .multilineTextAlignment(.center)
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background((g.isServiceToday ? Color.orange : gold).opacity(0.065), in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Main Screen: Weekly Calendar (Right — Symmetric with Player)

    func slot(_ index: Int, _ choice: Choice, _ width: CGFloat) -> some View {
        let selected = g.plan[index] == choice
        let enabled = !busy && g.canPlan(choice, on: index)
        return Button {
            guard !busy else { return }
            mutateGame { $0.setPlan(choice, on: index) }
        } label: {
            Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(selected ? gold : .white.opacity(enabled ? 0.53 : 0.16))
                .frame(width: width, height: 22)
                .background(selected ? gold.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 5))
                .contentShape(Rectangle())
                .animation(motionPolicy.selectionAnimation, value: selected)
        }
        .buttonStyle(TactilePlainAction())
        .accessibilityLabel(Game.days[index] + " " + choice.rawValue)
        .accessibilityValue(selected ? "Selected" : "")
        .disabled(!enabled)
    }

    func dayRow(_ i: Int, compact: Bool) -> some View {
        let weather = g.shownWeather(i)
        let current = i == g.day
        let isService = g.plan[i] == .service
        let slotW: CGFloat = compact ? 38 : 50
        return GridRow {
            HStack(spacing: 3) {
                Text(String(Game.days[i].prefix(3))).fontWeight(current ? .bold : .regular)
                if current { Text("Today").font(.caption2.bold()) }
                if !g.editable(i) { Image(systemName: "lock.fill").font(.caption2) }
            }
            .frame(width: compact ? 70 : 76, alignment: .leading)
            .foregroundColor(isService ? .orange : (current ? gold : .white))
            .gridColumnAlignment(.leading)

            if isService {
                Label(compact ? "Service" : "Service Day", systemImage: "wrench.and.screwdriver.fill")
                    .font(.caption2.bold())
                    .foregroundStyle(.orange)
                    .frame(width: slotW * 3 + (compact ? 0 : 8), height: 22)
                    .background(Color.orange.opacity(0.16), in: RoundedRectangle(cornerRadius: 5))
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.orange.opacity(0.45), lineWidth: 1))
                    .gridCellColumns(3)
                    .help("Mandatory Service Day (every 15,000 km) — no driving, rests like Day off.")
            } else {
                slot(i, .morning, slotW)
                slot(i, .evening, slotW)
                slot(i, .off, slotW)
            }

            HStack(spacing: 4) {
                Image(systemName: weather.symbol).frame(width: compact ? 14 : 16)
                Text(weather.rawValue)
            }
            .frame(width: compact ? 48 : 60, alignment: .leading)
            .gridColumnAlignment(.leading)
            .help(i > g.day ? "Forecast" : "Actual weather")

            Text(g.shownDemand(i))
                .font((compact ? Font.caption2 : Font.caption).monospacedDigit())
                .foregroundColor(current ? gold : .secondary)
        }
        .font(compact ? .caption : .callout)
        .lineLimit(1)
        .opacity(i < g.day ? 0.72 : 1)
    }

    func planner(width: CGFloat) -> some View {
        let compact = width < 365
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("Weekly Calendar", systemImage: "calendar").font(.headline)
                Spacer()
                Text("Planned \(g.planned)/5 · Worked \(g.worked)")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Grid(horizontalSpacing: compact ? 3 : 4, verticalSpacing: 2) {
                GridRow {
                    Text("Day").gridColumnAlignment(.leading)
                    Text("AM").help("Morning shift")
                    Text("PM").help("Evening shift")
                    Text("Off").help("Day off")
                    Text("Weather").gridColumnAlignment(.leading)
                    Text("Demand")
                }.font(.caption.bold()).foregroundStyle(.secondary)
                ForEach(0..<7, id: \.self) { i in dayRow(i, compact: compact) }
            }
            Spacer(minLength: 0)
            Divider()
            HStack(spacing: 6) {
                if weekSim.isSimulating {
                    Text("Simulating · \(weekSim.remainingSeconds)s")
                        .font(.caption.bold()).foregroundStyle(gold).lineLimit(1)
                } else {
                    Text("Shortcuts").font(.caption2).foregroundStyle(.secondary)
                }
                Spacer(minLength: 2)
                Button("Simulate day") { run { $0.simulateDay() } }
                    .buttonStyle(SubtleShortcut())
                    .disabled(g.done || busy)
                Button("Simulate week") { startWeekSimulation() }
                    .buttonStyle(SubtleShortcut())
                    .disabled(g.done || simLocked)
            }
        }
        .padding(.horizontal, compact ? 10 : 12).padding(.vertical, 10)
        .frame(minWidth: width, maxWidth: width, maxHeight: .infinity, alignment: .topLeading)
        .background(panelBg, in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Main Screen: Stylized 2D City Map (Bottom Left)

    var mapStatusLabel: String {
        if g.done { return "City loop · Year complete" }
        if weekSim.isSimulating {
            return reduceMotion ? "Simulating · Static" : "City loop · Cruising"
        }
        return "City loop · Idle"
    }

    var mapPanel: some View {
        let shouldAnimate = weekSim.isSimulating && !reduceMotion && !g.done
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("Map", systemImage: "map").font(.headline)
                Spacer()
                Text(mapStatusLabel)
                    .font(.caption)
                    .foregroundStyle(weekSim.isSimulating ? gold : .secondary)
            }
            ZStack(alignment: .bottom) {
                Group {
                    if shouldAnimate {
                        TimelineView(.animation(minimumInterval: MapAnimationProjection.frameIntervalSeconds, paused: false)) { _ in
                            let elapsed = mapClock.elapsedSeconds(
                                for: weekSim.activeToken,
                                now: ProcessInfo.processInfo.systemUptime,
                                durationSeconds: weekSim.durationSeconds,
                                remainingSeconds: weekSim.remainingSeconds
                            )
                            StylizedCityMapCanvas(
                                elapsedSeconds: elapsed,
                                durationSeconds: Double(weekSim.durationSeconds),
                                remainingSeconds: weekSim.remainingSeconds,
                                isSimulating: true,
                                reduceMotion: false
                            )
                        }
                    } else {
                        StylizedCityMapCanvas(
                            elapsedSeconds: 0,
                            durationSeconds: Double(weekSim.durationSeconds),
                            remainingSeconds: weekSim.remainingSeconds,
                            isSimulating: weekSim.isSimulating && !g.done,
                            reduceMotion: reduceMotion
                        )
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(.white.opacity(0.10), lineWidth: 1))

                if weekSim.isSimulating {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 1) {
                            Label("Simulating · \(weekSim.remainingSeconds) s", systemImage: "clock")
                                .font(.callout.bold())
                                .foregroundStyle(gold)
                                .monospacedDigit()
                            if reduceMotion {
                                Text("Static view · Reduce Motion")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Button("Skip") { skipWeekSimulation() }
                            .buttonStyle(SkipAction())
                            .accessibilityLabel("Skip weekly simulation wait")
                            .help("Finish waiting and run the weekly simulation now")
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(windowBg.opacity(0.90), in: RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(gold.opacity(0.35), lineWidth: 1))
                    .shadow(color: .black.opacity(0.35), radius: 6, y: 2)
                    .padding(.bottom, 8)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()

            HStack {
                Text(g.done ? "Year complete" : "\(Game.days[g.day]) · \(g.today.weather.rawValue)")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Text(g.done
                     ? "\(g.log.count) rides · \(number(g.odometerKm, 1)) km · Rating \(number(g.rating, 2))/5"
                     : "Demand \(g.todayDemand)% · Eff. occ \(number(g.todayEffectiveOccupancy, 1))% · Odo \(number(g.activeCarOdometerKm, 1)) km")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(panelBg, in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Main Screen: Daily Aggregates Panel (Bottom Right)

    func dailyReport(compact: Bool, narrow: Bool = false) -> some View {
        let days = Array(g.dailySummaries.reversed())
        let hSpacing: CGFloat = compact ? (narrow ? 4.5 : 6.5) : 10
        let fontSize: CGFloat = compact ? (narrow ? 9.5 : 10.5) : 12
        return Group {
            if days.isEmpty {
                VStack {
                    Spacer(minLength: 0)
                    Text("No completed rides yet. Start a shift and complete rides to see daily totals.")
                        .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    Spacer(minLength: 0)
                }.frame(maxWidth: .infinity, maxHeight: .infinity).padding(.horizontal, 8)
            } else {
                ScrollView([.vertical, .horizontal], showsIndicators: true) {
                    Grid(alignment: .trailing, horizontalSpacing: hSpacing, verticalSpacing: 4) {
                        GridRow {
                            Text("Day").gridColumnAlignment(.leading)
                            Text(compact ? "Rds" : "Rides")
                            Text(compact ? "Time" : "Ride time")
                            Text("Km")
                            Text(compact ? "Rev" : "Revenue")
                            Text("Fuel")
                            Text(compact ? "Fee" : "Corp. fee")
                            Text("Net")
                        }.font(.system(size: fontSize, weight: .semibold)).foregroundStyle(.secondary)
                        ForEach(days) { d in
                            GridRow {
                                Text("W\(d.week)·\(Game.days[d.day].prefix(3))").gridColumnAlignment(.leading)
                                Text(String(d.rides))
                                Text(time(d.minutes))
                                    .help("Wait \(time(d.waitMinutes)) · Drive \(time(d.driveMinutes))")
                                Text(number(Double(d.distanceTenthsKm) / 10, 1))
                                Text(number(Double(d.revenueGrosz) / 100))
                                Text(number(Double(d.fuelGrosz) / 100))
                                Text(number(Double(d.feesGrosz) / 100))
                                Text(number(Double(d.netGrosz) / 100)).bold().foregroundStyle(gold)
                            }.font(.system(size: fontSize))
                        }
                    }.lineLimit(1).fixedSize().padding(.trailing, 4).padding(.bottom, 6)
                }
                .scrollIndicators(.visible)
                .defaultScrollAnchor(.topLeading)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
    }

    func dailySummaryPanel(width: CGFloat) -> some View {
        let narrow = width < 365
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("Daily Summary (\(g.dailySummaries.count))", systemImage: "list.bullet.rectangle")
                    .font(.headline)
                Spacer()
                Button { ui.openFinances(tab: g.months.isEmpty ? .overview : .months) } label: {
                    Text("Full reports ▸").font(.caption.weight(.semibold)).foregroundStyle(gold)
                }
                .buttonStyle(.plain)
                .disabled(session.isBlockedByStartup)
                .help("Open weekly, monthly and annual financial statistics on demand")
            }
            Text("Completed rides aggregated by day (PLN)")
                .font(.caption2).foregroundStyle(.secondary)
            dailyReport(compact: true, narrow: narrow)
        }
        .padding(10)
        .frame(minWidth: width, maxWidth: width, maxHeight: .infinity, alignment: .topLeading)
        .background(panelBg, in: RoundedRectangle(cornerRadius: 12))
        .modifier(MetricPulseHighlight(
            progress: Double(ui.feedback.dailySummaryPulseCount),
            active: ui.feedback.dailySummaryActive && motionPolicy.allowsMotion,
            color: gold,
            cornerRadius: 12,
            maxFillOpacity: UIMotionPolicy.summaryHighlightMaxFillOpacity,
            maxStrokeOpacity: UIMotionPolicy.summaryHighlightMaxStrokeOpacity
        ))
        .animation(motionPolicy.highlightAnimation, value: ui.feedback.dailySummaryPulseCount)
    }

    // MARK: - Main Screen: Year Complete Panel

    @ViewBuilder var yearCompletePanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Year complete").font(.title3.bold())
                Spacer()
                Button("Finances & Reports") { ui.openFinances(tab: .months) }
                    .controlSize(.small)
                Button("Vehicle") { ui.openVehicle() }
                    .controlSize(.small)
                if saved {
                    Button("New game") { restart(confirmed: true) }
                        .buttonStyle(PrimaryAction())
                } else {
                    Button("Retry save") { saveResult() }
                        .buttonStyle(PrimaryAction())
                    Button("New game without saving") { restart(confirmed: true) }
                        .controlSize(.small)
                }
            }

            if let error = saveError {
                Text("Could not save or verify result: " + error).font(.caption.bold()).foregroundColor(.orange)
            }

            if let result = finalResult {
                let saleTotal = g.year.carSaleRevenueGrosz ?? 0
                let buyTotal = g.year.carPurchaseExpenseGrosz ?? 0
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(g.vehicle.rawValue) (\(g.activeFinancing.rawValue)) · Cash \(money(g.disposableBalanceGrosz)) · Net car value: \(carAssetSummaryText) · \(g.activeCar.rawValue) (\(g.activeCar.tariff))")
                        .font(.caption.bold()).foregroundStyle(gold)
                    if g.startingLoanPrincipalGrosz > 0 {
                        Text("Loan: Start \(money(g.startingLoanPrincipalGrosz)) · Inst. \(money(g.loanInstallmentPaidGrosz)) · Prepay \(money(g.loanPrepaymentPaidGrosz)) (\(g.loanTransactions.count)×) · End bal. \(money(g.loanBalanceGrosz))")
                            .font(.caption).foregroundStyle(g.loanBalanceGrosz == 0 ? Color.mint : Color.orange)
                    }
                    if saleTotal > 0 || buyTotal > 0 {
                        Text("Car transactions (\(g.carTransactions.count / 2)): Sale +\(money(saleTotal)) · Buy −\(money(buyTotal)) · Car odo \(number(g.activeCarOdometerKm, 1)) km · Career odo \(number(g.odometerKm, 1)) km")
                            .font(.caption).foregroundStyle(.mint)
                    }
                    Text((saved ? "Result saved and verified: " : "Result file: ") + result.file(in: session.resultsFolder).path)
                        .font(.caption2).foregroundStyle(.secondary).textSelection(.enabled).lineLimit(1)
                }
            }

            if saved {
                Divider()
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Text("Local top 10").font(.callout.bold())
                        Spacer()
                        Picker("Level", selection: $ui.rankingLevel) {
                            ForEach(Vehicle.allCases, id: \.self) { level in Text(level.rawValue).tag(level) }
                        }.labelsHidden().pickerStyle(.segmented).controlSize(.small).frame(width: 170)
                    }
                    Picker("Rules", selection: $ui.rankingBoard) {
                        ForEach(ScoreBoard.allCases, id: \.self) { board in Text(board.rawValue).tag(board) }
                    }.labelsHidden().pickerStyle(.segmented).controlSize(.small).frame(maxWidth: .infinity)

                    let leaders = Score.top(scores, for: ui.rankingLevel, board: ui.rankingBoard)
                    if rankingError {
                        Text("Could not read local results.").font(.caption).foregroundStyle(.orange)
                    } else if leaders.isEmpty {
                        Text("No completed \(ui.rankingBoard.rawValue) years for this level.")
                            .font(.caption).foregroundStyle(.secondary)
                    } else {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 3) {
                            ForEach(Array(leaders.enumerated()), id: \.element.id) { index, score in
                                HStack {
                                    Text("#\(index + 1)")
                                    Text(score.date, format: .dateTime.year().month().day())
                                    Spacer()
                                    Text(money(score.balance)).bold()
                                }
                                .font(.caption)
                                .foregroundColor(score.id == g.id ? gold : .primary)
                                .padding(.horizontal, 4)
                            }
                        }
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(panelBg, in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - On-Demand Sheet 1: Finances & Reports

    func periodRow(_ label: String, _ value: Summary, showEstimate: Bool = false, estimateGrosz: Int? = nil, taxTooltip: String? = nil) -> some View {
        GridRow {
            Text(label).gridColumnAlignment(.leading)
            Text(String(value.rides))
            Text(time(value.minutes))
            Text(number(Double(value.distanceTenthsKm) / 10, 1))
            Text(number(Double(value.revenueGrosz) / 100))
            Text(number(Double(value.fuelGrosz) / 100))
            Text(number(Double(value.feesGrosz) / 100))
            Text(number(Double(value.netGrosz) / 100)).foregroundColor(gold)
            Text(value.vehicleCostGrosz.map { number(Double($0) / 100) } ?? "–")
            Text(value.afterVehicleGrosz.map { number(Double($0) / 100) } ?? "–")
            Text(value.insuranceGrosz.map { number(Double($0) / 100) } ?? "–")
            Text(value.serviceGrosz.map { number(Double($0) / 100) } ?? "–")
                .foregroundStyle((value.serviceGrosz ?? 0) > 0 ? Color.orange : Color.primary)
            Text(value.serviceDays.map(String.init) ?? "–")
                .foregroundStyle((value.serviceDays ?? 0) > 0 ? Color.orange : Color.secondary)
            Group {
                if let tip = taxTooltip {
                    Text(value.taxGrosz.map { number(Double($0) / 100) } ?? "–").help(tip)
                } else {
                    Text(value.taxGrosz.map { number(Double($0) / 100) } ?? "–")
                }
            }
            if showEstimate {
                if let est = estimateGrosz {
                    Text(number(Double(est) / 100)).foregroundStyle(.orange)
                        .help("Current month 12% tax preview — settled once at month end, not deducted from Disposable yet.")
                } else {
                    Text("–").foregroundStyle(.secondary)
                }
            }
            if let costs = value.living {
                Text(number(Double(costs.housingGrosz) / 100))
                Text(number(Double(costs.foodGrosz) / 100))
                Text(number(Double(costs.entertainmentGrosz) / 100))
                Text(number(Double(costs.totalLivingCostsGrosz) / 100)).bold()
                Text(value.carSaleRevenueGrosz.map { number(Double($0) / 100) } ?? "–")
                    .foregroundStyle((value.carSaleRevenueGrosz ?? 0) > 0 ? Color.mint : Color.secondary)
                Text(value.carPurchaseExpenseGrosz.map { number(Double($0) / 100) } ?? "–")
                    .foregroundStyle((value.carPurchaseExpenseGrosz ?? 0) > 0 ? Color.orange : Color.secondary)
                Text(value.loanPrepaymentGrosz.map { number(Double($0) / 100) } ?? "–")
                    .foregroundStyle((value.loanPrepaymentGrosz ?? 0) > 0 ? Color.orange : Color.secondary)
                Text(value.endLoanBalanceGrosz.map { number(Double($0) / 100) } ?? "–")
                    .foregroundStyle((value.endLoanBalanceGrosz ?? 0) > 0 ? Color.orange : Color.secondary)
                Text(number(Double(costs.disposableBalanceGrosz) / 100)).foregroundStyle(gold)
            }
            Text("\(Int(ceil(value.endEnergyPercent)))%")
            Text(number(value.endFatigue, 1) + "%")
            Text(value.endRating.map { number($0, 2) } ?? "–")
                .foregroundStyle(value.endRating.map { $0 > Rules.neutralRating ? Color.mint : ($0 < Rules.neutralRating ? Color.orange : Color.primary) } ?? Color.secondary)
        }
    }

    func periodGrid(_ mode: Int) -> some View {
        let monthly = g.months
        let showEstimate = mode == 0 && !g.done
        return Grid(alignment: .trailing, horizontalSpacing: 7, verticalSpacing: 4) {
            GridRow {
                Text("Period").gridColumnAlignment(.leading).id("col_start")
                Text("Rides")
                Text("Hours")
                Text("Km")
                Text("Revenue")
                Text("Fuel")
                Text("Corp. fee")
                Text("Taxi net")
                Text("Car")
                Text("After car")
                Text("Ins.").id("col_tax")
                Text("Svc").help("Vehicle service costs")
                Text("Svc d").help("Completed mandatory service days")
                Text("Tax")
                if showEstimate {
                    Text("Est. tax*")
                        .help("Current month 12% tax preview — settled once at month end, not deducted from Disposable yet.")
                }
                Text("Housing")
                Text("Food")
                Text("Leisure")
                Text("Living")
                Text("Car sale").help("Proceeds from sold car (outside 12% income tax base)")
                Text("Car buy").help("Cash outlay for purchased car (outside 12% income tax base)")
                Text("Loan prepay").help("Voluntary loan principal prepayment (outside 12% income tax base)")
                Text("Loan bal.").help("Remaining loan principal balance at period close")
                Text("Disposable")
                Text("Energy")
                Text("Fatigue")
                Text("Rating").id("col_end").help("Closing driver rating (1–5, neutral 4.2, max 4.8)")
            }.foregroundStyle(.secondary)
            if mode == 1 {
                ForEach(monthly.indices, id: \.self) { i in
                    periodRow(String(Season.monthName(i + 1).prefix(3)), monthly[i])
                }
            } else if mode == 2 {
                ForEach(g.weeks.indices, id: \.self) { i in
                    let isMonthEnd = (i == g.weeks.count - 1 && g.done) ||
                        (i + 1 < GameCalendar.monthsByWeek.count && GameCalendar.monthsByWeek[i] != GameCalendar.monthsByWeek[i + 1]) ||
                        (i + 1 == GameCalendar.monthsByWeek.count)
                    periodRow("W\(i + 1)", g.weeks[i],
                              taxTooltip: isMonthEnd ? "Month-end 12% income tax settled on the closing week of the month." : "Monthly tax settles once at month end.")
                }
            } else {
                if !g.done { periodRow("W\(g.week)", g.current, showEstimate: showEstimate) }
                periodRow(String(Season.monthName(g.monthIndex + 1).prefix(3)), g.month,
                          showEstimate: showEstimate,
                          estimateGrosz: g.done ? nil : g.estimatedMonthTaxGrosz)
                periodRow("Year", g.year, showEstimate: showEstimate).bold()
            }
        }.font(.system(size: 11.5)).lineLimit(1).fixedSize()
    }

    func kpiTile(_ title: String, _ value: String, subtitle: String, tint: Color = .primary) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.callout.bold()).foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.8)
            Text(subtitle).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
    }

    func financeOverviewRow(_ label: String, _ w: String, _ m: String, _ y: String, tint: Color = .primary, bold: Bool = false) -> some View {
        GridRow {
            Text(label).gridColumnAlignment(.leading).foregroundStyle(bold ? .primary : .secondary)
            if !g.done { Text(w) }
            Text(m)
            Text(y).foregroundStyle(tint)
        }
        .font(bold ? .caption.bold() : .caption)
    }

    var financesOverviewTab: some View {
        let cur = g.current
        let mon = g.month
        let yr = g.year
        let monLiv = mon.living
        let yrLiv = yr.living
        let curLiv = cur.living
        let plannedCarStr = g.plannedVehicleGrosz % 100 == 0
            ? "\(g.plannedVehicleGrosz / 100) PLN"
            : money(g.plannedVehicleGrosz)

        return ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    kpiTile("Disposable cash (Year)", money(g.disposableBalanceGrosz),
                            subtitle: "Net cash after all flows",
                            tint: g.disposableBalanceGrosz < 0 ? .orange : gold)
                    kpiTile("Est. tax (open month)", g.done ? "Settled" : money(g.estimatedMonthTaxGrosz),
                            subtitle: "Settled YTD: \(money(yr.taxGrosz ?? 0))",
                            tint: g.done ? .secondary : .orange)
                    kpiTile("Living (\(monLiv?.closedDays ?? 0)/\(g.monthDays)d)",
                            money(monLiv?.totalLivingCostsGrosz ?? 0),
                            subtitle: "Planned: \(g.plannedCosts / 100) PLN/mo")
                    kpiTile("Car / Ins / Svc (mo)",
                            "\(number(Double(mon.vehicleCostGrosz ?? 0) / 100)) / \(number(Double(mon.insuranceGrosz ?? 0) / 100)) / \(number(Double(mon.serviceGrosz ?? 0) / 100))",
                            subtitle: "Plan car \(plannedCarStr) · Ins \(g.plannedInsuranceGrosz / 100) PLN")
                }

                Grid(alignment: .trailing, horizontalSpacing: 16, verticalSpacing: 4) {
                    GridRow {
                        Text("Metric").gridColumnAlignment(.leading)
                        if !g.done { Text("Week \(g.week)") }
                        Text(Season.monthName(g.monthIndex + 1))
                        Text("Year to date")
                    }
                    .font(.caption.bold()).foregroundStyle(.secondary)

                    Divider().gridCellUnsizedAxes(.horizontal)
                    financeOverviewRow("Rides · Hours · Km",
                                       "\(cur.rides) · \(time(cur.minutes)) · \(number(Double(cur.distanceTenthsKm) / 10, 1))",
                                       "\(mon.rides) · \(time(mon.minutes)) · \(number(Double(mon.distanceTenthsKm) / 10, 1))",
                                       "\(yr.rides) · \(time(yr.minutes)) · \(number(Double(yr.distanceTenthsKm) / 10, 1))")
                    financeOverviewRow("Revenue", money(cur.revenueGrosz), money(mon.revenueGrosz), money(yr.revenueGrosz))
                    financeOverviewRow("Fuel", "−" + money(cur.fuelGrosz), "−" + money(mon.fuelGrosz), "−" + money(yr.fuelGrosz))
                    financeOverviewRow("Corp. fee (10%)", "−" + money(cur.feesGrosz), "−" + money(mon.feesGrosz), "−" + money(yr.feesGrosz))
                    financeOverviewRow("Taxi net", money(cur.netGrosz), money(mon.netGrosz), money(yr.netGrosz), tint: gold, bold: true)

                    Divider().gridCellUnsizedAxes(.horizontal)
                    financeOverviewRow("Vehicle financing",
                                       money(cur.vehicleCostGrosz ?? 0), money(mon.vehicleCostGrosz ?? 0), money(yr.vehicleCostGrosz ?? 0))
                    financeOverviewRow("After car",
                                       money(cur.afterVehicleGrosz ?? 0), money(mon.afterVehicleGrosz ?? 0), money(yr.afterVehicleGrosz ?? 0))
                    financeOverviewRow("Insurance",
                                       money(cur.insuranceGrosz ?? 0), money(mon.insuranceGrosz ?? 0), money(yr.insuranceGrosz ?? 0))
                    financeOverviewRow("Service (cost / days)",
                                       "\(money(cur.serviceGrosz ?? 0)) (\(cur.serviceDays ?? 0)d)",
                                       "\(money(mon.serviceGrosz ?? 0)) (\(mon.serviceDays ?? 0)d)",
                                       "\(money(yr.serviceGrosz ?? 0)) (\(yr.serviceDays ?? 0)d)",
                                       tint: (yr.serviceGrosz ?? 0) > 0 ? .orange : .primary)
                    financeOverviewRow("Settled tax (12%/mo)",
                                       money(cur.taxGrosz ?? 0), money(mon.taxGrosz ?? 0), money(yr.taxGrosz ?? 0))
                    if !g.done {
                        financeOverviewRow("Est. open-month tax*", "–", money(g.estimatedMonthTaxGrosz), "–", tint: .orange)
                    }

                    Divider().gridCellUnsizedAxes(.horizontal)
                    financeOverviewRow("Housing",
                                       money(curLiv?.housingGrosz ?? 0), money(monLiv?.housingGrosz ?? 0), money(yrLiv?.housingGrosz ?? 0))
                    financeOverviewRow("Food",
                                       money(curLiv?.foodGrosz ?? 0), money(monLiv?.foodGrosz ?? 0), money(yrLiv?.foodGrosz ?? 0))
                    financeOverviewRow("Entertainment",
                                       money(curLiv?.entertainmentGrosz ?? 0), money(monLiv?.entertainmentGrosz ?? 0), money(yrLiv?.entertainmentGrosz ?? 0))
                    financeOverviewRow("Total living",
                                       money(curLiv?.totalLivingCostsGrosz ?? 0), money(monLiv?.totalLivingCostsGrosz ?? 0), money(yrLiv?.totalLivingCostsGrosz ?? 0), bold: true)

                    Divider().gridCellUnsizedAxes(.horizontal)
                    financeOverviewRow("Car sale proceeds",
                                       money(cur.carSaleRevenueGrosz ?? 0), money(mon.carSaleRevenueGrosz ?? 0), money(yr.carSaleRevenueGrosz ?? 0),
                                       tint: (yr.carSaleRevenueGrosz ?? 0) > 0 ? .mint : .secondary)
                    financeOverviewRow("Car purchase outlays",
                                       money(cur.carPurchaseExpenseGrosz ?? 0), money(mon.carPurchaseExpenseGrosz ?? 0), money(yr.carPurchaseExpenseGrosz ?? 0),
                                       tint: (yr.carPurchaseExpenseGrosz ?? 0) > 0 ? .orange : .secondary)
                    financeOverviewRow("Loan prepayments",
                                       money(cur.loanPrepaymentGrosz ?? 0), money(mon.loanPrepaymentGrosz ?? 0), money(yr.loanPrepaymentGrosz ?? 0),
                                       tint: (yr.loanPrepaymentGrosz ?? 0) > 0 ? .orange : .secondary)
                    financeOverviewRow("Closing loan balance",
                                       money(cur.endLoanBalanceGrosz ?? 0), money(mon.endLoanBalanceGrosz ?? 0), money(yr.endLoanBalanceGrosz ?? 0),
                                       tint: (yr.endLoanBalanceGrosz ?? 0) > 0 ? .orange : .secondary)

                    Divider().gridCellUnsizedAxes(.horizontal)
                    financeOverviewRow("Disposable balance",
                                       money(curLiv?.disposableBalanceGrosz ?? 0),
                                       money(monLiv?.disposableBalanceGrosz ?? 0),
                                       money(yrLiv?.disposableBalanceGrosz ?? 0),
                                       tint: (yrLiv?.disposableBalanceGrosz ?? 0) < 0 ? .orange : gold, bold: true)
                    financeOverviewRow("Closing Energy / Fatigue / Rating",
                                       "\(Int(ceil(cur.endEnergyPercent)))% · \(number(cur.endFatigue, 1))% · \(cur.endRating.map { number($0, 2) } ?? "–")",
                                       "\(Int(ceil(mon.endEnergyPercent)))% · \(number(mon.endFatigue, 1))% · \(mon.endRating.map { number($0, 2) } ?? "–")",
                                       "\(Int(ceil(yr.endEnergyPercent)))% · \(number(yr.endFatigue, 1))% · \(yr.endRating.map { number($0, 2) } ?? "–")")
                }
                .padding(10)
                .frame(maxWidth: .infinity)
                .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))

                Text("Disposable = Taxi net − Car − Ins. − Service − Tax − Living + Car sale − Car buy − Loan prepay. *Est. tax is a live 12% preview settled once at month end (never deducted twice). Vehicle market value and loan balance are tracked separately in Vehicle details.")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            .padding(.trailing, 4)
        }
    }

    var financeLedgersTab: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Car market transactions (\(g.carTransactions.count))").font(.callout.bold())
                    if g.carTransactions.isEmpty {
                        Text("No car market transactions recorded yet.")
                            .font(.caption).foregroundStyle(.secondary)
                    } else {
                        ForEach(g.carTransactions, id: \.sequence) { tx in
                            HStack(spacing: 8) {
                                Text("#\(tx.transactionId).\(tx.sequence)")
                                    .font(.caption.bold()).foregroundStyle(.secondary).frame(width: 36, alignment: .leading)
                                Text("M\(tx.month)·W\(tx.week)")
                                    .font(.caption).foregroundStyle(.secondary).frame(width: 58, alignment: .leading)
                                Text(tx.kind.rawValue)
                                    .font(.caption.bold())
                                    .foregroundStyle(tx.kind == .sale ? Color.mint : (tx.kind == .purchase ? Color.orange : Color.secondary))
                                    .frame(width: 90, alignment: .leading)
                                Text(tx.carModel.rawValue).font(.caption)
                                Spacer()
                                Text(tx.signedCashFlowGrosz == 0 ? "0.00 PLN" : (tx.signedCashFlowGrosz > 0 ? "+\(money(tx.signedCashFlowGrosz))" : "−\(money(-tx.signedCashFlowGrosz))"))
                                    .font(.caption.bold())
                                    .foregroundStyle(tx.signedCashFlowGrosz > 0 ? Color.mint : (tx.signedCashFlowGrosz < 0 ? Color.orange : Color.secondary))
                                Text("Cash \(money(tx.cashAfterEntryGrosz))")
                                    .font(.caption2).foregroundStyle(.secondary).frame(width: 120, alignment: .trailing)
                            }
                            .padding(.horizontal, 8).padding(.vertical, 5)
                            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                        }
                    }
                }

                Divider()

                VStack(alignment: .leading, spacing: 6) {
                    Text("Loan voluntary prepayments (\(g.loanTransactions.count))").font(.callout.bold())
                    if g.loanTransactions.isEmpty {
                        Text("No voluntary loan prepayments recorded yet.")
                            .font(.caption).foregroundStyle(.secondary)
                    } else {
                        ForEach(g.loanTransactions, id: \.transactionId) { tx in
                            HStack(spacing: 8) {
                                Text("#\(tx.transactionId)")
                                    .font(.caption.bold()).foregroundStyle(.secondary).frame(width: 32, alignment: .leading)
                                Text("M\(tx.month)·W\(tx.week)")
                                    .font(.caption).foregroundStyle(.secondary).frame(width: 58, alignment: .leading)
                                Text("−\(money(tx.amountGrosz))")
                                    .font(.caption.bold()).foregroundStyle(.orange)
                                Text("Bal \(money(tx.loanBalanceBeforeGrosz)) → \(money(tx.loanBalanceAfterGrosz))")
                                    .font(.caption).foregroundStyle(.secondary)
                                Spacer()
                                if tx.paidOffLoan {
                                    Text("Paid off").font(.caption2.bold()).foregroundStyle(.mint)
                                }
                            }
                            .padding(.horizontal, 8).padding(.vertical, 5)
                            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                        }
                    }
                }
            }
            .padding(.trailing, 4)
        }
    }

    var financesSheet: some View {
        ScrollViewReader { scrollProxy in
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Finances & Reports · 0.38 PREVIEW", systemImage: "chart.bar.doc.horizontal").font(.headline)
                    Spacer()
                    Text("\(g.vehicle.rawValue) (\(g.activeFinancing.rawValue)) · \(Season.monthName(g.monthIndex + 1)) W\(g.week)/52")
                        .font(.caption).foregroundStyle(.secondary)
                    Button("Done") { ui.closeSheet() }
                        .keyboardShortcut(.cancelAction)
                }

                Picker("Finance tab", selection: $ui.financeTab) {
                    Text("Overview").tag(FinanceTab.overview)
                    Text("Months (\(g.months.count))").tag(FinanceTab.months)
                    Text("Weeks (\(g.weeks.count))").tag(FinanceTab.weeks)
                    Text("Daily (\(g.dailySummaries.count))").tag(FinanceTab.daily)
                    Text("Ledgers (\(g.carTransactions.count + g.loanTransactions.count))").tag(FinanceTab.ledgers)
                }
                .labelsHidden().pickerStyle(.segmented)

                switch ui.financeTab {
                case .overview:
                    financesOverviewTab

                case .months, .weeks:
                    let mode = ui.financeTab == .months ? 1 : 2
                    let empty = (mode == 1 && g.months.isEmpty) || (mode == 2 && g.weeks.isEmpty)
                    HStack {
                        Text(mode == 1 ? "Completed months (PLN)" : "Completed weeks (PLN · 12% tax settles at month end)")
                            .font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        if !empty {
                            HStack(spacing: 4) {
                                Button("◀ Revenue") { scrollProxy.scrollTo("col_start", anchor: .leading) }
                                Button("Ins / Svc / Tax") { scrollProxy.scrollTo("col_tax", anchor: .center) }
                                Button("Disposable ▶") { scrollProxy.scrollTo("col_end", anchor: .trailing) }
                            }
                            .buttonStyle(.bordered).controlSize(.mini).font(.caption2)
                        }
                    }
                    if empty {
                        VStack {
                            Spacer(minLength: 0)
                            Text(mode == 1 ? "No completed months yet." : "No completed weeks yet.")
                                .font(.callout).foregroundStyle(.secondary)
                            Spacer(minLength: 0)
                        }.frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        ScrollView([.vertical, .horizontal], showsIndicators: true) {
                            periodGrid(mode).padding(.trailing, 8).padding(.bottom, 8)
                        }
                        .scrollIndicators(.visible)
                        .defaultScrollAnchor(.topLeading)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    }

                case .daily:
                    dailyReport(compact: false)

                case .ledgers:
                    financeLedgersTab
                }
            }
            .padding(14)
            .frame(width: 780, height: 610)
            .background(sheetBg)
            .preferredColorScheme(.dark)
            .monospacedDigit()
        }
    }

    // MARK: - On-Demand Sheet 2: Vehicle & Service

    var vehicleSheet: some View {
        let isRental = g.activeFinancing == .rental
        let isLoan = g.activeFinancing == .loan
        let marketBlock = g.carMarketBlock
        let loanBlock = g.loanPrepaymentBlock

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Vehicle & Service · 0.38 PREVIEW", systemImage: "car.side").font(.headline)
                Spacer()
                Text("\(g.vehicle.rawValue) start · \(g.activeFinancing.rawValue) active")
                    .font(.caption).foregroundStyle(.secondary)
                Button("Done") { ui.closeSheet() }
                    .keyboardShortcut(.cancelAction)
            }
            Divider()

            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 10) {
                    // Active Car, Tariff & Financing
                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Active vehicle").font(.caption2).foregroundStyle(.secondary)
                            Text("\(g.activeCar.rawValue) · \(g.activeCar.tariff) (\(g.activeCar.farePercent)%)")
                                .font(.callout.bold()).foregroundStyle(gold)
                            Text("Financing: \(financingTerms(g.activeFinancing)) · Insurance: \(g.activeMonthlyInsuranceGrosz == 0 ? "0 PLN (included)" : "\(g.activeMonthlyInsuranceGrosz / 100) PLN/mo")")
                                .font(.caption).foregroundStyle(.secondary)
                            Text("Leaderboard category: \(g.vehicle.rawValue) (immutable starting difficulty)")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 3) {
                            Text("Dynamic valuation").font(.caption2).foregroundStyle(.secondary)
                            Text(isRental ? "0.00 PLN (rental)" : money(g.carMarketValueGrosz))
                                .font(.callout.bold())
                            Text(isRental
                                 ? "Rented vehicle carries no equity"
                                 : "\(number(g.activeCarResaleRatePercent, 1))% of \(money(g.activeCar.catalogPriceGrosz)) catalog")
                                .font(.caption2).foregroundStyle(.secondary)
                            Text("Net car value: \(money(g.netCarValueGrosz))")
                                .font(.caption.bold()).foregroundStyle(netCarValueColor)
                        }
                    }
                    .padding(10)
                    .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))

                    // Odometer, Wear & Mandatory Service
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Label("Odometer, Wear & Service", systemImage: "wrench.and.screwdriver.fill")
                                .font(.callout.bold())
                                .foregroundStyle(g.isServiceToday || g.servicePending ? Color.orange : Color.primary)
                            Spacer()
                            Text("Next service: \(DashboardProjection.nextServiceDayText(for: g))")
                                .font(.caption.bold())
                                .foregroundStyle(g.isServiceToday || g.servicePending ? Color.orange : Color.secondary)
                        }
                        HStack(spacing: 12) {
                            Text("Active car odo: \(number(g.activeCarOdometerKm, 1)) km").font(.caption.bold())
                            Text("Career total: \(number(g.odometerKm, 1)) km").font(.caption).foregroundStyle(.secondary)
                            Spacer()
                            Text("Service fee: \(serviceCostShort)").font(.caption).foregroundStyle(.secondary)
                        }
                        HStack(spacing: 8) {
                            CalmMeterBar(
                                value: g.wearPercent,
                                tint: g.wearPercent >= 90 || g.servicePending || g.isServiceToday ? .orange : gold
                            )
                            Text("\(number(g.wearPercent, 1))%")
                                .font(.caption.bold())
                                .foregroundStyle(g.wearPercent >= 90 || g.servicePending ? Color.orange : Color.mint)
                        }
                        Text("Distance since last service: \(number(g.distanceSinceServiceKm, 1)) / 15,000.0 km (remaining \(number(g.remainingToServiceKm, 1)) km). Crossing 15,000 km triggers a mandatory Service Day on the next calendar day; service does not restore vehicle resale value.")
                            .font(.caption2).foregroundStyle(.secondary)

                        if !g.serviceRecords.isEmpty {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Completed services (\(g.serviceRecords.count))").font(.caption.bold()).foregroundStyle(.secondary)
                                ForEach(Array(g.serviceRecords.enumerated()), id: \.offset) { idx, rec in
                                    HStack {
                                        Text("#\(idx + 1) · W\(rec.week)·\(Game.days[rec.day].prefix(3))")
                                        Text(rec.carModel?.rawValue ?? g.activeCar.rawValue).foregroundStyle(.secondary)
                                        Spacer()
                                        Text("Odo \(number(Double(rec.activeCarOdometerTenthsKm ?? rec.odometerTenthsKm) / 10, 1)) km")
                                            .foregroundStyle(.secondary)
                                        Text(money(rec.costGrosz)).bold().foregroundStyle(rec.costGrosz > 0 ? Color.orange : Color.secondary)
                                    }.font(.caption2)
                                }
                            }
                            .padding(7).background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                        }
                    }
                    .padding(10)
                    .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))

                    // Loan Section (whenever a loan existed or is active)
                    if g.startingLoanPrincipalGrosz > 0 {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Label("Vehicle Loan", systemImage: "banknote.fill")
                                    .font(.callout.bold())
                                    .foregroundStyle(g.loanBalanceGrosz > 0 ? Color.orange : Color.mint)
                                Spacer()
                                Text(g.loanBalanceGrosz > 0 ? "Remaining: \(money(g.loanBalanceGrosz))" : "Paid off (Owned)")
                                    .font(.callout.bold())
                                    .foregroundStyle(g.loanBalanceGrosz > 0 ? Color.orange : Color.mint)
                            }
                            Text("Start principal \(money(g.startingLoanPrincipalGrosz)) · Regular installments paid \(money(g.loanInstallmentPaidGrosz)) · Voluntary prepayments \(money(g.loanPrepaymentPaidGrosz)) (\(g.loanTransactions.count)×)")
                                .font(.caption).foregroundStyle(.secondary)
                            Text("Regular monthly installment: \(money(g.currentMonthLoanInstallmentCapGrosz))/mo (min(balance, 2,000 PLN) · simplified \(Rules.loanInterestRatePercent)% interest). Net car value and loan balance are kept separate from disposable cash and rankings.")
                                .font(.caption2).foregroundStyle(.secondary)

                            if isLoan {
                                HStack(alignment: .center, spacing: 8) {
                                    if let block = loanBlock {
                                        Label(DashboardProjection.loanBlockMessage(block), systemImage: "lock.fill")
                                            .font(.caption2).foregroundStyle(.orange)
                                    } else {
                                        Label("Prepayment window open — up to \(money(g.maxLoanPrepaymentGrosz)) available.", systemImage: "checkmark.circle.fill")
                                            .font(.caption2.bold()).foregroundStyle(.mint)
                                    }
                                    Spacer(minLength: 4)
                                    Button(g.hasLoanPrepaymentAvailableNow ? "Repay loan…" : "Inspect loan…") {
                                        ui.openLoanRepayment(for: g)
                                    }
                                    .buttonStyle(.bordered).controlSize(.small)
                                    .disabled(busy || g.done)
                                }
                            }
                        }
                        .padding(10)
                        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
                    }

                    // Car Market Access & Current Lock Reason
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Label(isRental ? "Car Market · End Rental & Buy" : "Car Market · Upgrades", systemImage: "car.2.fill")
                                .font(.callout.bold())
                            Spacer()
                            Button(isRental
                                   ? (g.hasAffordableUpgradeNow ? "Buy car…" : "Inspect market…")
                                   : (g.hasAffordableUpgradeNow ? "Change car…" : "Inspect market…")) {
                                ui.openCarMarket(for: g)
                            }
                            .buttonStyle(.bordered).controlSize(.small)
                            .disabled(busy || g.done)
                        }
                        if let block = marketBlock {
                            HStack(alignment: .top, spacing: 6) {
                                Image(systemName: "lock.fill").font(.caption).foregroundStyle(.orange)
                                Text(DashboardProjection.carBlockMessage(block))
                                    .font(.caption).foregroundStyle(.orange)
                            }
                        } else if g.hasAffordableUpgradeNow {
                            Text("Month day 1 window open — at least one vehicle purchase/upgrade is currently affordable with your cash (\(money(g.disposableBalanceGrosz))).")
                                .font(.caption).foregroundStyle(.mint)
                        } else {
                            Text("Month day 1 window open — available cash \(money(g.disposableBalanceGrosz)). Open Car Market to compare catalog prices and trade-in requirements.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .padding(10)
                    .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))

                    // Vehicle History
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Vehicle history (\(g.carHistory.count))").font(.callout.bold())
                        ForEach(g.carHistory, id: \.index) { entry in
                            HStack(spacing: 8) {
                                Text("#\(entry.index) \(entry.carModel.rawValue) (\(entry.tariff))")
                                    .font(.caption.bold())
                                Text(entry.financing.rawValue)
                                    .font(.caption2).foregroundStyle(.secondary)
                                Spacer()
                                Text("W\(entry.startWeek) · \(number(Double(entry.odometerTenthsKm) / 10, 1)) km · \(entry.serviceCount) svc")
                                    .font(.caption2).foregroundStyle(.secondary)
                                if let soldW = entry.soldAtWeek, let sp = entry.salePriceGrosz {
                                    Text("Sold W\(soldW) (+\(money(sp)))").font(.caption2).foregroundStyle(.mint)
                                } else if let retW = entry.returnedAtWeek {
                                    Text("Returned W\(retW)").font(.caption2).foregroundStyle(.secondary)
                                } else if let paidW = entry.loanPaidOffAtWeek {
                                    Text("Paid off W\(paidW)").font(.caption2).foregroundStyle(.mint)
                                } else {
                                    Text("Active").font(.caption2.bold()).foregroundStyle(gold)
                                }
                            }
                            .padding(.horizontal, 8).padding(.vertical, 5)
                            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                        }
                    }
                    .padding(10)
                    .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
                }
                .padding(.trailing, 4)
            }
        }
        .padding(14)
        .frame(width: 660, height: 580)
        .background(sheetBg)
        .preferredColorScheme(.dark)
        .monospacedDigit()
    }

    // MARK: - On-Demand Sheet 3: Loan Repayment

    func confirmLoanPrepayment() {
        guard ui.isShowingLoanRepayment, !busy,
              let amount = Rules.parsePLNToGrosz(ui.loanPrepayInput) else { return }
        var ok = false
        let persisted = mutateGame { ok = $0.prepayLoan(amountGrosz: amount) }
        if persisted && ok {
            let paidOff = (g.loanBalanceGrosz == 0 && g.activeFinancing == .owned)
            ui.closeSheet()
            if paidOff {
                notice = "Loan paid off in full (−\(money(amount))) · Active financing is now Owned (0 PLN/mo installments from this month onward)."
            } else {
                notice = "Loan prepayment recorded (−\(money(amount))) · Remaining loan balance: \(money(g.loanBalanceGrosz)) · Next monthly installment: \(money(g.currentMonthLoanInstallmentCapGrosz))."
            }
        }
    }

    var loanRepaymentSheet: some View {
        let cash = g.disposableBalanceGrosz
        let balance = g.loanBalanceGrosz
        let marketVal = g.carMarketValueGrosz
        let netCarVal = g.netCarValueGrosz
        let rateText = number(g.activeCarResaleRatePercent, 1)
        let windowBlock = g.loanPrepaymentWindowBlock
        let generalBlock = g.loanPrepaymentBlock
        let maxAmt = g.maxLoanPrepaymentGrosz
        let parsedAmount = Rules.parsePLNToGrosz(ui.loanPrepayInput)
        let amountError: String? = {
            if let wb = windowBlock { return DashboardProjection.loanBlockMessage(wb) }
            if ui.loanPrepayInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return generalBlock.map(DashboardProjection.loanBlockMessage) ?? "Enter an amount in PLN (up to 2 decimal places)."
            }
            guard let amt = parsedAmount else {
                return "Invalid format — enter a positive amount in PLN with up to 2 decimal places (e.g. 1500.00)."
            }
            return g.loanPrepaymentBlock(amountGrosz: amt).map(DashboardProjection.loanBlockMessage)
        }()
        let canConfirm = !busy && windowBlock == nil && parsedAmount != nil && amountError == nil
        let validAmt = canConfirm ? parsedAmount! : 0
        let balanceAfter = max(0, balance - validAmt)
        let cashAfter = cash - validAmt
        let netCarAfter = marketVal - balanceAfter
        let willPayOff = canConfirm && balanceAfter == 0

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Loan prepayment · 0.38 PREVIEW", systemImage: "banknote.fill").font(.headline)
                Spacer()
                Text("\(g.vehicle.rawValue) (\(g.activeFinancing.rawValue)) · \(Season.monthName(g.monthIndex + 1)) W\(g.week) \(Game.days[g.day].prefix(3))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Active loan (\(g.activeCar.rawValue) · \(g.activeCar.tariff) \(g.activeCar.farePercent)%)").font(.caption2).foregroundStyle(.secondary)
                    Text("Remaining balance: \(money(balance))").font(.callout.bold()).foregroundStyle(balance > 0 ? Color.orange : Color.mint)
                    Text("Start \(money(g.startingLoanPrincipalGrosz)) · Inst. paid \(money(g.loanInstallmentPaidGrosz)) · Prepay \(money(g.loanPrepaymentPaidGrosz))")
                        .font(.caption2).foregroundStyle(.secondary)
                    Text("Regular installment: \(money(g.currentMonthLoanInstallmentCapGrosz))/mo (min(bal, 2,000) · \(Rules.loanInterestRatePercent)% simplified)")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Available cash").font(.caption2).foregroundStyle(.secondary)
                    Text(money(cash)).font(.callout.bold()).foregroundStyle(cash > 0 ? gold : .orange)
                    Text("Car market (\(rateText)% · \(number(g.activeCarOdometerKm, 1)) km): \(money(marketVal))")
                        .font(.caption2).foregroundStyle(.secondary)
                    Text("Net car value: \(money(netCarVal))")
                        .font(.caption2.bold()).foregroundStyle(netCarVal < 0 ? Color.orange : Color.mint)
                }
            }
            .padding(8).background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))

            if let block = generalBlock {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "lock.fill").foregroundStyle(.orange)
                    Text(DashboardProjection.loanBlockMessage(block)).font(.caption).foregroundStyle(.orange)
                }
                .padding(7).frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.orange.opacity(0.35), lineWidth: 1))
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("Voluntary principal prepayment (PLN, exact to grosz)").font(.caption.bold()).foregroundStyle(.secondary)
                    Spacer()
                    Text("Max now: \(money(maxAmt))").font(.caption.bold()).foregroundStyle(maxAmt > 0 ? gold : .secondary)
                }
                HStack(spacing: 8) {
                    TextField("e.g. 2500.00", text: $ui.loanPrepayInput)
                        .textFieldStyle(.roundedBorder)
                        .disabled(busy || generalBlock != nil)
                    Button("25%") { ui.loanPrepayInput = number(Double(max(1, maxAmt / 4)) / 100) }
                        .disabled(busy || maxAmt <= 0)
                    Button("50%") { ui.loanPrepayInput = number(Double(max(1, maxAmt / 2)) / 100) }
                        .disabled(busy || maxAmt <= 0)
                    Button(cash >= balance && balance > 0 ? "Pay off full" : "Max cash") {
                        ui.loanPrepayInput = number(Double(maxAmt) / 100)
                    }
                    .disabled(busy || maxAmt <= 0)
                }.controlSize(.small)

                if let err = amountError, generalBlock == nil {
                    Text(err).font(.caption2.bold()).foregroundStyle(.orange)
                }
            }

            if canConfirm {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Preview: Prepay −\(money(validAmt)) · Cash after \(money(cashAfter)) · Loan balance after \(money(balanceAfter)) · Net car value after \(money(netCarAfter))")
                        .font(.caption.bold()).foregroundStyle(gold)
                    if willPayOff {
                        Text("Full payoff! Active financing switches permanently to Owned (0.00 PLN/mo installments from this month onward, no fictitious sale/purchase, odometer/service/tariff/rating/RNG & \(g.vehicle.rawValue) leaderboard kept).")
                            .font(.caption2.bold()).foregroundStyle(.mint)
                    } else if balanceAfter < Vehicle.installmentGrosz {
                        Text("Remaining balance is below 2,000.00 PLN — this month's final regular installment will be capped at \(money(balanceAfter)).")
                            .font(.caption2.bold()).foregroundStyle(.mint)
                    }
                }
                .padding(7).frame(maxWidth: .infinity, alignment: .leading)
                .background(gold.opacity(0.10), in: RoundedRectangle(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(gold.opacity(0.35), lineWidth: 1))
            }

            Text("Rules: Voluntary principal prepayment is allowed on month day 1 before starting a shift or closing the day (never on Service Day / servicePending, never after year end). Exact to the grosz (> 0, ≤ available cash, ≤ loan balance), booked outside the 12% monthly income tax base without double deduction.")
                .font(.caption2).foregroundStyle(.secondary)

            if let saveErr = session.activeSaveError {
                Text("Could not save changes (previous state preserved): " + saveErr)
                    .font(.caption.bold()).foregroundStyle(.orange)
            }

            HStack {
                Button("← Vehicle") { ui.openVehicle() }
                Button("Cancel") { ui.closeSheet() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button(willPayOff ? "Confirm full payoff" : "Confirm prepayment") {
                    confirmLoanPrepayment()
                }
                .buttonStyle(PrimaryAction())
                .disabled(!canConfirm)
            }
        }
        .padding(14)
        .frame(width: 610)
        .background(sheetBg)
        .preferredColorScheme(.dark)
        .monospacedDigit()
    }

    // MARK: - On-Demand Sheet 4: Car Market

    func confirmCarUpgrade() {
        guard ui.isShowingCarMarket, !busy, let target = ui.selectedUpgradeCar else { return }
        let wasRental = (g.activeFinancing == .rental)
        var ok = false
        let persisted = mutateGame { ok = $0.upgradeCar(to: target) }
        if persisted && ok {
            ui.closeSheet()
            if wasRental {
                notice = "Rental ended · Bought \(target.rawValue) (\(target.tariff) \(target.farePercent)%) for cash · Own car active (odometer 0.0 km)."
            } else {
                notice = "Car upgraded to \(target.rawValue) (\(target.tariff) \(target.farePercent)%) · Active odometer reset to 0.0 km."
            }
        }
    }

    var carMarketSheet: some View {
        let cash = g.disposableBalanceGrosz
        let current = g.activeCar
        let isRental = g.activeFinancing == .rental
        let isOwned = g.activeFinancing == .owned
        let activeOdo = g.activeCarOdometerTenthsKm
        let saleProceeds = isOwned ? current.resaleValueGrosz(atOdometerTenthsKm: activeOdo) : 0
        let saleRateText = number(g.activeCarResaleRatePercent, 1)
        let globalBlock = g.carMarketBlock
        let options = g.carMarketOptions
        let selected = ui.selectedUpgradeCar.flatMap { options.contains($0) ? $0 : nil }
        let selectedBlock = selected.flatMap { g.carUpgradeBlock(to: $0) }
        let canConfirm = !busy && selected != nil && selectedBlock == nil

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(isRental ? "Car market · End rental & buy (0.38 PREVIEW)" : "Car market · Upgrade (0.38 PREVIEW)", systemImage: "car.2.fill").font(.headline)
                Spacer()
                Text("\(g.vehicle.rawValue) (\(g.activeFinancing.rawValue)) · \(Season.monthName(g.monthIndex + 1)) W\(g.week) \(Game.days[g.day].prefix(3))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Current car (\(g.activeFinancing.rawValue))").font(.caption2).foregroundStyle(.secondary)
                    Text("\(current.rawValue) · \(current.tariff) (\(current.farePercent)%)").font(.callout.bold())
                    Text("Car odo \(number(g.activeCarOdometerKm, 1)) km · Career \(number(g.odometerKm, 1)) km")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Available cash").font(.caption2).foregroundStyle(.secondary)
                    Text(money(cash)).font(.callout.bold()).foregroundStyle(gold)
                    Text(isOwned
                         ? "Trade-in (\(saleRateText)% · \(number(g.activeCarOdometerKm, 1)) km): \(money(saleProceeds))"
                         : (isRental ? "Rental return · No trade-in (0.00 PLN)" : "Loan bal. \(money(g.loanBalanceGrosz)) · Net \(money(g.netCarValueGrosz))"))
                        .font(.caption2).foregroundStyle(isOwned ? Color.mint : Color.orange)
                }
            }
            .padding(8).background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))

            if let block = globalBlock {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "lock.fill").foregroundStyle(.orange)
                    Text(DashboardProjection.carBlockMessage(block)).font(.caption).foregroundStyle(.orange)
                }
                .padding(7).frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.orange.opacity(0.35), lineWidth: 1))
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(isRental
                     ? "End rental & buy a new car at full catalog price (cash only, no trade-in, permanent ownership)"
                     : (isOwned
                        ? "Available higher classes (atomic trade-in: sell current → buy new, cash only)"
                        : "Car market locked while loan is active"))
                    .font(.caption.bold()).foregroundStyle(.secondary)
                if options.isEmpty {
                    Text(isOwned
                         ? "No higher class available above Toyota Camry (Premium 110%)."
                         : "No car market actions available while loan is active.")
                        .font(.caption).foregroundStyle(.secondary).padding(.vertical, 4)
                } else {
                    ForEach(options, id: \.self) { option in
                        let catalog = option.catalogPriceGrosz
                        let netRequired = g.carMarketRequiredCashGrosz(for: option)
                        let cashAfter = cash + saleProceeds - catalog
                        let block = g.carUpgradeBlock(to: option)
                        let isSelected = selected == option
                        let affordable = cashAfter >= 0

                        Button {
                            ui.selectedUpgradeCar = option
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                HStack {
                                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(isSelected ? gold : .secondary)
                                    Text("\(option.rawValue) · \(option.tariff) fare (\(option.farePercent)%)")
                                        .font(.callout.bold())
                                    Spacer()
                                    Text("Price \(money(catalog))").font(.callout.bold())
                                }
                                HStack(spacing: 8) {
                                    if isOwned {
                                        Text("Trade-in (\(saleRateText)%): +\(money(saleProceeds))").foregroundStyle(.mint)
                                        Text("Net cash: \(money(netRequired))")
                                            .bold().foregroundStyle(affordable ? gold : .orange)
                                        Spacer(minLength: 4)
                                        Text(cashAfter >= 0 ? "Cash after: \(money(cashAfter))" : "Short by \(money(-cashAfter))")
                                            .foregroundStyle(cashAfter >= 0 ? Color.secondary : Color.orange)
                                    } else {
                                        Text("No trade-in (rental return: 0.00 PLN)").foregroundStyle(.secondary)
                                        Text("Full price: \(money(catalog))")
                                            .bold().foregroundStyle(affordable ? gold : .orange)
                                        Spacer(minLength: 4)
                                        Text(cashAfter >= 0 ? "Cash after: \(money(cashAfter))" : "Short by \(money(-cashAfter))")
                                            .foregroundStyle(cashAfter >= 0 ? Color.secondary : Color.orange)
                                    }
                                }.font(.caption).lineLimit(1)
                                HStack(spacing: 10) {
                                    Text(isRental ? "Financing: 0 PLN (no 70/shift)" : "Financing: 0 PLN (cash owned)")
                                    Text("Ins: \(option.ownedMonthlyInsuranceGrosz / 100) PLN/mo")
                                    Text("Svc: \(option.ownedServiceCostGrosz / 100) PLN / 15k km")
                                    Text("New car odo: 0.0 km")
                                }.font(.caption2).foregroundStyle(.secondary)
                                if let b = block, globalBlock == nil {
                                    Text(DashboardProjection.carBlockMessage(b)).font(.caption2.bold()).foregroundStyle(.orange)
                                }
                            }
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(isSelected ? gold.opacity(0.14) : Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(isSelected ? gold.opacity(0.7) : Color.white.opacity(0.12), lineWidth: 1))
                            .contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }
            }

            Text(isRental
                 ? "Rules: Ending rental returns the rented Corolla with 0.00 PLN proceeds and buys the chosen new car at 100% catalog price in cash (no debt). Ownership is permanent, starting difficulty stays unchanged for rankings, and capital flows stay outside the 12% monthly tax base."
                 : "Rules: Resale value depends continuously on active car odometer (80% at 0 km, −2 pp per 10,000 km, 40% floor; service does not restore value). Sell and buy are booked atomically outside the 12% monthly tax base.")
                .font(.caption2).foregroundStyle(.secondary)

            if let target = selected, globalBlock == nil, selectedBlock == nil {
                let cashAfter = cash + saleProceeds - target.catalogPriceGrosz
                let netRequired = g.carMarketRequiredCashGrosz(for: target)
                if isRental {
                    Text("Confirm purchase: return rental \(current.rawValue) (0.00 PLN) and buy \(target.rawValue) (−\(money(target.catalogPriceGrosz))) · Cash after: \(money(cashAfter))")
                        .font(.caption.bold()).foregroundStyle(gold)
                } else {
                    Text("Confirm atomic trade: sell \(current.rawValue) (\(saleRateText)% at \(number(g.activeCarOdometerKm, 1)) km, +\(money(saleProceeds))) and buy \(target.rawValue) (−\(money(target.catalogPriceGrosz))) · Net −\(money(netRequired)) · Cash after: \(money(cashAfter))")
                        .font(.caption.bold()).foregroundStyle(gold)
                }
            }

            if let saveErr = session.activeSaveError {
                Text("Could not save changes (previous state preserved): " + saveErr)
                    .font(.caption.bold()).foregroundStyle(.orange)
            }

            HStack {
                Button("← Vehicle") { ui.openVehicle() }
                Button("Cancel") { ui.closeSheet() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button(isRental ? "Confirm purchase" : "Confirm trade") {
                    confirmCarUpgrade()
                }
                .buttonStyle(PrimaryAction())
                .disabled(!canConfirm)
            }
        }
        .padding(14)
        .frame(width: 610)
        .background(sheetBg)
        .preferredColorScheme(.dark)
        .monospacedDigit()
    }

    // MARK: - Startup Resume / Recovery Overlay

    @ViewBuilder var startupOverlay: some View {
        switch session.startupState {
        case .ready:
            EmptyView()
        case .resumePrompt(let save):
            ZStack {
                Color.black.opacity(0.68).ignoresSafeArea()
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("Active game found · 0.38 PREVIEW", systemImage: "arrow.clockwise.circle.fill")
                            .font(.headline).foregroundStyle(gold)
                        Spacer()
                        Text(save.appVersion == ActiveGameSave.currentAppVersion
                             ? save.savedAt.formatted(.dateTime.year().month().day().hour().minute())
                             : "v\(save.appVersion) · " + save.savedAt.formatted(.dateTime.year().month().day().hour().minute()))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Divider()
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(g.vehicle.rawValue) (\(g.activeFinancing.rawValue)) · \(g.activeCar.rawValue) (\(g.activeCar.tariff) \(g.activeCar.farePercent)%)")
                            .font(.callout.bold())
                        Text("\(Season.monthName(g.monthIndex + 1)) · Week \(g.week)/52 · \(Game.days[g.day]) · \(DashboardProjection.activePhaseLabel(for: g))")
                            .font(.caption.bold()).foregroundStyle(gold)
                        Text("Cash \(money(g.disposableBalanceGrosz)) · Energy \(Int(ceil(g.energy)))% · Fatigue \(number(g.fatigue, 1))% · Rating \(number(g.rating, 2))/5 · Odo \(number(g.odometerKm, 1)) km")
                            .font(.caption).foregroundStyle(.secondary)
                        if g.startingLoanPrincipalGrosz > 0 {
                            Text("Loan balance \(money(g.loanBalanceGrosz)) · Net car value \(money(g.netCarValueGrosz))")
                                .font(.caption).foregroundStyle(.orange)
                        }
                    }
                    .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                    .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
                    Text("Resume continues from the exact saved state (calendar, offers, RNG, car & finances) without extra draws. Starting a new game overwrites only the active save; completed annual reports and leaderboards are untouched.")
                        .font(.caption2).foregroundStyle(.secondary)
                    if let activeErr = session.activeSaveError {
                        Text("Save error (previous files preserved): " + activeErr)
                            .font(.caption.bold()).foregroundStyle(.orange)
                    }
                    HStack {
                        Button("New game…") { ui.showNewGameConfirm = true }
                        Spacer()
                        Button("Resume") {
                            _ = session.resume()
                        }
                        .buttonStyle(PrimaryAction())
                        .keyboardShortcut(.defaultAction)
                    }
                }
                .padding(16)
                .frame(width: 520)
                .background(sheetBg, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(gold.opacity(0.35), lineWidth: 1))
            }
        case .corruptSave(let error, let hasValidBackup):
            ZStack {
                Color.black.opacity(0.75).ignoresSafeArea()
                VStack(alignment: .leading, spacing: 10) {
                    Label("Active save cannot be loaded", systemImage: "exclamationmark.triangle.fill")
                        .font(.headline).foregroundStyle(.orange)
                    Divider()
                    Text(error.localizedDescription)
                        .font(.callout.bold()).foregroundStyle(.orange)
                    Text(session.store.fileURL.path)
                        .font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                    Text("No silent reset was performed and the file was left untouched. Completed annual reports and leaderboards are stored separately and were not modified.")
                        .font(.caption).foregroundStyle(.secondary)
                    if let activeErr = session.activeSaveError {
                        Text(activeErr).font(.caption).foregroundStyle(.orange)
                    }
                    HStack {
                        Button("Retry load") { _ = session.retryLoad() }
                        if hasValidBackup {
                            Button("Restore last valid backup") {
                                if session.restoreBackup() {
                                    notice = "Restored last valid active game backup."
                                }
                            }
                            .buttonStyle(PrimaryAction())
                        }
                        Spacer()
                        Button("New game…") { ui.showNewGameConfirm = true }
                    }
                }
                .padding(16)
                .frame(width: 540)
                .background(sheetBg, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.orange.opacity(0.5), lineWidth: 1))
            }
        }
    }

    // MARK: - Root Body

    var sheetPresented: Binding<Bool> {
        Binding(
            get: { ui.activeSheet != nil },
            set: { if !$0 { ui.closeSheet() } }
        )
    }

    var body: some View {
        ZStack {
            GeometryReader { proxy in
                let pad: CGFloat = 12
                let gap: CGFloat = proxy.size.width < 1040 ? 8 : 10
                let contentWidth = max(916, proxy.size.width - pad * 2)
                let sideWidth = min(400, max(310, floor((contentWidth - gap * 2 - 260) / 2)))

                VStack(alignment: .leading, spacing: 8) {
                    header(width: proxy.size.width)

                    // Upper 3-column symmetric dashboard
                    HStack(alignment: .top, spacing: gap) {
                        player(width: sideWidth)
                        if g.done {
                            yearCompletePanel
                        } else {
                            rides
                            planner(width: sideWidth)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)

                    // Conditional status/error messages (zero space when clear)
                    if let finalErr = session.finalResultSaveError, !g.done {
                        HStack(spacing: 8) {
                            Text("Could not publish annual report (previous state & active save preserved): " + finalErr)
                                .foregroundColor(.orange).font(.caption.bold())
                            Spacer(minLength: 4)
                            if session.hasPendingFinalRetry {
                                Button("Retry save") { saveResult() }
                                    .controlSize(.small)
                            }
                        }
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 7))
                    }

                    if let activeErr = session.activeSaveError {
                        HStack(spacing: 8) {
                            Text("Autosave error (previous state & files preserved): " + activeErr)
                                .foregroundColor(.orange).font(.caption.bold())
                            if g.done && saved && session.store.hasAnySaveFile {
                                Spacer(minLength: 4)
                                Button("Retry cleanup") { saveResult() }
                                    .controlSize(.small)
                            }
                        }
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 7))
                    }

                    if !notice.isEmpty {
                        HStack(spacing: 8) {
                            Text(notice).foregroundColor(gold).font(.caption)
                            Spacer(minLength: 4)
                            Button { notice = "" } label: {
                                Image(systemName: "xmark").font(.caption2).foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .help("Dismiss message")
                        }
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(gold.opacity(0.08), in: RoundedRectangle(cornerRadius: 7))
                    }

                    // Lower 2-column area: large static Map + Daily aggregates
                    HStack(alignment: .top, spacing: gap) {
                        mapPanel
                        dailySummaryPanel(width: sideWidth)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    // Slim quiet footer
                    HStack(spacing: 12) {
                        Button("Rules & Weather") { ui.showRulesPopover.toggle() }
                            .buttonStyle(.plain)
                            .foregroundStyle(.secondary)
                            .popover(isPresented: $ui.showRulesPopover) {
                                VStack(alignment: .leading, spacing: 10) {
                                    Text("Economy & Weather Info").font(.headline)
                                    Text("Fuel 8 L/100 km · 6.50 PLN/L · Corp. fee 10% · Tax 12%/mo (ex. car trades & loan prepayments) · Owned insurance 200/250/300 PLN/mo · Mandatory service every 15,000 km · Dynamic valuation 80% → 40% floor · Loan 0% simplified. All economy values are fictional.")
                                        .font(.caption).foregroundStyle(.secondary)
                                    Divider()
                                    Text("Weather data: Gdańsk-Świbno, 2016–2025. Historical observations; forecasts are simulated for this game.")
                                        .font(.caption)
                                    Text(Weather.credits).font(.caption2).foregroundStyle(.secondary)
                                }
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(width: 400)
                                .padding()
                            }

                        Spacer()

                        if !g.done {
                            Button("New game") { requestNewGame() }
                                .disabled(busy)
                                .controlSize(.small)
                                .help("Start a new game (asks for confirmation before overwriting the active saved game)")
                        }
                    }
                    .font(.caption)
                }
                .padding(.horizontal, pad).padding(.vertical, 8)
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            }

            startupOverlay
        }
        .monospacedDigit()
        .frame(minWidth: 940, idealWidth: 1180, minHeight: 640, idealHeight: 780)
        .background(windowBg)
        .environment(\.uiMotionPolicy, motionPolicy)
        .sheet(isPresented: sheetPresented) {
            Group {
                switch ui.activeSheet {
                case .finances: financesSheet
                case .vehicle: vehicleSheet
                case .carMarket: carMarketSheet
                case .loanRepayment: loanRepaymentSheet
                case .none: EmptyView()
                }
            }
            .environment(\.uiMotionPolicy, motionPolicy)
        }
        .alert("Overwrite active saved game?", isPresented: $ui.showNewGameConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Overwrite & start new game", role: .destructive) {
                restart(confirmed: true)
            }
        } message: {
            if case .corruptSave = session.startupState {
                Text("This will replace the unreadable active save file with a fresh January game. Completed annual reports and leaderboards will not be affected.")
            } else {
                Text("This will permanently overwrite your active saved game (\(Season.monthName(g.monthIndex + 1)) · W\(g.week) · \(Game.days[g.day]), Cash \(money(g.disposableBalanceGrosz))). Completed annual reports and leaderboards will not be affected.")
            }
        }
        .onAppear {
            if session.recoveredCompletedResult != nil && notice.isEmpty {
                notice = "Previous completed year was already saved to rankings. Started a new game."
            }
        }
        .onDisappear { cancelSimulation() }
    }
}

// MARK: - Stylized 2D City Map Canvas (v0.37 PREVIEW — Pure Presentation View)

private struct StylizedCityMapCanvas: View {
    let elapsedSeconds: Double
    let durationSeconds: Double
    let remainingSeconds: Int
    let isSimulating: Bool
    let reduceMotion: Bool

    private func roofColor(for tone: MapBuildingBlock.RoofTone) -> Color {
        switch tone {
        case .terracotta: return Color(red: 0.56, green: 0.35, blue: 0.28)
        case .sandstone:  return Color(red: 0.55, green: 0.49, blue: 0.39)
        case .duskSlate:  return Color(red: 0.30, green: 0.38, blue: 0.44)
        case .sageStone:  return Color(red: 0.34, green: 0.44, blue: 0.39)
        case .warmOchre:  return Color(red: 0.59, green: 0.46, blue: 0.28)
        }
    }

    private func toCGPoint(_ p: MapPoint) -> CGPoint {
        CGPoint(x: p.x, y: p.y)
    }

    private func projectCG(_ norm: MapPoint, frame: MapSceneFrame) -> CGPoint {
        toCGPoint(MapAnimationProjection.projectPoint(norm, into: frame.contentRect, bounds: frame.canvasSize))
    }

    var body: some View {
        Canvas { context, size in
            let frame = MapAnimationProjection.project(
                elapsedSeconds: elapsedSeconds,
                durationSeconds: durationSeconds,
                remainingSeconds: remainingSeconds,
                isSimulating: isSimulating,
                reduceMotion: reduceMotion,
                canvasSize: MapSize(width: Double(size.width), height: Double(size.height))
            )
            guard frame.isValidCanvas else { return }

            let fullRect = CGRect(origin: .zero, size: size)
            let minDim = min(size.width, size.height)
            let scale = max(0.55, min(1.35, minDim / 230.0))

            // 1. Calm twilight-meadow stylized terrain backdrop
            context.fill(
                Path(fullRect),
                with: .linearGradient(
                    Gradient(colors: [
                        Color(red: 0.10, green: 0.155, blue: 0.175),
                        Color(red: 0.125, green: 0.19, blue: 0.195),
                        Color(red: 0.145, green: 0.20, blue: 0.185)
                    ]),
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: size.width, y: size.height)
                )
            )

            // Soft warm golden-hour horizon bloom in upper-left sky corner
            let sunOrigin = CGPoint(x: size.width * 0.18, y: size.height * 0.12)
            context.fill(
                Path(fullRect),
                with: .radialGradient(
                    Gradient(colors: [
                        Color(red: 0.98, green: 0.78, blue: 0.42).opacity(0.09 * frame.ambientWarmth),
                        Color(red: 0.95, green: 0.70, blue: 0.36).opacity(0.025),
                        .clear
                    ]),
                    center: sunOrigin,
                    startRadius: 4,
                    endRadius: max(size.width, size.height) * 0.62
                )
            )

            // Subtle topographic contour rings for hand-crafted cartographic calm
            for idx in 1...3 {
                let insetFrac = CGFloat(idx) * 0.11
                let contourRect = CGRect(
                    x: size.width * insetFrac * 0.6,
                    y: size.height * insetFrac * 0.5,
                    width: size.width * (1.0 - insetFrac * 1.15),
                    height: size.height * (1.0 - insetFrac * 0.95)
                )
                context.stroke(
                    Path(roundedRect: contourRect, cornerRadius: minDim * 0.22),
                    with: .color(Color(red: 0.78, green: 0.85, blue: 0.76).opacity(0.035)),
                    lineWidth: 1
                )
            }

            // 2. Stylized coastal canal along east/southeast edge
            if let firstShore = MapCityLayout.canalShoreline.first {
                var canalPath = Path()
                canalPath.move(to: CGPoint(x: firstShore.x * size.width, y: firstShore.y * size.height))
                for pt in MapCityLayout.canalShoreline.dropFirst() {
                    canalPath.addLine(to: CGPoint(x: pt.x * size.width, y: pt.y * size.height))
                }
                canalPath.closeSubpath()
                context.fill(
                    canalPath,
                    with: .linearGradient(
                        Gradient(colors: [
                            Color(red: 0.11, green: 0.24, blue: 0.30),
                            Color(red: 0.09, green: 0.20, blue: 0.27)
                        ]),
                        startPoint: CGPoint(x: size.width * 0.70, y: size.height * 0.30),
                        endPoint: CGPoint(x: size.width, y: size.height)
                    )
                )
                // Soft shoreline rim
                var shoreEdge = Path()
                let shorePoints = Array(MapCityLayout.canalShoreline.prefix(6))
                if let p0 = shorePoints.first {
                    shoreEdge.move(to: CGPoint(x: p0.x * size.width, y: p0.y * size.height))
                    for pt in shorePoints.dropFirst() {
                        shoreEdge.addLine(to: CGPoint(x: pt.x * size.width, y: pt.y * size.height))
                    }
                }
                context.stroke(
                    shoreEdge,
                    with: .color(Color(red: 0.44, green: 0.65, blue: 0.68).opacity(0.32)),
                    style: StrokeStyle(lineWidth: 2.0 * scale, lineCap: .round, lineJoin: .round)
                )
                // Gentle water shimmer lines
                var ripples = Path()
                ripples.move(to: CGPoint(x: size.width * 0.89, y: size.height * 0.64))
                ripples.addLine(to: CGPoint(x: size.width * 0.94, y: size.height * 0.62))
                ripples.move(to: CGPoint(x: size.width * 0.84, y: size.height * 0.83))
                ripples.addLine(to: CGPoint(x: size.width * 0.92, y: size.height * 0.80))
                context.stroke(
                    ripples,
                    with: .color(Color(red: 0.65, green: 0.86, blue: 0.88).opacity(0.18)),
                    style: StrokeStyle(lineWidth: 1.2 * scale, lineCap: .round)
                )
            }

            // 3. Calm meadow & park zones
            for park in MapCityLayout.parks {
                let center = projectCG(MapPoint(x: park.cx, y: park.cy), frame: frame)
                let rx = park.rx * frame.contentRect.width
                let ry = park.ry * frame.contentRect.height
                let rect = CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2)
                let meadowColor = park.isLush
                    ? Color(red: 0.17, green: 0.30, blue: 0.24)
                    : Color(red: 0.16, green: 0.27, blue: 0.22)
                context.fill(Path(ellipseIn: rect), with: .color(meadowColor.opacity(0.92)))
                context.stroke(
                    Path(ellipseIn: rect),
                    with: .color(Color(red: 0.44, green: 0.62, blue: 0.47).opacity(0.24)),
                    lineWidth: 1.0 * scale
                )
            }

            // Subtle walking path loop inside central park
            let parkCenter = projectCG(MapPoint(x: 0.48, y: 0.49), frame: frame)
            let walkRx = 0.068 * frame.contentRect.width
            let walkRy = 0.082 * frame.contentRect.height
            let walkRect = CGRect(x: parkCenter.x - walkRx, y: parkCenter.y - walkRy, width: walkRx * 2, height: walkRy * 2)
            context.stroke(
                Path(ellipseIn: walkRect),
                with: .color(Color(red: 0.82, green: 0.78, blue: 0.63).opacity(0.22)),
                style: StrokeStyle(lineWidth: 1.4 * scale, dash: [3.5 * scale, 3.0 * scale])
            )

            // 4. Secondary neighborhood streets
            var secondaryPath = Path()
            for seg in MapCityLayout.secondaryStreets {
                secondaryPath.move(to: projectCG(seg.from, frame: frame))
                secondaryPath.addLine(to: projectCG(seg.to, frame: frame))
            }
            let secondaryWidth = max(3.5, 6.5 * scale)
            context.stroke(
                secondaryPath,
                with: .color(Color(red: 0.30, green: 0.36, blue: 0.38).opacity(0.60)),
                style: StrokeStyle(lineWidth: secondaryWidth + 1.6, lineCap: .round, lineJoin: .round)
            )
            context.stroke(
                secondaryPath,
                with: .color(Color(red: 0.17, green: 0.22, blue: 0.25)),
                style: StrokeStyle(lineWidth: secondaryWidth, lineCap: .round, lineJoin: .round)
            )

            // 5. Main scenic closed city loop (same sampled geometry used by MapAnimationProjection)
            let loopSamples = MapAnimationProjection.sampledLoop
            var loopPath = Path()
            if let first = loopSamples.first {
                loopPath.move(to: projectCG(first, frame: frame))
                for pt in loopSamples.dropFirst() {
                    loopPath.addLine(to: projectCG(pt, frame: frame))
                }
                loopPath.closeSubpath()
            }

            let mainRoadWidth = max(7.0, 12.0 * scale)
            // Soft warm kerb shoulder
            context.stroke(
                loopPath,
                with: .color(Color(red: 0.44, green: 0.49, blue: 0.46).opacity(0.70)),
                style: StrokeStyle(lineWidth: mainRoadWidth + 2.8 * scale, lineCap: .round, lineJoin: .round)
            )
            // Smooth asphalt avenue
            context.stroke(
                loopPath,
                with: .color(Color(red: 0.165, green: 0.21, blue: 0.24)),
                style: StrokeStyle(lineWidth: mainRoadWidth, lineCap: .round, lineJoin: .round)
            )
            // Warm parchment dashed center line
            context.stroke(
                loopPath,
                with: .color(Color(red: 0.92, green: 0.84, blue: 0.62).opacity(0.28)),
                style: StrokeStyle(lineWidth: max(0.8, 1.15 * scale), lineCap: .round, dash: [5.0 * scale, 5.5 * scale])
            )

            // Subtle parked bay accent at North Plaza Avenue (loop start)
            let bayPt = projectCG(MapAnimationProjection.loopPoint(at: 0.0), frame: frame)
            let bayRing = CGRect(x: bayPt.x - 9.0 * scale, y: bayPt.y - 9.0 * scale, width: 18.0 * scale, height: 18.0 * scale)
            context.stroke(
                Path(ellipseIn: bayRing),
                with: .color(gold.opacity(frame.mode == .idle ? 0.28 : 0.12)),
                lineWidth: 1.0 * scale
            )

            // Subtle warm glowing motion trail behind the car when actively simulating
            if frame.car.isMoving, frame.trailPoints.count >= 2 {
                for idx in 1..<frame.trailPoints.count {
                    let frac = Double(idx) / Double(frame.trailPoints.count - 1)
                    var seg = Path()
                    seg.move(to: toCGPoint(frame.trailPoints[idx - 1]))
                    seg.addLine(to: toCGPoint(frame.trailPoints[idx]))
                    context.stroke(
                        seg,
                        with: .color(Color(red: 1.0, green: 0.80, blue: 0.34).opacity(0.05 + 0.26 * frac * frac)),
                        style: StrokeStyle(lineWidth: max(1.8, (2.2 + 2.4 * frac) * scale), lineCap: .round)
                    )
                }
            }

            // 6. Small stylized architectural building blocks with cast shadows & warm windows
            let shadowOffset = CGSize(width: 2.2 * scale, height: 2.6 * scale)
            for block in MapCityLayout.buildings {
                let topLeft = projectCG(MapPoint(x: block.x, y: block.y), frame: frame)
                let bw = max(4.0, block.width * frame.contentRect.width)
                let bh = max(4.0, block.height * frame.contentRect.height)
                let rect = CGRect(x: topLeft.x, y: topLeft.y, width: bw, height: bh)
                let corner = max(1.5, min(3.5, min(bw, bh) * 0.20))

                // Soft ground shadow
                let shadowRect = rect.offsetBy(dx: shadowOffset.width, dy: shadowOffset.height)
                context.fill(
                    Path(roundedRect: shadowRect, cornerRadius: corner),
                    with: .color(.black.opacity(0.32))
                )

                // Stylized roof block
                let baseTone = roofColor(for: block.tone)
                context.fill(
                    Path(roundedRect: rect, cornerRadius: corner),
                    with: .color(baseTone)
                )

                // Subtle roof ridge highlight
                let insetRect = rect.insetBy(dx: min(bw * 0.16, 2.2 * scale), dy: min(bh * 0.16, 2.2 * scale))
                if insetRect.width > 2 && insetRect.height > 2 {
                    context.stroke(
                        Path(roundedRect: insetRect, cornerRadius: max(1, corner * 0.6)),
                        with: .color(Color(red: 0.96, green: 0.90, blue: 0.76).opacity(0.20)),
                        lineWidth: 0.85 * scale
                    )
                }

                // Warm amber lit window accents
                if block.litWindows > 0 && bw >= 8 && bh >= 8 {
                    let winSize = max(1.6, min(2.8, min(bw, bh) * 0.18))
                    let count = min(2, block.litWindows)
                    for wIdx in 0..<count {
                        let wx = rect.minX + rect.width * (count == 1 ? 0.50 : (wIdx == 0 ? 0.34 : 0.66)) - winSize * 0.5
                        let wy = rect.minY + rect.height * 0.52 - winSize * 0.5
                        context.fill(
                            Path(roundedRect: CGRect(x: wx, y: wy, width: winSize, height: winSize), cornerRadius: 0.6),
                            with: .color(Color(red: 1.0, green: 0.84, blue: 0.46).opacity(0.72 * frame.ambientWarmth))
                        )
                    }
                }
            }

            // 7. Stylized layered trees (soft shadow + forest canopy + sunlit leaf highlight)
            for tree in MapCityLayout.trees {
                let pt = projectCG(MapPoint(x: tree.x, y: tree.y), frame: frame)
                let r = max(2.8, 5.2 * scale * tree.radiusFactor)
                let shadowRect = CGRect(x: pt.x - r + 1.4 * scale, y: pt.y - r + 1.8 * scale, width: r * 2, height: r * 2)
                context.fill(Path(ellipseIn: shadowRect), with: .color(.black.opacity(0.26)))

                let canopyRect = CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)
                let canopyColor = tree.isSunlit
                    ? Color(red: 0.27, green: 0.47, blue: 0.33)
                    : Color(red: 0.21, green: 0.39, blue: 0.29)
                context.fill(Path(ellipseIn: canopyRect), with: .color(canopyColor))

                let hiR = r * 0.52
                let hiRect = CGRect(x: pt.x - r * 0.48, y: pt.y - r * 0.52, width: hiR * 2, height: hiR * 2)
                context.fill(
                    Path(ellipseIn: hiRect),
                    with: .color(Color(red: 0.56, green: 0.74, blue: 0.47).opacity(tree.isSunlit ? 0.42 : 0.24))
                )
            }

            // 8. Warm street lantern light accents along the avenues
            for lamp in MapCityLayout.lamps {
                let pt = projectCG(MapPoint(x: lamp.x, y: lamp.y), frame: frame)
                let glowRadius = max(8.0, 17.0 * scale) * lamp.intensity
                let glowRect = CGRect(x: pt.x - glowRadius, y: pt.y - glowRadius, width: glowRadius * 2, height: glowRadius * 2)
                context.fill(
                    Path(ellipseIn: glowRect),
                    with: .radialGradient(
                        Gradient(colors: [
                            Color(red: 1.0, green: 0.82, blue: 0.40).opacity(0.22 * lamp.intensity * frame.ambientWarmth),
                            Color(red: 1.0, green: 0.76, blue: 0.32).opacity(0.06 * lamp.intensity),
                            .clear
                        ]),
                        center: pt,
                        startRadius: 0.5,
                        endRadius: glowRadius
                    )
                )
                let dotR = max(1.0, 1.5 * scale)
                context.fill(
                    Path(ellipseIn: CGRect(x: pt.x - dotR, y: pt.y - dotR, width: dotR * 2, height: dotR * 2)),
                    with: .color(Color(red: 1.0, green: 0.91, blue: 0.65).opacity(0.85 * frame.ambientWarmth))
                )
            }

            // 9. Little stylized taxi car on the fictional closed loop
            let carPt = toCGPoint(frame.car.position)
            let carLen = max(11.5, min(20.0, 15.5 * scale))
            let carWid = carLen * 0.56

            context.drawLayer { carCtx in
                carCtx.translateBy(x: carPt.x, y: carPt.y)
                carCtx.rotate(by: Angle(radians: frame.car.headingRadians))

                // Soft warm headlight cone when moving (or subtle glow in Reduced Motion)
                if frame.car.headlightsOpacity > 0.01 {
                    var beam = Path()
                    beam.move(to: CGPoint(x: carLen * 0.42, y: -carWid * 0.28))
                    beam.addLine(to: CGPoint(x: carLen * 2.15, y: -carWid * 0.95))
                    beam.addLine(to: CGPoint(x: carLen * 2.15, y: carWid * 0.95))
                    beam.addLine(to: CGPoint(x: carLen * 0.42, y: carWid * 0.28))
                    beam.closeSubpath()
                    carCtx.fill(
                        beam,
                        with: .linearGradient(
                            Gradient(colors: [
                                Color(red: 1.0, green: 0.90, blue: 0.58).opacity(0.38 * frame.car.headlightsOpacity),
                                Color(red: 1.0, green: 0.84, blue: 0.42).opacity(0.0)
                            ]),
                            startPoint: CGPoint(x: carLen * 0.42, y: 0),
                            endPoint: CGPoint(x: carLen * 2.15, y: 0)
                        )
                    )
                }

                // Soft ground shadow
                let shadowRect = CGRect(
                    x: -carLen * 0.50 + 1.2 * scale,
                    y: -carWid * 0.50 + 1.6 * scale,
                    width: carLen,
                    height: carWid
                )
                carCtx.fill(
                    Path(roundedRect: shadowRect, cornerRadius: carWid * 0.34),
                    with: .color(.black.opacity(0.42))
                )

                // Taxi body chassis in signature warm gold
                let bodyRect = CGRect(x: -carLen * 0.50, y: -carWid * 0.50, width: carLen, height: carWid)
                carCtx.fill(
                    Path(roundedRect: bodyRect, cornerRadius: carWid * 0.34),
                    with: .color(gold)
                )
                carCtx.stroke(
                    Path(roundedRect: bodyRect, cornerRadius: carWid * 0.34),
                    with: .color(Color(red: 0.55, green: 0.38, blue: 0.06).opacity(0.75)),
                    lineWidth: 0.9
                )

                // Front windshield & rear glass
                let frontGlass = CGRect(x: carLen * 0.08, y: -carWid * 0.34, width: carLen * 0.22, height: carWid * 0.68)
                carCtx.fill(
                    Path(roundedRect: frontGlass, cornerRadius: 1.2),
                    with: .color(Color(red: 0.14, green: 0.22, blue: 0.28))
                )
                let rearGlass = CGRect(x: -carLen * 0.34, y: -carWid * 0.32, width: carLen * 0.15, height: carWid * 0.64)
                carCtx.fill(
                    Path(roundedRect: rearGlass, cornerRadius: 1.0),
                    with: .color(Color(red: 0.14, green: 0.22, blue: 0.28).opacity(0.88))
                )

                // Tiny roof taxi sign
                let roofSign = CGRect(x: -carLen * 0.09, y: -carWid * 0.20, width: carLen * 0.11, height: carWid * 0.40)
                carCtx.fill(
                    Path(roundedRect: roofSign, cornerRadius: 0.8),
                    with: .color(Color(red: 1.0, green: 0.96, blue: 0.82))
                )

                // Tiny warm taillights
                let tailH = carWid * 0.22
                let leftTail = CGRect(x: -carLen * 0.51, y: -carWid * 0.36, width: carLen * 0.07, height: tailH)
                let rightTail = CGRect(x: -carLen * 0.51, y: carWid * 0.36 - tailH, width: carLen * 0.07, height: tailH)
                let tailColor = Color(red: 0.98, green: 0.36, blue: 0.24).opacity(frame.car.isMoving ? 0.92 : 0.45)
                carCtx.fill(Path(roundedRect: leftTail, cornerRadius: 0.6), with: .color(tailColor))
                carCtx.fill(Path(roundedRect: rightTail, cornerRadius: 0.6), with: .color(tailColor))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isSimulating
                            ? (reduceMotion ? "Stylized city map, static view for Reduce Motion" : "Stylized city map, taxi driving on loop")
                            : "Stylized city map, taxi parked")
    }
}
