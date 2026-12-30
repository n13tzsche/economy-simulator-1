import Foundation

enum GameCalendar {
    static let lengths = [4,4,5,4,4,5,4,4,5,4,4,5]
    static let monthsByWeek = lengths.enumerated().flatMap { Array(repeating:$0.offset,count:$0.element) }
    static let days = monthsByWeek.count * 7
    static func accrual(_ amount:Int, offset:Int, days:Int, period:Int) -> Int {
        func cumulative(_ n:Int) -> Int { (amount*n + period/2)/period }
        return cumulative(offset+days)-cumulative(offset)
    }
}

struct Shift:Equatable {
    let name:String, start:Int, duration:ClosedRange<Int>, wait:ClosedRange<Int>, speed:Int, fatigue:Double
    func availableMinutes(energy:Double) -> Int {
        min(Rules.limit,Int(ceil(energy*Double(Rules.limit)/fatigue)))
    }
    func farePercent(day:Int) -> Int {
        if day == 4 || day == 5 { return 100 } // Friday and Saturday
        return start == Shift.morning.start ? 95 : 90
    }
    static let morning = Shift(name:"Morning", start:7, duration:10...23, wait:2...6, speed:26, fatigue:42)
    static let evening = Shift(name:"Evening", start:16, duration:24...44, wait:4...10, speed:35, fatigue:65)
}
enum Tier:String, Codable, CaseIterable {
    case basic = "Basic", standard = "Standard", premium = "Premium"

    var foodPlan:(grosz:Int, energy:Double) {
        switch self {
        case .basic: return (6000,40)
        case .standard: return (8000,50)
        case .premium: return (10000,60)
        }
    }
    var entertainmentPlan:(grosz:Int, relief:Double) {
        switch self {
        case .basic: return (0,0.8)
        case .standard: return (2000,1)
        case .premium: return (4000,1.2)
        }
    }
}

struct Lifestyle:Codable, Equatable {
    var food:Tier = .standard
    var entertainment:Tier = .standard
}

extension Tier {
    var housingPlan:(grosz:Int, quality:Double) {
        switch self {
        case .basic: return (150000,0.75)
        case .standard: return (225000,0.875)
        case .premium: return (300000,1)
        }
    }
}

enum Rules {
    static let billingPeriodDays=28
    static let limit=480
    static let taxRatePercent=12
    static let loanInterestRatePercent=0
    static let serviceIntervalTenthsKm=150_000
    static let minRating=1.0
    static let maxRating=5.0
    static let initialRating=4.2
    static let neutralRating=4.2
    static let maxAchievableRating=4.8
    static let ratingWeight=0.1
    static let qualityFatigueSlope=1.8
    static func effectiveOccupancy(demand:Int, rating:Double) -> Double {
        let base = Double(min(100, demand))
        let r = min(maxRating, max(minRating, rating))
        let raw: Double
        if r >= neutralRating {
            raw = base + (100.0 - base) * max(0.0, 10.0 * r - 10.0 * neutralRating) / 10.0
        } else {
            raw = base - (10.0 * neutralRating - 10.0 * r)
        }
        return min(100.0, max(1.0, raw))
    }
    static func shiftQuality(fatigueBeforeSleep:Double) -> Double {
        let fatigue = min(100.0, max(0.0, fatigueBeforeSleep))
        return min(maxAchievableRating, max(minRating, maxAchievableRating - qualityFatigueSlope * fatigue / 100.0))
    }
    static func nextRating(current:Double, fatigueBeforeSleep:Double, completedRides:Int) -> Double {
        let clampedCurrent = min(maxAchievableRating, max(minRating, current))
        guard completedRides > 0 else { return clampedCurrent }
        let quality = shiftQuality(fatigueBeforeSleep:fatigueBeforeSleep)
        return min(maxAchievableRating, max(minRating, (1.0 - ratingWeight) * clampedCurrent + ratingWeight * quality))
    }
    static func incomeTax(base:Int) -> Int {
        base > 0 ? (base * taxRatePercent + 50) / 100 : 0
    }
    static func parsePLNToGrosz(_ raw: String) -> Int? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: ",", with: ".")
        guard !trimmed.isEmpty, !trimmed.hasPrefix("-"), !trimmed.hasPrefix("+") else { return nil }
        let parts = trimmed.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count <= 2 else { return nil }
        let wholeStr = String(parts[0])
        let fracStr = parts.count == 2 ? String(parts[1]) : ""
        guard !wholeStr.isEmpty || !fracStr.isEmpty else { return nil }
        guard wholeStr.allSatisfy({ $0.isASCII && $0.isNumber }),
              fracStr.allSatisfy({ $0.isASCII && $0.isNumber }),
              fracStr.count <= 2 else { return nil }
        let whole = wholeStr.isEmpty ? 0 : Int(wholeStr)
        guard let w = whole else { return nil }
        let frac: Int
        switch fracStr.count {
        case 0: frac = 0
        case 1: guard let d = Int(fracStr) else { return nil }; frac = d * 10
        case 2: guard let d = Int(fracStr) else { return nil }; frac = d
        default: return nil
        }
        let (mul, overflow1) = w.multipliedReportingOverflow(by: 100)
        guard !overflow1 else { return nil }
        let (sum, overflow2) = mul.addingReportingOverflow(frac)
        guard !overflow2 else { return nil }
        return sum
    }
    static func isServiceDue(distanceTenthsKm:Int) -> Bool {
        distanceTenthsKm >= serviceIntervalTenthsKm
    }
    static func remainingToServiceTenthsKm(distanceTenthsKm:Int) -> Int {
        max(0, serviceIntervalTenthsKm - distanceTenthsKm)
    }
    static func wearPercent(distanceTenthsKm:Int) -> Double {
        min(100, max(0, Double(distanceTenthsKm) * 100 / Double(serviceIntervalTenthsKm)))
    }
    static func fatigueGain(_ spent:Double) -> Double { spent/10 + 0.15*max(0,spent-50) }
    static func beforeSleep(fatigue:Double, spent:Double) -> Double {
        min(100,max(0,fatigue+fatigueGain(spent)))
    }
    static func sleepRecovery(_ fatigueBeforeSleep:Double, food:Tier = .standard, housing:Tier = .premium) -> Double {
        let base=food.foodPlan.energy*housing.housingPlan.quality
        return min(base,max(0,base*(1-fatigueBeforeSleep/100)))
    }
    static func nightRelief(_ endEnergy:Double, entertainment:Tier = .standard, housing:Tier = .premium) -> Double {
        (endEnergy >= 50 ? 5 : endEnergy >= 25 ? 2.5 : 1.25) * entertainment.entertainmentPlan.relief * housing.housingPlan.quality
    }
    static let price=6.50, consumption=8.0, base=7.0, rate=2.60
}
struct Ride:Codable, Equatable {
    let minutes:Int, wait:Int, tenths:Int, farePercent:Int
    var conditions:Conditions = .dry
    private(set) var vehicle: Vehicle = .easy
    private(set) var carModel: CarModel = .yaris
    private(set) var surgePercent: Int = 0
    init(minutes:Int, wait:Int, tenths:Int, farePercent:Int, conditions:Conditions = .dry, vehicle:Vehicle = .easy, carModel:CarModel? = nil, surgePercent:Int = 0) {
        self.minutes = minutes
        self.wait = wait
        self.tenths = tenths
        self.farePercent = farePercent
        self.conditions = conditions
        self.vehicle = vehicle
        self.carModel = carModel ?? vehicle.startingCar
        self.surgePercent = surgePercent
    }
    var km:Double { Double(tenths)/10 }
    var fullFare:Int { Int(((Rules.base + km*Rules.rate)*100).rounded()) }
    // Amounts in grosz. Round each charge half up before computing the next.
    var fare:Int {
        let weekdayFare = (fullFare * farePercent + 50) / 100
        let weatherFare = (weekdayFare * conditions.farePercent + 50) / 100
        let classFare = (weatherFare * carModel.farePercent + 50) / 100
        return (classFare * (100 + surgePercent) + 50) / 100
    }
    var fee:Int { (fare + 5) / 10 }
    var fuel:Int { Int((km*Rules.consumption*Rules.price).rounded()) }
    var time:Int { minutes+wait }
}
struct Entry:Identifiable, Codable, Equatable {
    let id:Int, week:Int, day:Int, end:Int, ride:Ride
}
enum Choice:String, Codable, CaseIterable {
    case morning="Morning", evening="Evening", off="Day off", service="Service"
    var shift:Shift? {
        switch self {
        case .morning: return .morning
        case .evening: return .evening
        case .off, .service: return nil
        }
    }
}
enum CarModel: String, Codable, CaseIterable {
    case yaris = "Toyota Yaris"
    case corolla = "Toyota Corolla"
    case camry = "Toyota Camry"

