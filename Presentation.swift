import Foundation

// MARK: - Pure UI Presentation State & Read-Only Projections (v0.38 PREVIEW)
// Strictly decoupled from engine state (Game), RNG, and persistence (ActiveGameSession).
// Expanding sections, switching tabs, opening/closing detail sheets, computing UI micro-animation
// policy/feedback, or projecting map animation frames never mutates Game, never draws RNG,
// and never triggers disk writes.

enum ActiveSheet: String, CaseIterable, Equatable, Identifiable {
    case finances
    case vehicle
    case carMarket
    case loanRepayment

    var id: String { rawValue }
}

enum FinanceTab: String, CaseIterable, Equatable, Identifiable {
    case overview = "Overview"
    case months = "Months"
    case weeks = "Weeks"
    case daily = "Daily"
    case ledgers = "Ledgers"

    var id: String { rawValue }
}

struct MainScreenAlert: Equatable, Identifiable {
    enum Kind: String, Equatable {
        case serviceToday
        case servicePending
        case serviceSoon
        case carMarketReady
        case loanPrepayReady
    }

    let kind: Kind
    let title: String
    let detail: String
    let isWarning: Bool

    var id: String { kind.rawValue }
}

struct DashboardPresentation: Equatable {
    var activeSheet: ActiveSheet? = nil
    var financeTab: FinanceTab = .overview
    var showLivingControls: Bool = false
    var showRulesPopover: Bool = false
    var selectedUpgradeCar: CarModel? = nil
    var loanPrepayInput: String = ""
    var showNewGameConfirm: Bool = false
    var rankingLevel: Vehicle = .easy
    var rankingBoard: ScoreBoard = .current
    var feedback: DashboardChangeFeedback = DashboardChangeFeedback()

    var isShowingFinances: Bool { activeSheet == .finances }
    var isShowingVehicle: Bool { activeSheet == .vehicle }
    var isShowingCarMarket: Bool { activeSheet == .carMarket }
    var isShowingLoanRepayment: Bool { activeSheet == .loanRepayment }

    mutating func toggleLivingControls() {
        showLivingControls.toggle()
    }

    mutating func openFinances(tab: FinanceTab = .overview) {
        financeTab = tab
        activeSheet = .finances
    }

    mutating func openVehicle() {
        activeSheet = .vehicle
    }

    mutating func openCarMarket(for game: Game) {
        guard !game.done else { return }
        selectedUpgradeCar = game.carMarketOptions.first(where: { game.canUpgradeCar(to: $0) })
            ?? game.carMarketOptions.first
        activeSheet = .carMarket
    }

    mutating func openLoanRepayment(for game: Game) {
        guard !game.done else { return }
        let maxAmt = game.maxLoanPrepaymentGrosz
        loanPrepayInput = maxAmt > 0 ? String(format: "%.2f", Double(maxAmt) / 100.0) : ""
        activeSheet = .loanRepayment
    }

    mutating func closeSheet() {
        if activeSheet == .carMarket {
            selectedUpgradeCar = nil
        } else if activeSheet == .loanRepayment {
            loanPrepayInput = ""
        }
        activeSheet = nil
    }

    mutating func resetForNewGame() {
        activeSheet = nil
        financeTab = .overview
        showLivingControls = false
        showRulesPopover = false
        selectedUpgradeCar = nil
        loanPrepayInput = ""
        showNewGameConfirm = false
        rankingBoard = .current
        feedback.clearDirections()
    }

    mutating func syncForYearComplete(game: Game) {
        activeSheet = nil
        selectedUpgradeCar = nil
        loanPrepayInput = ""
        rankingLevel = game.vehicle
        rankingBoard = .current
        financeTab = .months
    }
}

// MARK: - Pure UI Micro-Animation Policy & Committed-Change Feedback (v0.38 PREVIEW — Presentation Only)
// Strictly local, short, restrained UI transitions with zero global withAnimation, zero Task/timers,
// zero idle animation loops, zero numeric interpolation, and zero motion under Reduce Motion or test mode.

struct UIMotionPolicy: Equatable {
    static let pressDurationSeconds: Double = 0.15
    static let selectionDurationSeconds: Double = 0.18
    static let disclosureDurationSeconds: Double = 0.22
    static let stateTransitionDurationSeconds: Double = 0.22
    static let meterDurationSeconds: Double = 0.26
    static let highlightDurationSeconds: Double = 0.28
    static let pressScaleDown: Double = 0.975
    static let highlightMaxFillOpacity: Double = 0.13
    static let highlightMaxStrokeOpacity: Double = 0.56
    static let summaryHighlightMaxFillOpacity: Double = 0.08
    static let summaryHighlightMaxStrokeOpacity: Double = 0.36
    static let pulseEpsilon: Double = 0.001

    let reduceMotion: Bool
    let testMode: Bool

