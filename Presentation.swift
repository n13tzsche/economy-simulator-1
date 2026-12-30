import Foundation

// MARK: - Pure UI Presentation State & Read-Only Projections (v0.36 PREVIEW)
// Strictly decoupled from engine state (Game), RNG, and persistence (ActiveGameSession).
// Expanding sections, switching tabs, or opening/closing detail sheets never mutates Game,
// never draws RNG, and never triggers disk writes.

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

    static func carBlockMessage(_ block: CarUpgradeBlock) -> String {
        switch block {
        case .notAnnual:
            return "Car market is available in annual career mode only."
        case .gameDone:
            return "Year complete — car market is closed."
        case .loanLocked:
            return "Active vehicle loan must be paid off first. Once loan balance reaches 0.00 PLN, active financing becomes Owned and standard owned-car rules apply."
        case .alreadyTopClass:
            return "You already own the top class (Toyota Camry · Premium 110%). Downgrades and re-buying are disabled in 0.36."
        case .servicePending:
            return "Mandatory Service Day is pending. Complete the service first — buying or selling a car cannot skip a pending service."
        case .notMonthStart:
            return "Car market actions are only available on the first day of a game month before starting a shift or closing the day."
        case .invalidTarget:
            return "Only upgrades to a strictly higher owned car class are allowed in 0.36."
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