    static let resaleRatePercent = 80
    static let resaleFloorRatePercent = 40
    static let resaleDepreciationPercentPointsPerStep = 2
    static let resaleDepreciationStepTenthsKm = 100_000
    static let resaleFloorOdometerTenthsKm = (resaleRatePercent - resaleFloorRatePercent) * resaleDepreciationStepTenthsKm / resaleDepreciationPercentPointsPerStep
    static let yarisCatalogGrosz = 4_000_000
    static let corollaCatalogGrosz = 6_500_000
    static let camryCatalogGrosz = 9_500_000
    static let yarisInsuranceGrosz = 20_000
    static let corollaInsuranceGrosz = 25_000
    static let camryInsuranceGrosz = 30_000
    static let yarisServiceGrosz = 60_000
    static let corollaServiceGrosz = 90_000
    static let camryServiceGrosz = 120_000

    var tierRank: Int {
        switch self {
        case .yaris: return 0
        case .corolla: return 1
        case .camry: return 2
        }
    }

    var tariff: String {
        switch self {
        case .yaris: return "Basic"
        case .corolla: return "Comfort"
        case .camry: return "Premium"
        }
    }

    var farePercent: Int {
        switch self {
        case .yaris: return 100
        case .corolla: return 105
        case .camry: return 110
        }
    }

    var catalogPriceGrosz: Int {
        switch self {
        case .yaris: return Self.yarisCatalogGrosz
        case .corolla: return Self.corollaCatalogGrosz
        case .camry: return Self.camryCatalogGrosz
        }
    }

    static func resaleRatePercent(atOdometerTenthsKm odometerTenthsKm: Int) -> Double {
        let clampedOdo = min(max(0, odometerTenthsKm), resaleFloorOdometerTenthsKm)
        let floorNum = resaleFloorRatePercent * resaleDepreciationStepTenthsKm
        let baseNum = resaleRatePercent * resaleDepreciationStepTenthsKm
        let num = max(floorNum, baseNum - resaleDepreciationPercentPointsPerStep * clampedOdo)
        return Double(num) / Double(resaleDepreciationStepTenthsKm)
    }

    func resaleValueGrosz(atOdometerTenthsKm odometerTenthsKm: Int) -> Int {
        let clampedOdo = min(max(0, odometerTenthsKm), Self.resaleFloorOdometerTenthsKm)
        let denom = 100 * Self.resaleDepreciationStepTenthsKm
        let floorNum = Self.resaleFloorRatePercent * Self.resaleDepreciationStepTenthsKm
        let baseNum = Self.resaleRatePercent * Self.resaleDepreciationStepTenthsKm
        let num = max(floorNum, baseNum - Self.resaleDepreciationPercentPointsPerStep * clampedOdo)
        let product = UInt64(catalogPriceGrosz).multipliedFullWidth(by: UInt64(num))
        let half = UInt64(denom / 2)
        let (lowWithHalf, carry) = product.low.addingReportingOverflow(half)
        let highWithHalf = product.high &+ (carry ? 1 : 0)
        let (quotient, _) = UInt64(denom).dividingFullWidth((high: highWithHalf, low: lowWithHalf))
        return Int(quotient)
    }

    var resaleValueGrosz: Int {
        resaleValueGrosz(atOdometerTenthsKm: 0)
    }

    var ownedMonthlyInsuranceGrosz: Int {
        switch self {
        case .yaris: return Self.yarisInsuranceGrosz
        case .corolla: return Self.corollaInsuranceGrosz
        case .camry: return Self.camryInsuranceGrosz
        }
    }

    var ownedServiceCostGrosz: Int {
        switch self {
        case .yaris: return Self.yarisServiceGrosz
        case .corolla: return Self.corollaServiceGrosz
        case .camry: return Self.camryServiceGrosz
        }
    }

    var upgradeOptions: [CarModel] {
        Self.allCases.filter { $0.tierRank > self.tierRank }
    }

    func netUpgradeCostGrosz(from current: CarModel, atOdometerTenthsKm odometerTenthsKm: Int = 0) -> Int {
        catalogPriceGrosz - current.resaleValueGrosz(atOdometerTenthsKm: odometerTenthsKm)
    }
}

enum CarUpgradeBlock: Equatable {
    case notAnnual
    case gameDone
    case loanLocked
    case alreadyTopClass
    case servicePending
    case notMonthStart
    case invalidTarget
    case insufficientFunds(shortfallGrosz: Int)
}

enum LoanPrepaymentBlock: Equatable {
    case notAnnual
    case gameDone
    case noActiveLoan
    case servicePending
    case notMonthStart
    case noAvailableCash
    case nonPositiveAmount
    case exceedsAvailableCash(availableGrosz: Int)
    case exceedsLoanBalance(balanceGrosz: Int)
}