    var allowsMotion: Bool { !reduceMotion && !testMode }

    var effectivePressDuration: Double { allowsMotion ? Self.pressDurationSeconds : 0 }
    var effectiveSelectionDuration: Double { allowsMotion ? Self.selectionDurationSeconds : 0 }
    var effectiveDisclosureDuration: Double { allowsMotion ? Self.disclosureDurationSeconds : 0 }
    var effectiveStateTransitionDuration: Double { allowsMotion ? Self.stateTransitionDurationSeconds : 0 }
    var effectiveMeterDuration: Double { allowsMotion ? Self.meterDurationSeconds : 0 }
    var effectiveHighlightDuration: Double { allowsMotion ? Self.highlightDurationSeconds : 0 }

    func effectivePressScale(isPressed: Bool) -> Double {
        (allowsMotion && isPressed) ? Self.pressScaleDown : 1.0
    }

    static func pulseEnvelope(at progress: Double) -> Double {
        guard progress.isFinite else { return 0.0 }
        let raw = abs(sin(Double.pi * progress))
        return raw < pulseEpsilon ? 0.0 : min(1.0, raw)
    }

    static func normalizedMeterFraction(for value: Double) -> Double {
        guard value.isFinite else { return 0.0 }
        return min(1.0, max(0.0, value / 100.0))
    }
}

enum MetricChangeDirection: String, Equatable {
    case none
    case positive
    case negative
}

struct DashboardActionSnapshot: Equatable {
    let cashGrosz: Int
    let rating: Double
    let dailySummaryCount: Int
    let latestDailyRides: Int
    let latestDailyNetGrosz: Int

    init(
        cashGrosz: Int,
        rating: Double,
        dailySummaryCount: Int,
        latestDailyRides: Int,
        latestDailyNetGrosz: Int
    ) {
        self.cashGrosz = cashGrosz
        self.rating = rating
        self.dailySummaryCount = dailySummaryCount
        self.latestDailyRides = latestDailyRides
        self.latestDailyNetGrosz = latestDailyNetGrosz
    }

    init(game: Game) {
        let summaries = game.dailySummaries
        let latest = summaries.last
        self.cashGrosz = game.disposableBalanceGrosz
        self.rating = game.rating
        self.dailySummaryCount = summaries.count
        self.latestDailyRides = latest?.rides ?? 0
        self.latestDailyNetGrosz = latest?.netGrosz ?? 0
    }
}

struct DashboardChangeFeedback: Equatable {
    private(set) var cashPulseCount: Int = 0
    private(set) var cashDirection: MetricChangeDirection = .none
    private(set) var ratingPulseCount: Int = 0
    private(set) var ratingDirection: MetricChangeDirection = .none
    private(set) var dailySummaryPulseCount: Int = 0
    private(set) var dailySummaryActive: Bool = false

    mutating func recordCommittedChange(
        from before: DashboardActionSnapshot,
        to after: DashboardActionSnapshot,
        allowsMotion: Bool
    ) {
        guard allowsMotion else {
            clearDirections()
            return
        }

        if after.cashGrosz != before.cashGrosz {
            cashDirection = after.cashGrosz > before.cashGrosz ? .positive : .negative
            cashPulseCount += 1
        }

        if abs(after.rating - before.rating) > 1e-9 {
            ratingDirection = after.rating > before.rating ? .positive : .negative
            ratingPulseCount += 1
        }

        let summaryChanged =
            after.dailySummaryCount != before.dailySummaryCount ||
            after.latestDailyRides != before.latestDailyRides ||
            after.latestDailyNetGrosz != before.latestDailyNetGrosz
        if summaryChanged {
            dailySummaryActive = true
            dailySummaryPulseCount += 1
        }
    }

    mutating func clearDirections() {
        cashDirection = .none
        ratingDirection = .none
        dailySummaryActive = false
    }
}

enum DashboardProjection {
    static func rideEnergyCost(ride: Ride, shift: Shift) -> Double {
        shift.fatigue * Double(ride.time) / Double(Rules.limit)
    }

    static func rideDirectCostGrosz(ride: Ride) -> Int {
        ride.fuel + ride.fee
    }

    static func rideNetGrosz(ride: Ride) -> Int {
        ride.fare - ride.fuel - ride.fee
    }

    static func shortTierLabel(_ tier: Tier) -> String {
        switch tier {
        case .basic: return "Basic"
        case .standard: return "Std"
        case .premium: return "Prem"
        }
    }

    static func nextServiceDayText(for game: Game) -> String {
        if game.isServiceToday { return "Today (\(Game.days[game.day].prefix(3)))" }
        if game.servicePending {
            if game.done { return "Pending after year end" }
            if game.day + 1 < 7 { return "Tomorrow (\(Game.days[game.day + 1].prefix(3)))" }
            if game.week < game.lifestyles.count { return "Tomorrow (W\(game.week + 1)·Mon)" }
            return "After year end"
        }
        return String(format: "in %.1f km", game.remainingToServiceKm)
    }

    static func activePhaseLabel(for game: Game) -> String {
        if let s = game.shift {
            let todayRides = game.log.filter { $0.week == game.week && $0.day == game.day }.count
            let clockStr = String(format: "%02d:%02d", game.clock / 60, game.clock % 60)
            return "Mid-shift (\(s.name) \(clockStr) · \(todayRides) rides)"
        }
        if game.isServiceToday { return "Mandatory Service Day" }
        if game.plan[game.day] == .off { return "Day off" }
        return "Before \(game.plan[game.day].rawValue.lowercased()) shift"
    }

    static func mainAlerts(for game: Game) -> [MainScreenAlert] {
        guard !game.done else { return [] }
        var alerts: [MainScreenAlert] = []
        if game.isServiceToday {
            let fee = game.activeServiceCostGrosz == 0
                ? "0 PLN (incl. in rental)"
                : String(format: "%.2f PLN", Double(game.activeServiceCostGrosz) / 100.0)
            alerts.append(MainScreenAlert(
                kind: .serviceToday,
                title: "Service Day today",
                detail: "Mandatory · \(fee) · No driving",
                isWarning: true
            ))
        } else if game.servicePending {
            alerts.append(MainScreenAlert(
                kind: .servicePending,
                title: "Service \(nextServiceDayText(for: game))",
                detail: "Blocks car market & loan prepayment until completed",
                isWarning: true
            ))
        } else if game.wearPercent >= 90 {
            alerts.append(MainScreenAlert(
                kind: .serviceSoon,
                title: String(format: "Service in %.1f km", game.remainingToServiceKm),
                detail: String(format: "Wear %.1f%% · Mandatory at 15,000 km", game.wearPercent),
                isWarning: true
            ))
        }

        if game.hasAffordableUpgradeNow {
            let title = game.activeFinancing == .rental ? "Buy car · Ready" : "Change car · Ready"
            alerts.append(MainScreenAlert(
                kind: .carMarketReady,
                title: title,
                detail: "Month day 1 window open",
                isWarning: false
            ))
        }

        if game.hasLoanPrepaymentAvailableNow {
            alerts.append(MainScreenAlert(
                kind: .loanPrepayReady,
                title: "Repay loan · Ready",
                detail: String(format: "Up to %.2f PLN available", Double(game.maxLoanPrepaymentGrosz) / 100.0),
                isWarning: false
            ))
        }

        return alerts
    }

    static func ridesVisualPhase(for game: Game) -> String {
        if game.done { return "done" }
        if let s = game.shift { return "shift-\(s.name)-\(game.week)-\(game.day)" }
        if game.isServiceToday { return "service-\(game.week)-\(game.day)" }
        if let s = game.plan[game.day].shift { return "ready-\(s.name)-\(game.week)-\(game.day)" }
        return "off-\(game.week)-\(game.day)"
    }

    static func carBlockMessage(_ block: CarUpgradeBlock) -> String {
        switch block {
        case .notAnnual:
            return "Car market is available in annual career mode only."
        case .gameDone:
            return "Year complete — car market is closed."
        case .loanLocked:
            return "Active vehicle loan must be paid off first. Once loan balance reaches 0.00 PLN, active financing becomes Owned and standard owned-car rules apply."
        case .alreadyTopClass:
            return "You already own the top class (Toyota Camry · Premium 110%). Downgrades and re-buying are disabled in 0.38."
        case .servicePending:
            return "Mandatory Service Day is pending. Complete the service first — buying or selling a car cannot skip a pending service."
        case .notMonthStart:
            return "Car market actions are only available on the first day of a game month before starting a shift or closing the day."
        case .invalidTarget:
            return "Only upgrades to a strictly higher owned car class are allowed in 0.38."
        case .insufficientFunds(let shortfall):
            return String(format: "Insufficient cash — need %.2f PLN more (no debt allowed).", Double(shortfall) / 100.0)
        }
    }

    static func loanBlockMessage(_ block: LoanPrepaymentBlock) -> String {
        switch block {
        case .notAnnual:
            return "Loan prepayment is available in annual career mode only."
        case .gameDone:
            return "Year complete — loan prepayment is closed."
        case .noActiveLoan:
            return "No active vehicle loan to prepay."
        case .servicePending:
            return "Mandatory Service Day is pending. Complete the service first — loan prepayment is blocked while service is due."
        case .notMonthStart:
            return "Voluntary loan prepayment is only available on the first day of a game month before starting a shift or closing the day."
        case .noAvailableCash:
            return "No positive cash available for voluntary prepayment (disposable balance must be > 0.00 PLN)."
        case .nonPositiveAmount:
            return "Prepayment amount must be greater than 0.00 PLN (exact to the grosz)."
        case .exceedsAvailableCash(let available):
            return String(format: "Amount exceeds available disposable cash (%.2f PLN). No overdraft allowed.", Double(available) / 100.0)
        case .exceedsLoanBalance(let balance):
            return String(format: "Amount exceeds remaining loan balance (%.2f PLN).", Double(balance) / 100.0)
        }
    }
}