enum VehicleFinancing: String, Codable, CaseIterable {
    case owned = "Owned"
    case rental = "Rental"
    case loan = "Loan"

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        switch raw {
        case "Owned", "Easy": self = .owned
        case "Rental", "Medium": self = .rental
        case "Loan", "Hard": self = .loan
        default:
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Invalid VehicleFinancing value: \(raw)"
            )
        }
    }

    var isOwned: Bool { self == .owned }
    var canTradeOwnedCar: Bool { self == .owned }
    var canBuyFromRental: Bool { self == .rental }
    var canUseCarMarket: Bool { self != .loan }

    func monthlyInsuranceGrosz(for car: CarModel) -> Int {
        switch self {
        case .rental: return 0
        case .owned, .loan: return car.ownedMonthlyInsuranceGrosz
        }
    }

    func serviceCostGrosz(for car: CarModel) -> Int {
        switch self {
        case .rental: return Vehicle.mediumServiceGrosz
        case .owned, .loan: return car.ownedServiceCostGrosz
        }
    }

    func insuranceCost(for car: CarModel, days: Int, period: Int = Rules.billingPeriodDays, offset: Int = 0) -> Int {
        let monthly = monthlyInsuranceGrosz(for: car)
        guard monthly > 0 else { return 0 }
        return GameCalendar.accrual(monthly, offset: offset, days: days, period: period)
    }

    func cost(days: Int, shifts: Int, period: Int = Rules.billingPeriodDays, offset: Int = 0, monthlyInstallmentGrosz: Int = Vehicle.installmentGrosz) -> Int {
        switch self {
        case .owned: return 0
        case .rental: return shifts * Vehicle.rentalGrosz
        case .loan:
            guard monthlyInstallmentGrosz > 0 else { return 0 }
            return GameCalendar.accrual(monthlyInstallmentGrosz, offset: offset, days: days, period: period)
        }
    }
}

enum Vehicle: String, Codable, CaseIterable {
    case easy = "Easy", medium = "Medium", hard = "Hard"

    var startingCar: CarModel {
        switch self {
        case .easy: return .yaris
        case .medium: return .corolla
        case .hard: return .camry
        }
    }

    var startingFinancing: VehicleFinancing {
        switch self {
        case .easy: return .owned
        case .medium: return .rental
        case .hard: return .loan
        }
    }

    var startingLoanPrincipalGrosz: Int {
        startingFinancing == .loan ? startingCar.catalogPriceGrosz : 0
    }

    var profile: (model: String, tariff: String, percent: Int) {
        let car = startingCar
        return (car.rawValue, car.tariff, car.farePercent)
    }

    static let rentalGrosz = 7000
    static let installmentGrosz = 200000
    static let easyInsuranceGrosz = CarModel.yarisInsuranceGrosz
    static let hardInsuranceGrosz = CarModel.camryInsuranceGrosz
    static let easyServiceGrosz = CarModel.yarisServiceGrosz
    static let mediumServiceGrosz = 0
    static let hardServiceGrosz = CarModel.camryServiceGrosz

    func monthlyInsuranceGrosz(for car: CarModel) -> Int {
        startingFinancing.monthlyInsuranceGrosz(for: car)
    }

    var monthlyInsuranceGrosz: Int {
        monthlyInsuranceGrosz(for: startingCar)
    }

    func serviceCostGrosz(for car: CarModel) -> Int {
        startingFinancing.serviceCostGrosz(for: car)
    }

    var serviceCostGrosz: Int {
        serviceCostGrosz(for: startingCar)
    }

    func insuranceCost(for car: CarModel, days: Int, period:Int = Rules.billingPeriodDays, offset:Int = 0) -> Int {
        startingFinancing.insuranceCost(for: car, days: days, period: period, offset: offset)
    }

    func insuranceCost(days: Int, period:Int = Rules.billingPeriodDays, offset:Int = 0) -> Int {
        insuranceCost(for: startingCar, days: days, period: period, offset: offset)
    }

    func cost(days: Int, shifts: Int, period:Int = Rules.billingPeriodDays, offset:Int = 0) -> Int {
        startingFinancing.cost(days: days, shifts: shifts, period: period, offset: offset)
    }
}