// MARK: - Pure 2D Stylized City Map Projection (v0.37 PREVIEW — Presentation Only)
// Purely deterministic projection of presentation time bound to WeekSimulation's monotonic token.
// Zero RNG, zero Game mutation, zero disk writes, zero economic timers, zero external assets/network.

struct MapPoint: Equatable {
    let x: Double
    let y: Double
}

struct MapSize: Equatable {
    let width: Double
    let height: Double
}

struct MapRect: Equatable {
    let minX: Double
    let minY: Double
    let width: Double
    let height: Double

    var maxX: Double { minX + width }
    var maxY: Double { minY + height }
}

enum MapAnimationMode: String, Equatable {
    case idle
    case animating
    case reducedMotion
}

struct MapAnimationClock: Equatable {
    private(set) var activeToken: UInt64? = nil
    private(set) var startedAtUptime: Double? = nil

    mutating func start(token: UInt64, now: Double) {
        activeToken = token
        startedAtUptime = now.isFinite ? now : 0
    }

    mutating func stop() {
        activeToken = nil
        startedAtUptime = nil
    }

    func elapsedSeconds(for token: UInt64?, now: Double, durationSeconds: Int, remainingSeconds: Int) -> Double {
        guard let token else { return 0 }
        let safeDuration = Double(max(0, durationSeconds))
        if let active = activeToken {
            guard active == token else { return 0 }
            if let start = startedAtUptime, now.isFinite, start.isFinite {
                let delta = max(0, now - start)
                return safeDuration > 0 ? min(safeDuration, delta) : 0
            }
        }
        let clampedRem = min(max(0, remainingSeconds), max(0, durationSeconds))
        return max(0, safeDuration - Double(clampedRem))
    }
}

struct MapCarPose: Equatable {
    let position: MapPoint
    let normalizedPosition: MapPoint
    let headingRadians: Double
    let progress: Double
    let isMoving: Bool
    let headlightsOpacity: Double
}

struct MapSceneFrame: Equatable {
    let mode: MapAnimationMode
    let isValidCanvas: Bool
    let canvasSize: MapSize
    let contentRect: MapRect
    let progress: Double
    let remainingSeconds: Int
    let car: MapCarPose
    let ambientWarmth: Double
    let trailPoints: [MapPoint]
}

struct MapBuildingBlock: Equatable {
    enum RoofTone: String, CaseIterable, Equatable {
        case terracotta
        case sandstone
        case duskSlate
        case sageStone
        case warmOchre
    }

    let x: Double
    let y: Double
    let width: Double
    let height: Double
    let tone: RoofTone
    let litWindows: Int
}

struct MapParkPatch: Equatable {
    let cx: Double
    let cy: Double
    let rx: Double
    let ry: Double
    let isLush: Bool
}

struct MapTreeNode: Equatable {
    let x: Double
    let y: Double
    let radiusFactor: Double
    let isSunlit: Bool
}

struct MapLampNode: Equatable {
    let x: Double
    let y: Double
    let intensity: Double
}

struct MapStreetSegment: Equatable {
    let from: MapPoint
    let to: MapPoint
}

enum MapCityLayout {
    // Closed scenic city loop vertices in normalized [0, 1] x [0, 1] space (strictly inside safe margins).
    static let loopVertices: [MapPoint] = [
        MapPoint(x: 0.36, y: 0.22), // North Plaza Bay (straight eastbound parked bay & start/finish)
        MapPoint(x: 0.61, y: 0.22), // North Boulevard East
        MapPoint(x: 0.77, y: 0.34), // East Canal Turn
        MapPoint(x: 0.77, y: 0.58), // Waterfront Avenue
        MapPoint(x: 0.63, y: 0.75), // South Bridge Bend
        MapPoint(x: 0.36, y: 0.75), // South Market Street
        MapPoint(x: 0.16, y: 0.62), // West Garden Corner
        MapPoint(x: 0.16, y: 0.35), // West Old-Town Avenue
        MapPoint(x: 0.25, y: 0.22)  // Northwest Plaza Entry
    ]