struct Game:Equatable {
    private(set) var vehicle: Vehicle = .easy
    private(set) var activeFinancing: VehicleFinancing = .owned
    private(set) var activeCar: CarModel = .yaris
    private(set) var startingLoanPrincipalGrosz: Int = 0
    private(set) var monthlyCars: [CarModel]
    private(set) var monthlyFinancing: [VehicleFinancing]
    private(set) var monthlyLoanInstallmentCapGrosz: [Int]
    private(set) var carTransactions = [CarTransaction]()
    private(set) var loanTransactions = [LoanTransaction]()
    private(set) var carHistory: [CarHistoryEntry]
    var canSetVehicle: Bool { completed.isEmpty && carTransactions.isEmpty && loanTransactions.isEmpty && canSetLifestyle }
    mutating func setVehicle(_ choice: Vehicle) {
        if canSetVehicle {
            vehicle = choice
            activeFinancing = choice.startingFinancing
            activeCar = choice.startingCar
            startingLoanPrincipalGrosz = annual ? choice.startingLoanPrincipalGrosz : 0
            let initialCap = (annual && activeFinancing == .loan) ? min(startingLoanPrincipalGrosz, Vehicle.installmentGrosz) : 0
            for i in 0..<monthlyCars.count { monthlyCars[i] = activeCar }
            for i in 0..<monthlyFinancing.count { monthlyFinancing[i] = activeFinancing }
            for i in 0..<monthlyLoanInstallmentCapGrosz.count { monthlyLoanInstallmentCapGrosz[i] = initialCap }
            carHistory = [CarHistoryEntry.starting(vehicle: choice)]
        }
    }
    var activeMonthlyInsuranceGrosz: Int { activeFinancing.monthlyInsuranceGrosz(for: activeCar) }
    var activeServiceCostGrosz: Int { activeFinancing.serviceCostGrosz(for: activeCar) }
    var disposableBalanceGrosz: Int { year.living?.disposableBalanceGrosz ?? 0 }
    var currentMonthLoanInstallmentCapGrosz: Int {
        annual && activeFinancing == .loan ? monthlyLoanInstallmentCapGrosz[monthIndex] : 0
    }
    var loanPrepaymentPaidGrosz: Int {
        annual ? loanTransactions.reduce(0) { $0 + $1.amountGrosz } : 0
    }
    var loanInstallmentPaidGrosz: Int {
        guard annual else { return 0 }
        let closedInstallments = weeks.reduce(0) { $0 + ($1.financing == .loan ? ($1.vehicleCostGrosz ?? 0) : 0) }
        if done || activeFinancing != .loan { return closedInstallments }
        let currentInstallment = activeFinancing.cost(
            days: day,
            shifts: 0,
            period: monthDays,
            offset: (week - 1 - monthStart) * 7,
            monthlyInstallmentGrosz: currentMonthLoanInstallmentCapGrosz
        )
        return closedInstallments + currentInstallment
    }
    var loanPrincipalPaidGrosz: Int { loanInstallmentPaidGrosz + loanPrepaymentPaidGrosz }
    var loanBalanceGrosz: Int {
        annual ? max(0, startingLoanPrincipalGrosz - loanPrincipalPaidGrosz) : 0
    }
    var activeCarResaleRatePercent: Double { CarModel.resaleRatePercent(atOdometerTenthsKm: activeCarOdometerTenthsKm) }
    var carMarketValueGrosz: Int {
        annual && activeFinancing != .rental ? activeCar.resaleValueGrosz(atOdometerTenthsKm: activeCarOdometerTenthsKm) : 0
    }
    var ownedCarValueGrosz: Int { annual && activeFinancing == .owned ? activeCar.resaleValueGrosz(atOdometerTenthsKm: activeCarOdometerTenthsKm) : 0 }
    var netCarValueGrosz: Int {
        annual && activeFinancing != .rental ? carMarketValueGrosz - loanBalanceGrosz : 0
    }
    var loanPrepaymentWindowBlock: LoanPrepaymentBlock? {
        guard annual else { return .notAnnual }
        guard !done else { return .gameDone }
        guard activeFinancing == .loan && loanBalanceGrosz > 0 else { return .noActiveLoan }
        if servicePending || isServiceToday { return .servicePending }
        if !(week == monthStart + 1 && day == 0 && shift == nil) { return .notMonthStart }
        return nil
    }
    var loanPrepaymentBlock: LoanPrepaymentBlock? {
        if let block = loanPrepaymentWindowBlock { return block }
        if disposableBalanceGrosz <= 0 { return .noAvailableCash }
        return nil
    }
    func loanPrepaymentBlock(amountGrosz: Int) -> LoanPrepaymentBlock? {
        if let block = loanPrepaymentWindowBlock { return block }
        guard amountGrosz > 0 else { return .nonPositiveAmount }
        let available = max(0, disposableBalanceGrosz)
        if amountGrosz > available { return .exceedsAvailableCash(availableGrosz: available) }
        let balance = loanBalanceGrosz
        if amountGrosz > balance { return .exceedsLoanBalance(balanceGrosz: balance) }
        return nil
    }
    func canPrepayLoan(amountGrosz: Int) -> Bool {
        loanPrepaymentBlock(amountGrosz: amountGrosz) == nil
    }
    var maxLoanPrepaymentGrosz: Int {
        loanPrepaymentBlock == nil ? min(max(0, disposableBalanceGrosz), loanBalanceGrosz) : 0
    }
    var hasLoanPrepaymentAvailableNow: Bool {
        maxLoanPrepaymentGrosz > 0
    }
    @discardableResult
    mutating func prepayLoan(amountGrosz: Int) -> Bool {
        guard loanPrepaymentBlock(amountGrosz: amountGrosz) == nil else { return false }
        let balanceBefore = loanBalanceGrosz
        let balanceAfter = balanceBefore - amountGrosz
        let cashBefore = disposableBalanceGrosz
        let cashAfter = cashBefore - amountGrosz
        let currentMonth = monthIndex + 1
        let tx = LoanTransaction(
            transactionId: loanTransactions.count + 1,
            week: week,
            month: currentMonth,
            day: day,
            carModel: activeCar,
            amountGrosz: amountGrosz,
            signedCashFlowGrosz: -amountGrosz,
            loanBalanceBeforeGrosz: balanceBefore,
            loanBalanceAfterGrosz: balanceAfter,
            cashBeforeTransactionGrosz: cashBefore,
            cashAfterTransactionGrosz: cashAfter,
            paidOffLoan: balanceAfter == 0
        )
        loanTransactions.append(tx)
        if balanceAfter == 0 {
            activeFinancing = .owned
            for i in monthIndex..<monthlyFinancing.count { monthlyFinancing[i] = .owned }
            for i in monthIndex..<monthlyLoanInstallmentCapGrosz.count { monthlyLoanInstallmentCapGrosz[i] = 0 }
            carHistory[carHistory.count - 1].loanPaidOffAtWeek = week
            carHistory[carHistory.count - 1].loanPaidOffAtMonth = currentMonth
        } else {
            monthlyLoanInstallmentCapGrosz[monthIndex] = min(balanceAfter, Vehicle.installmentGrosz)
        }
        return true
    }
    var carMarketOptions: [CarModel] {
        switch activeFinancing {
        case .rental: return CarModel.allCases
        case .owned: return activeCar.upgradeOptions
        case .loan: return []
        }
    }
    var carMarketBlock: CarUpgradeBlock? {
        guard annual else { return .notAnnual }
        guard !done else { return .gameDone }
        if activeFinancing == .loan { return .loanLocked }
        if activeFinancing == .owned && activeCar.upgradeOptions.isEmpty { return .alreadyTopClass }
        if servicePending || isServiceToday { return .servicePending }
        if !(week == monthStart + 1 && day == 0 && shift == nil) { return .notMonthStart }
        return nil
    }
    func carMarketRequiredCashGrosz(for target: CarModel) -> Int {
        switch activeFinancing {
        case .rental: return target.catalogPriceGrosz
        case .owned: return target.netUpgradeCostGrosz(from: activeCar, atOdometerTenthsKm: activeCarOdometerTenthsKm)
        case .loan: return target.catalogPriceGrosz
        }
    }
    func carUpgradeBlock(to target: CarModel) -> CarUpgradeBlock? {
        if let block = carMarketBlock { return block }
        guard carMarketOptions.contains(target) else { return .invalidTarget }
        let available = disposableBalanceGrosz
        let purchase = target.catalogPriceGrosz
        switch activeFinancing {
        case .rental:
            if available < purchase {
                return .insufficientFunds(shortfallGrosz: purchase - available)
            }
            return nil
        case .owned:
            let sale = activeCar.resaleValueGrosz(atOdometerTenthsKm: activeCarOdometerTenthsKm)
            if available + sale < purchase {
                return .insufficientFunds(shortfallGrosz: purchase - (available + sale))
            }
            return nil
        case .loan:
            return .loanLocked
        }
    }
    func canUpgradeCar(to target: CarModel) -> Bool {
        carUpgradeBlock(to: target) == nil
    }
    var hasAffordableUpgradeNow: Bool {
        carMarketOptions.contains(where: canUpgradeCar)
    }
    @discardableResult
    mutating func upgradeCar(to target: CarModel) -> Bool {
        guard carUpgradeBlock(to: target) == nil else { return false }
        let txId = carTransactions.count / 2 + 1
        let purchasePrice = target.catalogPriceGrosz
        let cashBefore = disposableBalanceGrosz
        let currentMonth = monthIndex + 1

        switch activeFinancing {
        case .rental:
            let returnedCar = activeCar
            let cashAfterPurchase = cashBefore - purchasePrice
            let returnEntry = CarTransaction(
                transactionId: txId,
                sequence: carTransactions.count + 1,
                kind: .rentalReturn,
                week: week,
                month: currentMonth,
                day: day,
                carModel: returnedCar,
                amountGrosz: 0,
                signedCashFlowGrosz: 0,
                carOdometerTenthsKm: activeCarOdometerTenthsKm,
                totalOdometerTenthsKm: odometerTenthsKm,
                cashBeforeTransactionGrosz: cashBefore,
                cashAfterEntryGrosz: cashBefore
            )
            let purchaseEntry = CarTransaction(
                transactionId: txId,
                sequence: carTransactions.count + 2,
                kind: .purchase,
                week: week,
                month: currentMonth,
                day: day,
                carModel: target,
                amountGrosz: purchasePrice,
                signedCashFlowGrosz: -purchasePrice,
                carOdometerTenthsKm: 0,
                totalOdometerTenthsKm: odometerTenthsKm,
                cashBeforeTransactionGrosz: cashBefore,
                cashAfterEntryGrosz: cashAfterPurchase
            )
            carTransactions.append(returnEntry)
            carTransactions.append(purchaseEntry)

            let lastIdx = carHistory.count - 1
            carHistory[lastIdx].returnedAtWeek = week
            carHistory[lastIdx].returnedAtMonth = currentMonth
            carHistory[lastIdx].returnTransactionId = txId

            carHistory.append(CarHistoryEntry(
                index: carHistory.count + 1,
                carModel: target,
                tariff: target.tariff,
                farePercent: target.farePercent,
                financing: .owned,
                acquisitionKind: .cashPurchase,
                startWeek: week,
                startMonth: currentMonth,
                soldAtWeek: nil,
                soldAtMonth: nil,
                returnedAtWeek: nil,
                returnedAtMonth: nil,
                odometerTenthsKm: 0,
                serviceCount: 0,
                serviceCostGrosz: 0,
                purchasePriceGrosz: purchasePrice,
                salePriceGrosz: nil,
                purchaseTransactionId: txId,
                saleTransactionId: nil,
                returnTransactionId: nil
            ))

            activeFinancing = .owned
            activeCar = target
            activeCarOdometerTenthsKm = 0
            distanceSinceServiceTenthsKm = 0
            for i in monthIndex..<monthlyCars.count { monthlyCars[i] = target }
            for i in monthIndex..<monthlyFinancing.count { monthlyFinancing[i] = .owned }
            return true

        case .owned:
            let soldCar = activeCar
            let salePrice = soldCar.resaleValueGrosz(atOdometerTenthsKm: activeCarOdometerTenthsKm)
            let cashAfterSale = cashBefore + salePrice
            let cashAfterPurchase = cashAfterSale - purchasePrice

            let saleEntry = CarTransaction(
                transactionId: txId,
                sequence: carTransactions.count + 1,
                kind: .sale,
                week: week,
                month: currentMonth,
                day: day,
                carModel: soldCar,
                amountGrosz: salePrice,
                signedCashFlowGrosz: salePrice,
                carOdometerTenthsKm: activeCarOdometerTenthsKm,
                totalOdometerTenthsKm: odometerTenthsKm,
                cashBeforeTransactionGrosz: cashBefore,
                cashAfterEntryGrosz: cashAfterSale
            )
            let purchaseEntry = CarTransaction(
                transactionId: txId,
                sequence: carTransactions.count + 2,
                kind: .purchase,
                week: week,
                month: currentMonth,
                day: day,
                carModel: target,
                amountGrosz: purchasePrice,
                signedCashFlowGrosz: -purchasePrice,
                carOdometerTenthsKm: 0,
                totalOdometerTenthsKm: odometerTenthsKm,
                cashBeforeTransactionGrosz: cashBefore,
                cashAfterEntryGrosz: cashAfterPurchase
            )
            carTransactions.append(saleEntry)
            carTransactions.append(purchaseEntry)

            let lastIdx = carHistory.count - 1
            carHistory[lastIdx].soldAtWeek = week
            carHistory[lastIdx].soldAtMonth = currentMonth
            carHistory[lastIdx].salePriceGrosz = salePrice
            carHistory[lastIdx].saleTransactionId = txId

            carHistory.append(CarHistoryEntry(
                index: carHistory.count + 1,
                carModel: target,
                tariff: target.tariff,
                farePercent: target.farePercent,
                financing: .owned,
                acquisitionKind: .cashPurchase,
                startWeek: week,
                startMonth: currentMonth,
                soldAtWeek: nil,
                soldAtMonth: nil,
                returnedAtWeek: nil,
                returnedAtMonth: nil,
                odometerTenthsKm: 0,
                serviceCount: 0,
                serviceCostGrosz: 0,
                purchasePriceGrosz: purchasePrice,
                salePriceGrosz: nil,
                purchaseTransactionId: txId,
                saleTransactionId: nil,
                returnTransactionId: nil
            ))

            activeCar = target
            activeCarOdometerTenthsKm = 0
            distanceSinceServiceTenthsKm = 0
            for i in monthIndex..<monthlyCars.count { monthlyCars[i] = target }
            for i in monthIndex..<monthlyFinancing.count { monthlyFinancing[i] = .owned }
            return true

        case .loan:
            return false
        }
    }
    var plannedVehicleGrosz: Int {
        let remaining = done ? 0 : plan[day...].filter { $0.shift != nil }.count + (monthStart + monthDays/7 - week)*5
        return activeFinancing.cost(
            days:monthDays,
            shifts:traces.filter{$0.week>monthStart}.count + remaining,
            period:monthDays,
            monthlyInstallmentGrosz: annual ? currentMonthLoanInstallmentCapGrosz : Vehicle.installmentGrosz
        )
    }
    var plannedInsuranceGrosz: Int {
        annual ? activeMonthlyInsuranceGrosz : 0
    }
    var currentMonthTaxableGrosz: Int {
        let m = month
        return m.netGrosz - (m.vehicleCostGrosz ?? 0) - (m.insuranceGrosz ?? 0) - (m.serviceGrosz ?? 0)
    }
    var estimatedMonthTaxGrosz: Int {
        annual && !done ? Rules.incomeTax(base: currentMonthTaxableGrosz) : 0
    }
    private(set) var odometerTenthsKm = 0
    private(set) var activeCarOdometerTenthsKm = 0
    private(set) var distanceSinceServiceTenthsKm = 0
    private(set) var servicePending = false
    private(set) var serviceRecords = [ServiceRecord]()
    var odometerKm: Double { Double(odometerTenthsKm) / 10 }
    var activeCarOdometerKm: Double { Double(activeCarOdometerTenthsKm) / 10 }
    var distanceSinceServiceKm: Double { Double(distanceSinceServiceTenthsKm) / 10 }
    var remainingToServiceTenthsKm: Int { Rules.remainingToServiceTenthsKm(distanceTenthsKm: distanceSinceServiceTenthsKm) }
    var remainingToServiceKm: Double { Double(remainingToServiceTenthsKm) / 10 }
    var wearPercent: Double { Rules.wearPercent(distanceTenthsKm: distanceSinceServiceTenthsKm) }
    var isServiceToday: Bool { !done && plan[day] == .service }

    static let defaultPlan:[Choice]=[.morning,.morning,.morning,.morning,.morning,.off,.off]
    private(set) var plan=Game.defaultPlan
    private(set) var completed=[Choice]()
    var annual:Bool { season.days.count==GameCalendar.days }
    var monthIndex:Int { GameCalendar.monthsByWeek[week-1] }
    var monthStart:Int { GameCalendar.lengths.prefix(monthIndex).reduce(0,+) }
    var monthDays:Int { GameCalendar.lengths[monthIndex]*7 }
    private(set) var housingHistory:[Tier]
    var housing:Tier { housingHistory[monthIndex] }
    var canSetHousing:Bool { week==monthStart+1 && canSetLifestyle }
    mutating func setHousing(_ tier:Tier) {
        if canSetHousing { for i in monthIndex..<housingHistory.count { housingHistory[i]=tier } }
    }
    private(set) var lifestyles:[Lifestyle]
    var lifestyle:Lifestyle { lifestyles[week-1] }
    var canSetLifestyle:Bool { !done && day==0 && shift==nil }
    mutating func setLifestyle(_ choice:Lifestyle) {
        guard canSetLifestyle else {return}
        // Carry the current choice forward until the next weekly edit.
        for i in (week-1)..<lifestyles.count { lifestyles[i]=choice }
    }
    var plannedCosts:Int {
        LivingCosts(days:monthDays,operatingNet:0,plans:Array(lifestyles[monthStart..<(monthStart+monthDays/7)]),housing:housing,period:monthDays).totalLivingCostsGrosz
    }
    let forecast:[Weather]
    var planned:Int { plan.filter{$0.shift != nil}.count }
    func shownWeather(_ index:Int) -> Weather {
        let offset=(week-1)*7+index
        return done || index<=day ? season.days[offset].weather : forecast[offset]
    }
    func editable(_ index:Int) -> Bool {
        !done && plan.indices.contains(index) && plan[index] != .service && (index>day || (index==day && shift==nil))
    }
    func canPlan(_ choice:Choice, on index:Int) -> Bool {
        choice != .service && editable(index) && (choice == .off || plan[index].shift != nil || planned<5)
    }
    mutating func setPlan(_ choice:Choice, on index:Int){
        guard canPlan(choice,on:index) else { return }
        plan[index]=choice
    }
    let id:UUID
    var weeks=[Summary]()
    var week:Int { min(weeks.count+1,lifestyles.count) }
    var finishedShifts:Int { completed.filter{$0.shift != nil}.count }
    private(set) var traces=[ShiftTrace]()
    private(set) var fatigue=0.0
    private(set) var rating=Rules.initialRating
    private var startEnergy=100.0
    var shiftStartEnergy:Double { startEnergy }
    var month:Summary {
        Summary(parts:Array(weeks.dropFirst(monthStart)) + (done ? [] : [current]))
    }
    var year:Summary {
        Summary(parts:weeks + (done ? [] : [current]))
    }
    var months:[Summary] {
        var start=0, results=[Summary]()
        for length in GameCalendar.lengths {
            guard start+length<=weeks.count else { break }
            results.append(Summary(parts:Array(weeks[start..<(start+length)])))
            start+=length
        }
        return results
    }
    var current:Summary {
        if done { return weeks[week-1] }
        return weekSummary(taxGrosz: annual ? 0 : nil)
    }
    private func weekSummary(taxGrosz:Int?) -> Summary {
        let shifts=traces.filter{$0.week==week}
        let count=shifts.reduce(0){$0+$1.rides}
        let active=shift == nil ? 0 : log.reversed().prefix{$0.week==week && $0.day==day}.count
        let weekServices = annual ? serviceRecords.filter{$0.week==week} : nil
        let weekTx = annual ? carTransactions.filter{$0.week==week} : []
        let saleRev = annual ? weekTx.filter{$0.kind == .sale}.reduce(0){$0+$1.amountGrosz} : nil
        let buyExp = annual ? weekTx.filter{$0.kind == .purchase}.reduce(0){$0+$1.amountGrosz} : nil
        let loanPrepay = annual ? loanTransactions.filter{$0.week==week}.reduce(0){$0+$1.amountGrosz} : nil
        let loanCap = annual ? currentMonthLoanInstallmentCapGrosz : Vehicle.installmentGrosz
        let endLoanBal = annual ? loanBalanceGrosz : nil
        return Summary(Array(log.suffix(count+active)), minutes:shifts.reduce(elapsed){$0+$1.minutes},
                       energy:energy, fatigue:fatigue, traces:shifts, closedDays:day, plans:[lifestyle],
                       housing:housing, vehicle:vehicle, carModel: annual ? activeCar : nil,
                       financing: annual ? activeFinancing : nil, period:monthDays, offset:(week-1-monthStart)*7,
                       includeInsurance:annual, taxGrosz:taxGrosz, serviceRecords:weekServices,
                       endRating: annual ? rating : nil,
                       carSaleRevenueGrosz:saleRev, carPurchaseExpenseGrosz:buyExp,
                       loanPrepaymentGrosz:loanPrepay, endLoanBalanceGrosz:endLoanBal,
                       monthlyInstallmentGrosz:loanCap)
    }
    static let days=["Monday","Tuesday","Wednesday","Thursday","Friday","Saturday","Sunday"]
    var worked=0, off=0, serviced=0, elapsed=0, idle=0
    var energy=100.0
    var shift:Shift?
    private(set) var offers=[Ride]()
    var firstAvailable:Int? { offers.indices.first(where:canDrive) }
    var next:Ride? { firstAvailable.map { offers[$0] } }