    // Secondary neighborhood streets for readable city grid context (all endpoints within [0, 1] x [0, 1]).
    static let secondaryStreets: [MapStreetSegment] = [
        MapStreetSegment(from: MapPoint(x: 0.02, y: 0.35), to: MapPoint(x: 0.16, y: 0.35)),
        MapStreetSegment(from: MapPoint(x: 0.02, y: 0.62), to: MapPoint(x: 0.16, y: 0.62)),
        MapStreetSegment(from: MapPoint(x: 0.25, y: 0.03), to: MapPoint(x: 0.25, y: 0.22)),
        MapStreetSegment(from: MapPoint(x: 0.50, y: 0.03), to: MapPoint(x: 0.50, y: 0.22)),
        MapStreetSegment(from: MapPoint(x: 0.61, y: 0.03), to: MapPoint(x: 0.61, y: 0.22)),
        MapStreetSegment(from: MapPoint(x: 0.36, y: 0.75), to: MapPoint(x: 0.36, y: 0.96)),
        MapStreetSegment(from: MapPoint(x: 0.63, y: 0.75), to: MapPoint(x: 0.63, y: 0.96)),
        MapStreetSegment(from: MapPoint(x: 0.16, y: 0.48), to: MapPoint(x: 0.38, y: 0.48)),
        MapStreetSegment(from: MapPoint(x: 0.58, y: 0.48), to: MapPoint(x: 0.77, y: 0.48)),
        MapStreetSegment(from: MapPoint(x: 0.36, y: 0.22), to: MapPoint(x: 0.36, y: 0.38)),
        MapStreetSegment(from: MapPoint(x: 0.58, y: 0.58), to: MapPoint(x: 0.58, y: 0.75)),
        MapStreetSegment(from: MapPoint(x: 0.77, y: 0.34), to: MapPoint(x: 0.94, y: 0.20))
    ]

    // Stylized coastal canal polygon on the eastern/southeastern edge.
    static let canalShoreline: [MapPoint] = [
        MapPoint(x: 1.00, y: 0.28),
        MapPoint(x: 0.91, y: 0.38),
        MapPoint(x: 0.87, y: 0.56),
        MapPoint(x: 0.83, y: 0.74),
        MapPoint(x: 0.74, y: 0.88),
        MapPoint(x: 0.69, y: 1.00),
        MapPoint(x: 1.00, y: 1.00)
    ]

    // Calm meadow & park zones.
    static let parks: [MapParkPatch] = [
        MapParkPatch(cx: 0.48, cy: 0.49, rx: 0.115, ry: 0.145, isLush: true),   // Central sunlit park
        MapParkPatch(cx: 0.11, cy: 0.15, rx: 0.085, ry: 0.105, isLush: true),   // Northwest grove
        MapParkPatch(cx: 0.12, cy: 0.83, rx: 0.095, ry: 0.105, isLush: false),  // Southwest garden
        MapParkPatch(cx: 0.74, cy: 0.14, rx: 0.090, ry: 0.085, isLush: false),  // Northeast terrace park
        MapParkPatch(cx: 0.83, cy: 0.46, rx: 0.032, ry: 0.110, isLush: true)    // Canal greenbelt
    ]

    // Small stylized architectural building blocks tucked cleanly between streets.
    static let buildings: [MapBuildingBlock] = [
        // North district
        MapBuildingBlock(x: 0.285, y: 0.055, width: 0.058, height: 0.085, tone: .terracotta, litWindows: 2),
        MapBuildingBlock(x: 0.355, y: 0.065, width: 0.048, height: 0.075, tone: .sandstone, litWindows: 1),
        MapBuildingBlock(x: 0.415, y: 0.050, width: 0.060, height: 0.090, tone: .duskSlate, litWindows: 2),
        MapBuildingBlock(x: 0.525, y: 0.060, width: 0.062, height: 0.082, tone: .warmOchre, litWindows: 2),
        // West district
        MapBuildingBlock(x: 0.040, y: 0.395, width: 0.065, height: 0.085, tone: .sandstone, litWindows: 1),
        MapBuildingBlock(x: 0.045, y: 0.500, width: 0.060, height: 0.080, tone: .terracotta, litWindows: 2),
        // Inner-west old-town blocks
        MapBuildingBlock(x: 0.215, y: 0.300, width: 0.058, height: 0.095, tone: .warmOchre, litWindows: 2),
        MapBuildingBlock(x: 0.285, y: 0.315, width: 0.048, height: 0.080, tone: .duskSlate, litWindows: 1),
        MapBuildingBlock(x: 0.215, y: 0.525, width: 0.054, height: 0.088, tone: .sageStone, litWindows: 1),
        MapBuildingBlock(x: 0.282, y: 0.535, width: 0.060, height: 0.095, tone: .terracotta, litWindows: 2),
        // Inner-north & inner-south flanking central park
        MapBuildingBlock(x: 0.405, y: 0.275, width: 0.056, height: 0.065, tone: .sandstone, litWindows: 1),
        MapBuildingBlock(x: 0.495, y: 0.278, width: 0.064, height: 0.062, tone: .terracotta, litWindows: 2),
        MapBuildingBlock(x: 0.415, y: 0.635, width: 0.058, height: 0.062, tone: .warmOchre, litWindows: 2),
        MapBuildingBlock(x: 0.495, y: 0.632, width: 0.054, height: 0.065, tone: .duskSlate, litWindows: 1),
        // Inner-east waterfront blocks
        MapBuildingBlock(x: 0.615, y: 0.310, width: 0.056, height: 0.095, tone: .duskSlate, litWindows: 2),
        MapBuildingBlock(x: 0.682, y: 0.335, width: 0.044, height: 0.080, tone: .sandstone, litWindows: 1),
        MapBuildingBlock(x: 0.620, y: 0.528, width: 0.058, height: 0.090, tone: .terracotta, litWindows: 2),
        MapBuildingBlock(x: 0.688, y: 0.522, width: 0.042, height: 0.075, tone: .sageStone, litWindows: 1),
        // South district
        MapBuildingBlock(x: 0.245, y: 0.810, width: 0.064, height: 0.085, tone: .sageStone, litWindows: 1),
        MapBuildingBlock(x: 0.400, y: 0.815, width: 0.068, height: 0.082, tone: .sandstone, litWindows: 2),
        MapBuildingBlock(x: 0.488, y: 0.818, width: 0.056, height: 0.080, tone: .terracotta, litWindows: 1),
        MapBuildingBlock(x: 0.558, y: 0.812, width: 0.048, height: 0.078, tone: .warmOchre, litWindows: 1),
        // Northeast hilltop terrace
        MapBuildingBlock(x: 0.855, y: 0.075, width: 0.058, height: 0.082, tone: .sandstone, litWindows: 2),
        MapBuildingBlock(x: 0.922, y: 0.095, width: 0.046, height: 0.072, tone: .terracotta, litWindows: 1)
    ]

    // Stylized trees distributed around parks and avenues.
    static let trees: [MapTreeNode] = [
        // Central park grove
        MapTreeNode(x: 0.435, y: 0.445, radiusFactor: 1.05, isSunlit: true),
        MapTreeNode(x: 0.475, y: 0.415, radiusFactor: 0.90, isSunlit: false),
        MapTreeNode(x: 0.525, y: 0.445, radiusFactor: 1.10, isSunlit: true),
        MapTreeNode(x: 0.455, y: 0.540, radiusFactor: 0.95, isSunlit: false),
        MapTreeNode(x: 0.515, y: 0.545, radiusFactor: 1.00, isSunlit: true),
        MapTreeNode(x: 0.488, y: 0.490, radiusFactor: 0.82, isSunlit: true),
        // Northwest grove
        MapTreeNode(x: 0.075, y: 0.115, radiusFactor: 1.05, isSunlit: true),
        MapTreeNode(x: 0.125, y: 0.095, radiusFactor: 0.92, isSunlit: false),
        MapTreeNode(x: 0.155, y: 0.145, radiusFactor: 0.85, isSunlit: true),
        MapTreeNode(x: 0.095, y: 0.195, radiusFactor: 0.96, isSunlit: false),
        // Southwest garden
        MapTreeNode(x: 0.075, y: 0.790, radiusFactor: 0.95, isSunlit: true),
        MapTreeNode(x: 0.125, y: 0.845, radiusFactor: 1.08, isSunlit: false),
        MapTreeNode(x: 0.165, y: 0.815, radiusFactor: 0.84, isSunlit: true),
        // Northeast & waterfront trees
        MapTreeNode(x: 0.715, y: 0.125, radiusFactor: 0.96, isSunlit: true),
        MapTreeNode(x: 0.765, y: 0.155, radiusFactor: 0.86, isSunlit: false),
        MapTreeNode(x: 0.830, y: 0.395, radiusFactor: 0.82, isSunlit: true),
        MapTreeNode(x: 0.826, y: 0.495, radiusFactor: 0.90, isSunlit: false),
        MapTreeNode(x: 0.812, y: 0.585, radiusFactor: 0.80, isSunlit: true),
        MapTreeNode(x: 0.720, y: 0.720, radiusFactor: 0.86, isSunlit: true)
    ]

    // Warm street lantern accents positioned gently along the scenic avenues.
    static let lamps: [MapLampNode] = [
        MapLampNode(x: 0.25, y: 0.22, intensity: 1.00),
        MapLampNode(x: 0.43, y: 0.22, intensity: 0.85),
        MapLampNode(x: 0.61, y: 0.22, intensity: 0.95),
        MapLampNode(x: 0.77, y: 0.34, intensity: 0.92),
        MapLampNode(x: 0.77, y: 0.54, intensity: 0.88),
        MapLampNode(x: 0.63, y: 0.75, intensity: 0.95),
        MapLampNode(x: 0.48, y: 0.75, intensity: 0.82),
        MapLampNode(x: 0.33, y: 0.74, intensity: 0.85),
        MapLampNode(x: 0.16, y: 0.62, intensity: 0.90),
        MapLampNode(x: 0.16, y: 0.38, intensity: 0.88),
        MapLampNode(x: 0.48, y: 0.49, intensity: 0.78)
    ]
}