    func canDrive(_ index:Int) -> Bool {
        guard let s=shift, offers.indices.contains(index) else {return false}
        let end=elapsed+offers[index].time
        return end <= Rules.limit && Double(end)*s.fatigue <= startEnergy*Double(Rules.limit)
    }
    var log=[Entry]()
    var seed:UInt64
    let demand: Demand
    var todayDemand: Int { demand.days[min(completed.count,demand.days.count-1)] }
    var todaySurge: Int { demand.surge(on:min(completed.count,demand.days.count-1)) }
    var todayEffectiveOccupancy: Double {
        annual ? Rules.effectiveOccupancy(demand:todayDemand, rating:rating) : Double(min(100, todayDemand))
    }
    func shownDemand(_ index: Int) -> String {
        if done || index <= day { return "\(demand.days[(week-1)*7+index])%" }
        let range=Demand.ranges[index]
        return "\(range.lowerBound)–\(range.upperBound)%"
    }
    let season:Season
    init(yearSeed:UInt64 = .random(in:1...UInt64.max), weatherSeed:UInt64 = .random(in:.min ... .max),
         forecastSeed:UInt64 = .random(in:.min ... .max), demandSeed:UInt64 = .random(in:.min ... .max)) {
        self.init(seed:yearSeed,season:Season(seed:weatherSeed,month:1,annual:true),
                  forecastSeed:forecastSeed,demand:Demand(seed:demandSeed,count:GameCalendar.days))
    }
    init(seed:UInt64, season:Season = Season(), forecastSeed:UInt64 = .random(in:.min ... .max), demand:Demand = Demand()) {
        precondition(season.days.count==demand.days.count)
        let monthCount = season.days.count==GameCalendar.days ? 12 : 1
        lifestyles=Array(repeating:Lifestyle(),count:season.days.count/7)
        housingHistory=Array(repeating:.premium,count:monthCount)
        monthlyCars=Array(repeating:.yaris,count:monthCount)
        monthlyFinancing=Array(repeating:.owned,count:monthCount)
        monthlyLoanInstallmentCapGrosz=Array(repeating:0,count:monthCount)
        carHistory=[CarHistoryEntry.starting(vehicle:.easy)]
        self.demand=demand
        forecast=Forecast.generate(for:season,seed:forecastSeed)
        self.id=UUID()
        self.seed=seed
        self.season=season
    }
    init(
        restoringId id: UUID,
        vehicle: Vehicle,
        activeFinancing: VehicleFinancing,
        activeCar: CarModel,
        startingLoanPrincipalGrosz: Int,
        monthlyCars: [CarModel],
        monthlyFinancing: [VehicleFinancing],
        monthlyLoanInstallmentCapGrosz: [Int],
        carTransactions: [CarTransaction],
        loanTransactions: [LoanTransaction],
        carHistory: [CarHistoryEntry],
        odometerTenthsKm: Int,
        activeCarOdometerTenthsKm: Int,
        distanceSinceServiceTenthsKm: Int,
        servicePending: Bool,
        serviceRecords: [ServiceRecord],
        plan: [Choice],
        completed: [Choice],
        housingHistory: [Tier],
        lifestyles: [Lifestyle],
        forecast: [Weather],
        weeks: [Summary],
        traces: [ShiftTrace],
        fatigue: Double,
        rating: Double,
        startEnergy: Double,
        worked: Int,
        off: Int,
        serviced: Int,
        elapsed: Int,
        idle: Int,
        energy: Double,
        shift: Shift?,
        offers: [Ride],
        log: [Entry],
        seed: UInt64,
        demand: Demand,
        season: Season
    ) {
        self.id = id
        self.vehicle = vehicle
        self.activeFinancing = activeFinancing
        self.activeCar = activeCar
        self.startingLoanPrincipalGrosz = startingLoanPrincipalGrosz
        self.monthlyCars = monthlyCars
        self.monthlyFinancing = monthlyFinancing
        self.monthlyLoanInstallmentCapGrosz = monthlyLoanInstallmentCapGrosz
        self.carTransactions = carTransactions
        self.loanTransactions = loanTransactions
        self.carHistory = carHistory
        self.odometerTenthsKm = odometerTenthsKm
        self.activeCarOdometerTenthsKm = activeCarOdometerTenthsKm
        self.distanceSinceServiceTenthsKm = distanceSinceServiceTenthsKm
        self.servicePending = servicePending
        self.serviceRecords = serviceRecords
        self.plan = plan
        self.completed = completed
        self.housingHistory = housingHistory
        self.lifestyles = lifestyles
        self.forecast = forecast
        self.weeks = weeks
        self.traces = traces
        self.fatigue = fatigue
        self.rating = rating
        self.startEnergy = startEnergy
        self.worked = worked
        self.off = off
        self.serviced = serviced
        self.elapsed = elapsed
        self.idle = idle
        self.energy = energy
        self.shift = shift
        self.offers = offers
        self.log = log
        self.seed = seed
        self.demand = demand
        self.season = season
    }
    var today:Conditions { season.days[done ? season.days.count-1 : weeks.count*7+day] }
    var day:Int { worked+off+serviced }
    var done:Bool { weeks.count==lifestyles.count }
    var clock:Int { (shift?.start ?? 0)*60+elapsed }
    var totalMinutes:Int { traces.reduce(elapsed){$0+$1.minutes} }
    var revenue:Int { log.reduce(0){$0+$1.ride.fare} }
    var cost:Int { log.reduce(0){$0+$1.ride.fuel} }
    var fees:Int { log.reduce(0){$0+$1.ride.fee} }
    var net:Int { revenue-cost-fees }
    var distance:Double { Double(log.reduce(0){$0+$1.ride.tenths})/10 }
    var dailySummaries:[DailySummary] {
        var result=[DailySummary]()
        var start=0
        while start<log.count {
            let week=log[start].week, day=log[start].day
            var end=start+1
            while end<log.count && log[end].week==week && log[end].day==day { end+=1 }
            result.append(DailySummary(week:week,day:day,entries:Array(log[start..<end])))
            start=end
        }
        return result
    }
    mutating func draw(_ range:ClosedRange<Int>)->Int {
        seed=seed &* 6364136223846793005 &+ 1
        return range.lowerBound + Int(seed >> 32)%range.count
    }
    // The clock ticks in whole minutes. Never sell a ride extending past depletion.
    var shiftLimit:Int {
        guard let s=shift else {return 0}
        return s.availableMinutes(energy:startEnergy)
    }
    private mutating func offer(){
        guard let s=shift else{return}
        let conditions=today
        let occupancy=todayEffectiveOccupancy
        offers.removeAll(keepingCapacity:true)
        for _ in 0..<3 {
            let minutes=draw(s.duration)
            let baseWait=draw(s.wait)
            let adjustedWait = annual ? Demand.wait(baseWait, at:occupancy) : Demand.wait(baseWait, at:todayDemand)
            offers.append(Ride(minutes:conditions.drivingMinutes(minutes), wait:adjustedWait,
                tenths:Int((Double(minutes*s.speed)/6).rounded()),
                farePercent:s.farePercent(day:day), conditions:conditions, vehicle:vehicle, carModel:activeCar, surgePercent:todaySurge))
        }
        if firstAvailable == nil { finish() }
    }
    mutating func startToday(){
        guard !done, shift==nil, worked<5, !isServiceToday, let s=plan[day].shift else{return}
        startEnergy=energy
        shift=s
        if energy<=0 { finish(); return }
        offer()
    }
    mutating func completeServiceDay(){
        guard !done, shift==nil, isServiceToday else { return }
        let svcCost = activeServiceCostGrosz
        serviceRecords.append(ServiceRecord(
            week:week,
            day:day,
            odometerTenthsKm:odometerTenthsKm,
            distanceSincePreviousServiceTenthsKm:distanceSinceServiceTenthsKm,
            costGrosz:svcCost,
            carModel: annual ? activeCar : nil,
            activeCarOdometerTenthsKm: annual ? activeCarOdometerTenthsKm : nil
        ))
        carHistory[carHistory.count - 1].serviceCount += 1
        carHistory[carHistory.count - 1].serviceCostGrosz += svcCost
        distanceSinceServiceTenthsKm = 0
        servicePending = false
        energy = 100
        fatigue = max(0, fatigue - 10 * lifestyle.entertainment.entertainmentPlan.relief)
        closeDay()
    }
    mutating func simulateDay(){
        guard !done else {return}
        if shift==nil && isServiceToday {
            completeServiceDay()
            return
        }
        if shift==nil && plan[day] == .off {
            energy=100
            fatigue=max(0,fatigue-10*lifestyle.entertainment.entertainmentPlan.relief)
            closeDay()
            return
        }
        if shift==nil { startToday() }
        simulate()
    }
    mutating func simulateWeek(){
        guard !done else {return}
        for _ in day..<7 { simulateDay() }
    }
    private mutating func advance(_ minutes:Int, _ s:Shift){
        elapsed+=minutes
        energy=max(0,startEnergy-s.fatigue*Double(elapsed)/Double(Rules.limit))
    }
    mutating func drive(){
        guard let index=firstAvailable else{return}
        drive(index, batch:seed)
    }
    mutating func drive(_ index:Int, batch:UInt64){
        guard batch==seed, canDrive(index), let s=shift else{return}
        let r=offers[index]
        advance(r.time,s)
        log.append(Entry(id:log.count+1,week:week,day:day,end:clock,ride:r))
        odometerTenthsKm += r.tenths
        activeCarOdometerTenthsKm += r.tenths
        distanceSinceServiceTenthsKm += r.tenths
        carHistory[carHistory.count - 1].odometerTenthsKm += r.tenths
        if annual && Rules.isServiceDue(distanceTenthsKm:distanceSinceServiceTenthsKm) {
            servicePending = true
            if day + 1 < 7 { plan[day + 1] = .service }
        }
        if energy==0 { finish() } else { offer() }
    }
    mutating func finish(){
        guard let s=shift else{return}
        let remaining=max(0,shiftLimit-elapsed)
        idle+=remaining
        advance(remaining,s)
        let endEnergy=energy
        let startFatigue=fatigue
        let beforeSleep=Rules.beforeSleep(fatigue:startFatigue,spent:startEnergy-endEnergy)
        fatigue=max(0,beforeSleep-Rules.nightRelief(endEnergy,entertainment:lifestyle.entertainment,housing:housing))
        energy=min(100,endEnergy+Rules.sleepRecovery(beforeSleep,food:lifestyle.food,housing:housing))
        let shiftRides=log.reversed().prefix{$0.week==week && $0.day==day}.count
        let ratingBefore=rating
        let shiftQuality: Double? = annual && shiftRides > 0 ? Rules.shiftQuality(fatigueBeforeSleep:beforeSleep) : nil
        if annual && shiftRides > 0 {
            rating=Rules.nextRating(current:ratingBefore, fatigueBeforeSleep:beforeSleep, completedRides:shiftRides)
        }
        traces.append(ShiftTrace(week:week, day:day, shift:plan[day], minutes:elapsed,
            rides:shiftRides, startEnergy:startEnergy,
            endEnergy:endEnergy, energyAfterSleep:energy, startFatigue:startFatigue,
            fatigueBeforeSleep:beforeSleep, fatigueAfterSleep:fatigue,
            reason:endEnergy==0 ? .exhausted : .limit,
            ratingBefore: annual ? ratingBefore : nil,
            shiftQuality: shiftQuality,
            ratingAfter: annual ? rating : nil))
        shift=nil
        offers.removeAll()
        elapsed=0
        closeDay()
    }
    private mutating func closeDay(){
        let choice=plan[day]
        completed.append(choice)
        switch choice {
        case .off: off+=1
        case .service: serviced+=1
        case .morning, .evening: worked+=1
        }
        if day==7 {
            let baseWeek=weekSummary(taxGrosz: annual ? 0 : nil)
            let isMonthEnd=annual && (weeks.count+1 == monthStart + monthDays/7)
            let summary:Summary
            if isMonthEnd {
                let fullMonth=Summary(parts:Array(weeks.dropFirst(monthStart)) + [baseWeek])
                let taxableBase=fullMonth.netGrosz - (fullMonth.vehicleCostGrosz ?? 0) - (fullMonth.insuranceGrosz ?? 0) - (fullMonth.serviceGrosz ?? 0)
                summary=weekSummary(taxGrosz:Rules.incomeTax(base:taxableBase))
            } else {
                summary=baseWeek
            }
            let closedWeekNumber = weeks.count + 1
            let closedMonthNumber = monthIndex + 1
            weeks.append(summary)
            worked=0
            off=0
            serviced=0
            if isMonthEnd && activeFinancing == .loan {
                let remaining = loanBalanceGrosz
                if remaining == 0 {
                    activeFinancing = .owned
                    if !done {
                        for i in monthIndex..<monthlyFinancing.count { monthlyFinancing[i] = .owned }
                        for i in monthIndex..<monthlyLoanInstallmentCapGrosz.count { monthlyLoanInstallmentCapGrosz[i] = 0 }
                    }
                    carHistory[carHistory.count - 1].loanPaidOffAtWeek = closedWeekNumber
                    carHistory[carHistory.count - 1].loanPaidOffAtMonth = closedMonthNumber
                } else if !done {
                    monthlyLoanInstallmentCapGrosz[monthIndex] = min(remaining, Vehicle.installmentGrosz)
                }
            }
            if !done {
                plan=Game.defaultPlan
                if annual && servicePending { plan[0] = .service }
            }
        }
    }
    mutating func simulate(){
        guard shift != nil else { return }
        while next != nil { drive() }
        finish()
    }
    mutating func reset(){self = annual ? Game() : Game(seed:.random(in:1...UInt64.max))}
}