enum MapAnimationProjection {
    static let targetFPS: Double = 24.0
    static let frameIntervalSeconds: Double = 1.0 / targetFPS
    static let minDrawableDimension: Double = 16.0
    static let lapsPerSimulation: Double = 1.0
    static let trailSampleCount: Int = 14
    static let trailSpanProgress: Double = 0.095

    // Precomputed C1-smooth closed loop with uniform arc-length parameterization (240 segments).
    private static let denseLoop: [MapPoint] = buildUniformClosedLoop(
        vertices: MapCityLayout.loopVertices,
        cornerRadius: 0.055,
        arcSubdivisions: 14,
        uniformSamples: 240
    )

    static var sampledLoop: [MapPoint] { denseLoop }

    private static func buildUniformClosedLoop(
        vertices: [MapPoint],
        cornerRadius: Double,
        arcSubdivisions: Int,
        uniformSamples: Int
    ) -> [MapPoint] {
        guard vertices.count >= 3 else { return vertices }
        let n = vertices.count
        var rawPoints: [MapPoint] = []
        rawPoints.reserveCapacity(n * (arcSubdivisions + 2))

        for i in 0..<n {
            let prev = vertices[(i - 1 + n) % n]
            let curr = vertices[i]
            let next = vertices[(i + 1) % n]

            let inDX = curr.x - prev.x
            let inDY = curr.y - prev.y
            let inLen = hypot(inDX, inDY)

            let outDX = next.x - curr.x
            let outDY = next.y - curr.y
            let outLen = hypot(outDX, outDY)

            let trim = min(cornerRadius, inLen * 0.32, outLen * 0.32)
            let p0 = MapPoint(x: curr.x - (inDX / max(1e-9, inLen)) * trim,
                              y: curr.y - (inDY / max(1e-9, inLen)) * trim)
            let p2 = MapPoint(x: curr.x + (outDX / max(1e-9, outLen)) * trim,
                              y: curr.y + (outDY / max(1e-9, outLen)) * trim)

            for step in 0...arcSubdivisions {
                let u = Double(step) / Double(arcSubdivisions)
                let inv = 1.0 - u
                let bx = inv * inv * p0.x + 2.0 * inv * u * curr.x + u * u * p2.x
                let by = inv * inv * p0.y + 2.0 * inv * u * curr.y + u * u * p2.y
                rawPoints.append(MapPoint(x: bx, y: by))
            }
        }

        // Compute cumulative arc length along the closed curve (including closing segment back to rawPoints[0]).
        let m = rawPoints.count
        var cumLen = [Double](repeating: 0, count: m + 1)
        for i in 0..<m {
            let a = rawPoints[i]
            let b = rawPoints[(i + 1) % m]
            cumLen[i + 1] = cumLen[i] + hypot(b.x - a.x, b.y - a.y)
        }
        let totalLen = cumLen[m]
        guard totalLen > 1e-9 else { return [vertices[0]] }

        var uniform: [MapPoint] = []
        uniform.reserveCapacity(uniformSamples)
        var seg = 0
        for k in 0..<uniformSamples {
            let target = totalLen * Double(k) / Double(uniformSamples)
            while seg + 1 < m && cumLen[seg + 1] < target {
                seg += 1
            }
            let segStart = cumLen[seg]
            let segEnd = cumLen[seg + 1]
            let span = max(1e-12, segEnd - segStart)
            let f = min(1.0, max(0.0, (target - segStart) / span))
            let a = rawPoints[seg]
            let b = rawPoints[(seg + 1) % m]
            uniform.append(MapPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f))
        }
        return uniform
    }

    static func normalizedProgress(elapsedSeconds: Double, durationSeconds: Double) -> Double {
        guard durationSeconds.isFinite, durationSeconds > 0 else { return 0 }
        if elapsedSeconds.isNaN { return 0 }
        if elapsedSeconds <= 0 { return 0 }
        if elapsedSeconds >= durationSeconds { return 1 }
        return elapsedSeconds / durationSeconds
    }

    static func loopPoint(at progress: Double) -> MapPoint {
        let count = denseLoop.count
        guard count > 0 else { return MapPoint(x: 0.5, y: 0.5) }
        let finiteProgress = progress.isFinite ? progress : 0
        var wrapped = finiteProgress.truncatingRemainder(dividingBy: 1.0)
        if wrapped < 0 { wrapped += 1.0 }
        let exact = wrapped * Double(count)
        let idx0 = Int(floor(exact)) % count
        let idx1 = (idx0 + 1) % count
        let frac = exact - floor(exact)
        let p0 = denseLoop[idx0]
        let p1 = denseLoop[idx1]
        return MapPoint(
            x: p0.x + (p1.x - p0.x) * frac,
            y: p0.y + (p1.y - p0.y) * frac
        )
    }

    static func sanitizeCanvasSize(_ size: MapSize) -> MapSize {
        let w = (size.width.isFinite && size.width > 0) ? size.width : 0
        let h = (size.height.isFinite && size.height > 0) ? size.height : 0
        return MapSize(width: w, height: h)
    }

    static func projectPoint(_ normalized: MapPoint, into rect: MapRect, bounds: MapSize) -> MapPoint {
        let nx = normalized.x.isFinite ? min(1.0, max(0.0, normalized.x)) : 0.5
        let ny = normalized.y.isFinite ? min(1.0, max(0.0, normalized.y)) : 0.5
        let rawX = rect.minX + nx * rect.width
        let rawY = rect.minY + ny * rect.height
        let clampedX = min(bounds.width, max(0.0, rawX.isFinite ? rawX : 0))
        let clampedY = min(bounds.height, max(0.0, rawY.isFinite ? rawY : 0))
        return MapPoint(x: clampedX, y: clampedY)
    }

    static func project(
        elapsedSeconds: Double,
        durationSeconds: Double,
        remainingSeconds: Int,
        isSimulating: Bool,
        reduceMotion: Bool,
        canvasSize: MapSize
    ) -> MapSceneFrame {
        let safeSize = sanitizeCanvasSize(canvasSize)
        let isValid = safeSize.width >= minDrawableDimension && safeSize.height >= minDrawableDimension
        let inset = isValid ? min(12.0, min(safeSize.width, safeSize.height) * 0.06) : 0
        let contentRect = MapRect(
            minX: inset,
            minY: inset,
            width: max(0, safeSize.width - inset * 2),
            height: max(0, safeSize.height - inset * 2)
        )

        let mode: MapAnimationMode
        if !isSimulating {
            mode = .idle
        } else if reduceMotion {
            mode = .reducedMotion
        } else {
            mode = .animating
        }

        let safeMaxRemaining = (durationSeconds.isFinite && durationSeconds > 0) ? Int(ceil(durationSeconds)) : 0
        let safeRemaining = isSimulating ? min(max(0, remainingSeconds), max(0, safeMaxRemaining)) : 0

        let rawProgress = (mode == .animating)
            ? normalizedProgress(elapsedSeconds: elapsedSeconds, durationSeconds: durationSeconds)
            : 0.0
        let loopPhase = rawProgress * lapsPerSimulation

        let normPos = loopPoint(at: loopPhase)
        let pos = projectPoint(normPos, into: contentRect, bounds: safeSize)

        // Compute tangent in actual canvas pixel space so car aligns accurately with rendered road at any aspect ratio.
        let eps = 0.0025
        let ahead = projectPoint(loopPoint(at: loopPhase + eps), into: contentRect, bounds: safeSize)
        let behind = projectPoint(loopPoint(at: loopPhase - eps), into: contentRect, bounds: safeSize)
        let dx = ahead.x - behind.x
        let dy = ahead.y - behind.y
        let heading: Double
        if hypot(dx, dy) > 1e-6 {
            heading = atan2(dy, dx)
        } else {
            let nAhead = loopPoint(at: loopPhase + eps)
            let nBehind = loopPoint(at: loopPhase - eps)
            let ndx = nAhead.x - nBehind.x
            let ndy = nAhead.y - nBehind.y
            heading = hypot(ndx, ndy) > 1e-9 ? atan2(ndy, ndx) : 0.0
        }

        let isMoving = (mode == .animating)
        let headlights: Double = (mode == .animating) ? 0.90 : (mode == .reducedMotion ? 0.35 : 0.0)
        let warmth: Double = (mode == .animating)
            ? (0.93 + 0.07 * sin(rawProgress * 2.0 * Double.pi * 2.0))
            : 0.94

        var trail: [MapPoint] = []
        if isMoving && isValid {
            trail.reserveCapacity(trailSampleCount + 1)
            for i in 0...trailSampleCount {
                let backFraction = Double(trailSampleCount - i) / Double(trailSampleCount)
                let p = loopPhase - backFraction * trailSpanProgress
                trail.append(projectPoint(loopPoint(at: p), into: contentRect, bounds: safeSize))
            }
        }

        let car = MapCarPose(
            position: pos,
            normalizedPosition: normPos,
            headingRadians: heading.isFinite ? heading : 0.0,
            progress: rawProgress,
            isMoving: isMoving,
            headlightsOpacity: headlights
        )

        return MapSceneFrame(
            mode: mode,
            isValidCanvas: isValid,
            canvasSize: safeSize,
            contentRect: contentRect,
            progress: rawProgress,
            remainingSeconds: safeRemaining,
            car: car,
            ambientWarmth: warmth.isFinite ? warmth : 0.94,
            trailPoints: trail
        )
    }
}