struct WeekSimulation: Equatable {
    enum StartOutcome: Equatable {
        case ignored
        case immediate
        case waiting(UInt64)
    }

    static let defaultDurationSeconds = 15
    static let defaultCooldownSeconds = 0.6
    let durationSeconds: Int
    let cooldownSeconds: Double
    private(set) var activeToken: UInt64?
    private(set) var remainingSeconds = 0
    private(set) var blockedUntil: Double?
    private var nextToken: UInt64 = 0

    var isSimulating: Bool { activeToken != nil }

    func isCoolingDown(now: Double) -> Bool {
        guard let until = blockedUntil else { return false }
        return now < until
    }

    init(durationSeconds: Int = WeekSimulation.defaultDurationSeconds,
         cooldownSeconds: Double = WeekSimulation.defaultCooldownSeconds) {
        self.durationSeconds = max(0, durationSeconds)
        self.cooldownSeconds = max(0, cooldownSeconds)
    }

    init(testMode: Bool) {
        self.init(
            durationSeconds: testMode ? 0 : Self.defaultDurationSeconds,
            cooldownSeconds: testMode ? 0 : Self.defaultCooldownSeconds
        )
    }

    mutating func begin(canSimulate: Bool, now: Double) -> StartOutcome {
        guard canSimulate, activeToken == nil, !isCoolingDown(now: now) else { return .ignored }
        if durationSeconds == 0 { return .immediate }
        blockedUntil = nil
        nextToken &+= 1
        activeToken = nextToken
        remainingSeconds = durationSeconds
        return .waiting(nextToken)
    }

    mutating func tick(token: UInt64, now: Double) -> Bool {
        guard activeToken == token else { return false }
        if remainingSeconds > 1 {
            remainingSeconds -= 1
            return false
        }
        activeToken = nil
        remainingSeconds = 0
        if cooldownSeconds > 0 { blockedUntil = now + cooldownSeconds }
        return true
    }

    mutating func skip(now: Double) -> Bool {
        guard activeToken != nil else { return false }
        activeToken = nil
        remainingSeconds = 0
        if cooldownSeconds > 0 { blockedUntil = now + cooldownSeconds }
        return true
    }

    mutating func complete(token: UInt64, now: Double) -> Bool {
        guard activeToken == token else { return false }
        activeToken = nil
        remainingSeconds = 0
        if cooldownSeconds > 0 { blockedUntil = now + cooldownSeconds }
        return true
    }

    mutating func cancel() {
        activeToken = nil
        remainingSeconds = 0
        blockedUntil = nil
    }
}
