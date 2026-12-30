import Foundation
import Darwin

struct ShiftTrace: Codable, Equatable {
    enum Reason: String, Codable { case limit, exhausted }
    let week, day: Int
    let shift: Choice
    let minutes, rides: Int
    let startEnergy, endEnergy, energyAfterSleep: Double
    let startFatigue, fatigueBeforeSleep, fatigueAfterSleep: Double
    let reason: Reason
    let ratingBefore: Double? // Absent before 0.30
    let shiftQuality: Double? // Absent before 0.30, nil on 0-ride shifts
    let ratingAfter: Double?  // Absent before 0.30
}

struct LivingCosts: Codable, Equatable {
    init(parts:[LivingCosts]) {
        closedDays=parts.reduce(0){$0+$1.closedDays}
        housingGrosz=parts.reduce(0){$0+$1.housingGrosz}
        foodGrosz=parts.reduce(0){$0+$1.foodGrosz}
        entertainmentGrosz=parts.reduce(0){$0+$1.entertainmentGrosz}
        totalLivingCostsGrosz=parts.reduce(0){$0+$1.totalLivingCostsGrosz}
        disposableBalanceGrosz=parts.reduce(0){$0+$1.disposableBalanceGrosz}
    }


    let closedDays: Int
    let housingGrosz, foodGrosz, entertainmentGrosz: Int
    let totalLivingCostsGrosz, disposableBalanceGrosz: Int

    init(days: Int, operatingNet: Int, plans: [Lifestyle], housing: Tier = .premium, period:Int = Rules.billingPeriodDays, offset:Int = 0) {
        closedDays = days
        housingGrosz = GameCalendar.accrual(housing.housingPlan.grosz,offset:offset,days:days,period:period)
        precondition((0...plans.count*7).contains(days))
        var food=0, entertainment=0
        for (index,plan) in plans.enumerated() {
            let count=min(7,max(0,days-index*7))
            food += count * plan.food.foodPlan.grosz
            entertainment += count * plan.entertainment.entertainmentPlan.grosz
        }
        foodGrosz=food
        entertainmentGrosz=entertainment
        totalLivingCostsGrosz = housingGrosz + foodGrosz + entertainmentGrosz
        disposableBalanceGrosz = operatingNet - totalLivingCostsGrosz
    }
}

struct DailySummary: Identifiable, Equatable {
    let week, day: Int
    let rides, waitMinutes, driveMinutes, minutes, distanceTenthsKm: Int
    let revenueGrosz, fuelGrosz, feesGrosz, netGrosz: Int
    var id: Int { (week - 1) * 7 + day }

    init(week: Int, day: Int, entries: [Entry]) {
        self.week = week
        self.day = day
        rides = entries.count
        waitMinutes = entries.reduce(0) { $0 + $1.ride.wait }
        driveMinutes = entries.reduce(0) { $0 + $1.ride.minutes }
        minutes = waitMinutes + driveMinutes
        distanceTenthsKm = entries.reduce(0) { $0 + $1.ride.tenths }
        revenueGrosz = entries.reduce(0) { $0 + $1.ride.fare }
        fuelGrosz = entries.reduce(0) { $0 + $1.ride.fuel }
        feesGrosz = entries.reduce(0) { $0 + $1.ride.fee }
        netGrosz = revenueGrosz - fuelGrosz - feesGrosz
    }
}

struct ServiceRecord: Codable, Equatable {
    let week, day: Int
    let odometerTenthsKm: Int
    let distanceSincePreviousServiceTenthsKm: Int
    let costGrosz: Int
    let carModel: CarModel? // Absent before 0.31
    let activeCarOdometerTenthsKm: Int? // Absent before 0.31

    init(week: Int, day: Int, odometerTenthsKm: Int, distanceSincePreviousServiceTenthsKm: Int, costGrosz: Int, carModel: CarModel? = nil, activeCarOdometerTenthsKm: Int? = nil) {
        self.week = week
        self.day = day
        self.odometerTenthsKm = odometerTenthsKm
        self.distanceSincePreviousServiceTenthsKm = distanceSincePreviousServiceTenthsKm
        self.costGrosz = costGrosz
        self.carModel = carModel
        self.activeCarOdometerTenthsKm = activeCarOdometerTenthsKm
    }
}

struct CarTransaction: Codable, Equatable {
    enum Kind: String, Codable { case sale, purchase, rentalReturn }
    let transactionId: Int
    let sequence: Int
    let kind: Kind
    let week, month, day: Int
    let carModel: CarModel
    let amountGrosz: Int
    let signedCashFlowGrosz: Int
    let carOdometerTenthsKm: Int
    let totalOdometerTenthsKm: Int
    let cashBeforeTransactionGrosz: Int
    let cashAfterEntryGrosz: Int
}

struct LoanTransaction: Codable, Equatable {
    let transactionId: Int
    let week, month, day: Int
    let carModel: CarModel
    let amountGrosz: Int
    let signedCashFlowGrosz: Int
    let loanBalanceBeforeGrosz: Int
    let loanBalanceAfterGrosz: Int
    let cashBeforeTransactionGrosz: Int
    let cashAfterTransactionGrosz: Int
    let paidOffLoan: Bool
}

struct CarHistoryEntry: Codable, Equatable {
    enum AcquisitionKind: String, Codable { case starting, cashPurchase }
    let index: Int
    let carModel: CarModel
    let tariff: String
    let farePercent: Int
    let financing: VehicleFinancing
    let acquisitionKind: AcquisitionKind
    let startWeek: Int
    let startMonth: Int
    var soldAtWeek: Int?
    var soldAtMonth: Int?
    var returnedAtWeek: Int?
    var returnedAtMonth: Int?
    var loanPaidOffAtWeek: Int? = nil
    var loanPaidOffAtMonth: Int? = nil
    var odometerTenthsKm: Int
    var serviceCount: Int
    var serviceCostGrosz: Int
    let purchasePriceGrosz: Int?
    var salePriceGrosz: Int?
    let purchaseTransactionId: Int?
    var saleTransactionId: Int?
    var returnTransactionId: Int?

    static func starting(vehicle: Vehicle) -> CarHistoryEntry {
        let car = vehicle.startingCar
        return CarHistoryEntry(
            index: 1,
            carModel: car,
            tariff: car.tariff,
            farePercent: car.farePercent,
            financing: vehicle.startingFinancing,
            acquisitionKind: .starting,
            startWeek: 1,
            startMonth: 1,
            soldAtWeek: nil,
            soldAtMonth: nil,
            returnedAtWeek: nil,
            returnedAtMonth: nil,
            loanPaidOffAtWeek: nil,
            loanPaidOffAtMonth: nil,
            odometerTenthsKm: 0,
            serviceCount: 0,
            serviceCostGrosz: 0,
            purchasePriceGrosz: nil,
            salePriceGrosz: nil,
            purchaseTransactionId: nil,
            saleTransactionId: nil,
            returnTransactionId: nil
        )
    }
}

struct Summary: Codable, Equatable {
    let vehicleCostGrosz, afterVehicleGrosz: Int? // Absent before 0.22
    let insuranceGrosz, taxGrosz: Int? // Absent before 0.28
    let serviceGrosz, serviceDays: Int? // Absent before 0.29
    let serviceRecords: [ServiceRecord]? // Absent before 0.29
    let endRating: Double? // Absent before 0.30
    let carSaleRevenueGrosz, carPurchaseExpenseGrosz: Int? // Absent before 0.31
    let carModel: CarModel? // Absent before 0.31
    let financing: VehicleFinancing? // Absent before 0.31
    let loanPrepaymentGrosz: Int? // Absent before 0.34
    let endLoanBalanceGrosz: Int? // Absent before 0.34
    let living: LivingCosts? // Absent in pre-0.18 reports.
    let rides, minutes, distanceTenthsKm: Int
    let revenueGrosz, fuelGrosz, feesGrosz, netGrosz: Int
    let endEnergyPercent, minimumEnergyPercent, endFatigue: Double

    init(parts:[Summary]) {
        let last=parts.last!
        endEnergyPercent=last.endEnergyPercent
        endFatigue=last.endFatigue
        endRating=last.endRating
        carModel=last.carModel
        financing=last.financing
        minimumEnergyPercent=parts.map(\.minimumEnergyPercent).min()!
        rides=parts.reduce(0){$0+$1.rides}
        minutes=parts.reduce(0){$0+$1.minutes}
        distanceTenthsKm=parts.reduce(0){$0+$1.distanceTenthsKm}
        revenueGrosz=parts.reduce(0){$0+$1.revenueGrosz}
        feesGrosz=parts.reduce(0){$0+$1.feesGrosz}
        fuelGrosz=parts.reduce(0){$0+$1.fuelGrosz}
        netGrosz=revenueGrosz-feesGrosz-fuelGrosz
        let cost=parts.reduce(0){$0+($1.vehicleCostGrosz ?? 0)}
        vehicleCostGrosz=cost
        afterVehicleGrosz=netGrosz-cost
        insuranceGrosz = parts.contains { $0.insuranceGrosz != nil } ? parts.reduce(0){$0+($1.insuranceGrosz ?? 0)} : nil
        taxGrosz = parts.contains { $0.taxGrosz != nil } ? parts.reduce(0){$0+($1.taxGrosz ?? 0)} : nil
        serviceGrosz = parts.contains { $0.serviceGrosz != nil } ? parts.reduce(0){$0+($1.serviceGrosz ?? 0)} : nil
        serviceDays = parts.contains { $0.serviceDays != nil } ? parts.reduce(0){$0+($1.serviceDays ?? 0)} : nil
        serviceRecords = parts.contains { $0.serviceRecords != nil } ? parts.flatMap { $0.serviceRecords ?? [] } : nil
        carSaleRevenueGrosz = parts.contains { $0.carSaleRevenueGrosz != nil } ? parts.reduce(0){$0+($1.carSaleRevenueGrosz ?? 0)} : nil
        carPurchaseExpenseGrosz = parts.contains { $0.carPurchaseExpenseGrosz != nil } ? parts.reduce(0){$0+($1.carPurchaseExpenseGrosz ?? 0)} : nil
        loanPrepaymentGrosz = parts.contains { $0.loanPrepaymentGrosz != nil } ? parts.reduce(0){$0+($1.loanPrepaymentGrosz ?? 0)} : nil
        endLoanBalanceGrosz = last.endLoanBalanceGrosz
        living=LivingCosts(parts:parts.compactMap(\.living))
    }

    init(_ entries: [Entry], minutes: Int, energy: Double, fatigue: Double, traces: [ShiftTrace], closedDays: Int, plans: [Lifestyle], housing: Tier = .premium, vehicle: Vehicle = .easy, carModel: CarModel? = nil, financing: VehicleFinancing? = nil, period:Int = Rules.billingPeriodDays, offset:Int = 0, includeInsurance:Bool = false, taxGrosz:Int? = nil, serviceRecords:[ServiceRecord]? = nil, endRating:Double? = nil, carSaleRevenueGrosz:Int? = nil, carPurchaseExpenseGrosz:Int? = nil, loanPrepaymentGrosz:Int? = nil, endLoanBalanceGrosz:Int? = nil, monthlyInstallmentGrosz:Int = Vehicle.installmentGrosz) {
        endFatigue = fatigue
        self.endRating = endRating
        self.carModel = carModel
        self.financing = financing
        self.carSaleRevenueGrosz = carSaleRevenueGrosz
        self.carPurchaseExpenseGrosz = carPurchaseExpenseGrosz
        self.loanPrepaymentGrosz = loanPrepaymentGrosz
        self.endLoanBalanceGrosz = endLoanBalanceGrosz
        minimumEnergyPercent = traces.reduce(energy) { min($0, $1.endEnergy) }
        rides = entries.count
        self.minutes = minutes
        distanceTenthsKm = entries.reduce(0) { $0 + $1.ride.tenths }
        revenueGrosz = entries.reduce(0) { $0 + $1.ride.fare }
        fuelGrosz = entries.reduce(0) { $0 + $1.ride.fuel }
        feesGrosz = entries.reduce(0) { $0 + $1.ride.fee }
        netGrosz = revenueGrosz - fuelGrosz - feesGrosz
        let effectiveFinancing = financing ?? vehicle.startingFinancing
        let cost = effectiveFinancing.cost(days: closedDays, shifts: traces.count, period:period, offset:offset, monthlyInstallmentGrosz:monthlyInstallmentGrosz)
        vehicleCostGrosz = cost
        let afterCar = netGrosz - cost
        afterVehicleGrosz = afterCar
        let effectiveCar = carModel ?? vehicle.startingCar
        let insurance = includeInsurance ? effectiveFinancing.insuranceCost(for: effectiveCar, days: closedDays, period:period, offset:offset) : nil
        insuranceGrosz = insurance
        self.taxGrosz = taxGrosz
        self.serviceRecords = serviceRecords
        let svcDays = serviceRecords.map(\.count)
        let svcCost = serviceRecords.map { $0.reduce(0) { $0 + $1.costGrosz } }
        serviceDays = svcDays
        serviceGrosz = svcCost
        let available = afterCar - (insurance ?? 0) - (svcCost ?? 0) - (taxGrosz ?? 0) + (carSaleRevenueGrosz ?? 0) - (carPurchaseExpenseGrosz ?? 0) - (loanPrepaymentGrosz ?? 0)
        living = LivingCosts(days: closedDays, operatingNet: available, plans: plans, housing: housing, period:period, offset:offset)
        endEnergyPercent = energy
    }
}

struct Result: Codable, Equatable {
    let version: String
    let completedAt: Date?
    let monthlyHousing: [Tier]?
    let months: [Summary]?
    let year: Summary?
    let odometerTenthsKm, distanceSinceServiceTenthsKm: Int? // Absent before 0.29
    let activeCarOdometerTenthsKm: Int? // Absent before 0.31
    let servicePending: Bool? // Absent before 0.29
    let serviceRecords: [ServiceRecord]? // Absent before 0.29
    let finalRating: Double? // Absent before 0.30
    let startingVehicleModel, startingTariff: String? // Absent before 0.31
    let activeCarModel: CarModel? // Absent before 0.31
    let activeFinancing: VehicleFinancing? // Absent before 0.33
    let ownedCarValueGrosz: Int? // Absent before 0.31
    let carMarketValueGrosz: Int? // Absent before 0.34
    let netCarValueGrosz: Int? // Absent before 0.34
    let startingLoanPrincipalGrosz: Int? // Absent before 0.34
    let loanInterestRatePercent: Int? // Absent before 0.34
    let loanInstallmentPaidGrosz: Int? // Absent before 0.34
    let loanPrepaymentPaidGrosz: Int? // Absent before 0.34
    let loanBalanceGrosz: Int? // Absent before 0.34
    let monthlyCars: [CarModel]? // Absent before 0.31
    let monthlyFinancing: [VehicleFinancing]? // Absent before 0.31
    let carHistory: [CarHistoryEntry]? // Absent before 0.31
    let carTransactions: [CarTransaction]? // Absent before 0.31
    let loanTransactions: [LoanTransaction]? // Absent before 0.34
    let dailyDemandPercent: [Int]? // Absent through 0.23
    let vehicle: Vehicle?
    let vehicleModel, tariff: String? // Absent through 0.22
    let housing: Tier? // Absent before 0.21
    let weeklyLifestyles: [Lifestyle]? // Absent before 0.20
    let shifts: [ShiftTrace]
    let forecast: [Weather]
    let completedSchedule: [Choice]
    let season: Season
    let id: UUID
    let weeks: [Summary]
    let month: Summary

    init?(_ game: Game, date:Date = Date()) {
        guard game.done else { return nil }
        version = game.annual ? "0.38" : "0.24"
        completedAt = game.annual ? date : nil
        monthlyHousing = game.annual ? game.housingHistory : nil
        months = game.annual ? game.months : nil
        year = game.annual ? game.year : nil
        odometerTenthsKm = game.annual ? game.odometerTenthsKm : nil
        activeCarOdometerTenthsKm = game.annual ? game.activeCarOdometerTenthsKm : nil
        distanceSinceServiceTenthsKm = game.annual ? game.distanceSinceServiceTenthsKm : nil
        servicePending = game.annual ? game.servicePending : nil
        serviceRecords = game.annual ? game.serviceRecords : nil
        finalRating = game.annual ? game.rating : nil
        startingVehicleModel = game.annual ? game.vehicle.startingCar.rawValue : nil
        startingTariff = game.annual ? game.vehicle.startingCar.tariff : nil
        activeCarModel = game.annual ? game.activeCar : nil
        activeFinancing = game.annual ? game.activeFinancing : nil
        ownedCarValueGrosz = game.annual ? game.ownedCarValueGrosz : nil
        carMarketValueGrosz = game.annual ? game.carMarketValueGrosz : nil
        netCarValueGrosz = game.annual ? game.netCarValueGrosz : nil
        startingLoanPrincipalGrosz = game.annual ? game.startingLoanPrincipalGrosz : nil
        loanInterestRatePercent = game.annual ? Rules.loanInterestRatePercent : nil
        loanInstallmentPaidGrosz = game.annual ? game.loanInstallmentPaidGrosz : nil
        loanPrepaymentPaidGrosz = game.annual ? game.loanPrepaymentPaidGrosz : nil
        loanBalanceGrosz = game.annual ? game.loanBalanceGrosz : nil
        monthlyCars = game.annual ? game.monthlyCars : nil
        monthlyFinancing = game.annual ? game.monthlyFinancing : nil
        carHistory = game.annual ? game.carHistory : nil
        carTransactions = game.annual ? game.carTransactions : nil
        loanTransactions = game.annual ? game.loanTransactions : nil
        dailyDemandPercent = game.demand.days
        vehicle = game.vehicle
        vehicleModel = game.activeCar.rawValue
        tariff = game.activeCar.tariff
        housing = game.housing
        weeklyLifestyles = game.lifestyles
        shifts = game.traces
        forecast = game.forecast
        completedSchedule = game.completed
        season = game.season
        id = game.id
        weeks = game.weeks
        month = game.month
    }

    static var folder: URL {
        if let raw = getenv("TAXI_RESULTS_DIR"), let custom = String(validatingCString: raw), !custom.isEmpty {
            return URL(fileURLWithPath: custom, isDirectory: true)
        }
        return URL.applicationSupportDirectory.appending(path: "Economy Simulator 1/Results", directoryHint: .isDirectory)
    }
    func file(in folder: URL) -> URL {
        folder.appendingPathComponent(id.uuidString + ".json")
    }
    func save(in folder: URL) throws {
        let url = file(in: folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if !FileManager.default.fileExists(atPath: url.path) {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(self)
            try AtomicFileIO.writeNewFileAtomically(data, to: url)
        }
        let stored = try JSONDecoder().decode(Result.self, from: Data(contentsOf: url))
        guard stored == self else { throw CocoaError(.fileReadCorruptFile) }
    }
}

enum ScoreBoard: String, CaseIterable, Equatable {
    case current = "0.34–0.38"
    case v033 = "0.33"
    case v032 = "0.32"
    case v031 = "0.31"
    case v030 = "0.30"
    case v029 = "0.29"
    case v028 = "0.28"
    case legacy = "0.25–0.26"

    var versions: Set<String> {
        switch self {
        case .current: return ["0.34", "0.35", "0.36", "0.37", "0.38"]
        case .v033: return ["0.33"]
        case .v032: return ["0.32"]
        case .v031: return ["0.31"]
        case .v030: return ["0.30"]
        case .v029: return ["0.29"]
        case .v028: return ["0.28"]
        case .legacy: return ["0.25", "0.26"]
        }
    }
}

struct Score: Identifiable, Equatable {
    static let currentVersions: Set<String> = ScoreBoard.current.versions
    static let v033Versions: Set<String> = ScoreBoard.v033.versions
    static let v032Versions: Set<String> = ScoreBoard.v032.versions
    static let v031Versions: Set<String> = ScoreBoard.v031.versions
    static let v030Versions: Set<String> = ScoreBoard.v030.versions
    static let v029Versions: Set<String> = ScoreBoard.v029.versions
    static let v028Versions: Set<String> = ScoreBoard.v028.versions
    static let legacyVersions: Set<String> = ScoreBoard.legacy.versions
    let id: UUID
    let level: Vehicle
    let board: ScoreBoard
    let date: Date
    let balance: Int
    let ownedCarValueGrosz: Int?
    let activeCarModel: CarModel?
    let activeFinancing: VehicleFinancing?
    let loanBalanceGrosz: Int?
    let netCarValueGrosz: Int?

    init?(_ result:Result) {
        let resolvedBoard: ScoreBoard
        if Self.currentVersions.contains(result.version) {
            resolvedBoard = .current
        } else if Self.v033Versions.contains(result.version) {
            resolvedBoard = .v033
        } else if Self.v032Versions.contains(result.version) {
            resolvedBoard = .v032
        } else if Self.v031Versions.contains(result.version) {
            resolvedBoard = .v031
        } else if Self.v030Versions.contains(result.version) {
            resolvedBoard = .v030
        } else if Self.v029Versions.contains(result.version) {
            resolvedBoard = .v029
        } else if Self.v028Versions.contains(result.version) {
            resolvedBoard = .v028
        } else if Self.legacyVersions.contains(result.version) {
            resolvedBoard = .legacy
        } else {
            return nil
        }
        guard let level=result.vehicle, let date=result.completedAt,
              result.completedSchedule.count==GameCalendar.days, result.weeks.count==52,
              result.dailyDemandPercent?.count==GameCalendar.days, result.season.days.count==GameCalendar.days,
              result.forecast.count==GameCalendar.days, result.weeklyLifestyles?.count==52,
              result.monthlyHousing?.count==12, let months=result.months, months.count==12,
              let year=result.year, let costs=year.living, costs.closedDays==GameCalendar.days,
              result.weeks.allSatisfy({$0.living?.closedDays==7}),
              zip(months,GameCalendar.lengths).allSatisfy({$0.living?.closedDays==$1*7}),
              year==Summary(parts:months), year==Summary(parts:result.weeks)
        else { return nil }

        let hasNoRatingFields = result.finalRating == nil &&
            year.endRating == nil &&
            result.weeks.allSatisfy({ $0.endRating == nil }) &&
            months.allSatisfy({ $0.endRating == nil }) &&
            result.shifts.allSatisfy({ $0.ratingBefore == nil && $0.shiftQuality == nil && $0.ratingAfter == nil })

        let hasNoLoanFields = result.startingLoanPrincipalGrosz == nil &&
            result.loanInterestRatePercent == nil &&
            result.loanInstallmentPaidGrosz == nil &&
            result.loanPrepaymentPaidGrosz == nil &&
            result.loanBalanceGrosz == nil &&
            result.carMarketValueGrosz == nil &&
            result.netCarValueGrosz == nil &&
            result.loanTransactions == nil &&
            year.loanPrepaymentGrosz == nil && year.endLoanBalanceGrosz == nil &&
            result.weeks.allSatisfy({ $0.loanPrepaymentGrosz == nil && $0.endLoanBalanceGrosz == nil }) &&
            months.allSatisfy({ $0.loanPrepaymentGrosz == nil && $0.endLoanBalanceGrosz == nil }) &&
            (result.carHistory ?? []).allSatisfy({ $0.loanPaidOffAtWeek == nil && $0.loanPaidOffAtMonth == nil })

        let hasNoCarMarketFields = hasNoLoanFields &&
            result.startingVehicleModel == nil &&
            result.startingTariff == nil &&
            result.activeCarModel == nil &&
            result.activeFinancing == nil &&
            result.activeCarOdometerTenthsKm == nil &&
            result.ownedCarValueGrosz == nil &&
            result.monthlyCars == nil &&
            result.monthlyFinancing == nil &&
            result.carHistory == nil &&
            result.carTransactions == nil &&
            year.carSaleRevenueGrosz == nil && year.carPurchaseExpenseGrosz == nil &&
            year.carModel == nil && year.financing == nil &&
            result.weeks.allSatisfy({ $0.carSaleRevenueGrosz == nil && $0.carPurchaseExpenseGrosz == nil && $0.carModel == nil && $0.financing == nil }) &&
            months.allSatisfy({ $0.carSaleRevenueGrosz == nil && $0.carPurchaseExpenseGrosz == nil && $0.carModel == nil && $0.financing == nil }) &&
            (result.serviceRecords ?? []).allSatisfy({ $0.carModel == nil && $0.activeCarOdometerTenthsKm == nil })

        func validateRatingReplay() -> Bool {
            guard let finalRating = result.finalRating, finalRating.isFinite,
                  (Rules.minRating...Rules.maxAchievableRating).contains(finalRating),
                  let yearEndRating = year.endRating, yearEndRating.isFinite,
                  abs(yearEndRating - finalRating) <= 1e-12
            else { return false }
            var runningRating = Rules.initialRating
            var prevShiftIdx = -1
            var shiftIndex = 0
            for wIndex in 0..<52 {
                let weekNum = wIndex + 1
                while shiftIndex < result.shifts.count && result.shifts[shiftIndex].week == weekNum {
                    let trace = result.shifts[shiftIndex]
                    let idx = (trace.week - 1) * 7 + trace.day
                    guard idx > prevShiftIdx else { return false }
                    prevShiftIdx = idx
                    guard trace.fatigueBeforeSleep.isFinite,
                          (0.0...100.0).contains(trace.fatigueBeforeSleep),
                          trace.rides >= 0,
                          let rBefore = trace.ratingBefore, rBefore.isFinite,
                          let rAfter = trace.ratingAfter, rAfter.isFinite,
                          abs(rBefore - runningRating) <= 1e-12
                    else { return false }
                    if trace.rides > 0 {
                        let expectedQ = Rules.shiftQuality(fatigueBeforeSleep: trace.fatigueBeforeSleep)
                        let expectedAfter = Rules.nextRating(current: runningRating, fatigueBeforeSleep: trace.fatigueBeforeSleep, completedRides: trace.rides)
                        guard let q = trace.shiftQuality, q.isFinite,
                              abs(q - expectedQ) <= 1e-12,
                              abs(rAfter - expectedAfter) <= 1e-12
                        else { return false }
                        runningRating = expectedAfter
                    } else {
                        guard trace.shiftQuality == nil,
                              abs(rAfter - runningRating) <= 1e-12
                        else { return false }
                    }
                    shiftIndex += 1
                }
                guard let wEndRating = result.weeks[wIndex].endRating, wEndRating.isFinite,
                      abs(wEndRating - runningRating) <= 1e-12
                else { return false }
            }
            guard shiftIndex == result.shifts.count,
                  abs(finalRating - runningRating) <= 1e-12
            else { return false }
            return true
        }

        func validateShiftsMatchSchedule() -> Bool {
            var shiftDays = Set<Int>()
            for trace in result.shifts {
                guard (1...52).contains(trace.week), (0...6).contains(trace.day), trace.shift.shift != nil else { return false }
                let idx = (trace.week - 1) * 7 + trace.day
                guard shiftDays.insert(idx).inserted,
                      result.completedSchedule[idx] == trace.shift
                else { return false }
            }
            let workedCount = result.completedSchedule.filter { $0.shift != nil }.count
            return result.shifts.count == workedCount
        }

        switch resolvedBoard {
        case .legacy:
            guard hasNoRatingFields, hasNoCarMarketFields,
                  year.insuranceGrosz==nil, year.taxGrosz==nil,
                  year.serviceGrosz==nil, year.serviceDays==nil, year.serviceRecords==nil,
                  result.odometerTenthsKm==nil, result.distanceSinceServiceTenthsKm==nil,
                  result.servicePending==nil, result.serviceRecords==nil,
                  result.completedSchedule.allSatisfy({ $0 != .service }),
                  result.weeks.allSatisfy({$0.insuranceGrosz==nil && $0.taxGrosz==nil && $0.serviceGrosz==nil && $0.serviceDays==nil && $0.serviceRecords==nil}),
                  months.allSatisfy({$0.insuranceGrosz==nil && $0.taxGrosz==nil && $0.serviceGrosz==nil && $0.serviceDays==nil && $0.serviceRecords==nil}),
                  costs.disposableBalanceGrosz==year.netGrosz-(year.vehicleCostGrosz ?? 0)-costs.totalLivingCostsGrosz
            else { return nil }
        case .v028:
            guard hasNoRatingFields, hasNoCarMarketFields,
                  let yearIns=year.insuranceGrosz, let yearTax=year.taxGrosz,
                  yearIns==level.monthlyInsuranceGrosz*12,
                  year.serviceGrosz==nil, year.serviceDays==nil, year.serviceRecords==nil,
                  result.odometerTenthsKm==nil, result.distanceSinceServiceTenthsKm==nil,
                  result.servicePending==nil, result.serviceRecords==nil,
                  result.completedSchedule.allSatisfy({ $0 != .service }),
                  result.weeks.allSatisfy({$0.serviceGrosz==nil && $0.serviceDays==nil && $0.serviceRecords==nil}),
                  months.allSatisfy({$0.serviceGrosz==nil && $0.serviceDays==nil && $0.serviceRecords==nil})
            else { return nil }
            var start=0
            for (mIndex, length) in GameCalendar.lengths.enumerated() {
                let month=months[mIndex]
                let monthWeeks=result.weeks[start..<(start+length)]
                guard let mIns=month.insuranceGrosz, let mTax=month.taxGrosz,
                      mIns==level.monthlyInsuranceGrosz,
                      month==Summary(parts:Array(monthWeeks))
                else { return nil }
                let expectedTax=Rules.incomeTax(base:month.netGrosz-(month.vehicleCostGrosz ?? 0)-mIns)
                guard mTax==expectedTax else { return nil }
                for (offset, w) in monthWeeks.enumerated() {
                    let expectedWeekIns = level.insuranceCost(days:7, period:length*7, offset:offset*7)
                    guard w.insuranceGrosz == expectedWeekIns, let wTax=w.taxGrosz else { return nil }
                    let expectedWeekTax = (offset == length - 1) ? expectedTax : 0
                    guard wTax == expectedWeekTax else { return nil }
                }
                start += length
            }
            guard costs.disposableBalanceGrosz==year.netGrosz-(year.vehicleCostGrosz ?? 0)-yearIns-yearTax-costs.totalLivingCostsGrosz
            else { return nil }
        case .v029, .v030:
            guard hasNoCarMarketFields,
                  let odometer=result.odometerTenthsKm,
                  let sinceService=result.distanceSinceServiceTenthsKm,
                  let pending=result.servicePending,
                  let records=result.serviceRecords,
                  let yearIns=year.insuranceGrosz, let yearTax=year.taxGrosz,
                  let yearSvc=year.serviceGrosz, let yearSvcDays=year.serviceDays,
                  let yearSvcRecords=year.serviceRecords,
                  result.month == months.last,
                  odometer >= 0, sinceService >= 0,
                  odometer == year.distanceTenthsKm,
                  pending == Rules.isServiceDue(distanceTenthsKm:sinceService),
                  yearIns == level.monthlyInsuranceGrosz * 12,
                  yearSvcRecords == records,
                  yearSvcDays == records.count,
                  yearSvc == records.reduce(0, { $0 + $1.costGrosz })
            else { return nil }

            var prevDayIdx = -1
            var prevOdometer = 0
            var recordDays = Set<Int>()
            for rec in records {
                guard (1...52).contains(rec.week), (0...6).contains(rec.day) else { return nil }
                let idx = (rec.week - 1) * 7 + rec.day
                guard idx > prevDayIdx, idx > 0 else { return nil }
                guard rec.costGrosz == level.serviceCostGrosz,
                      rec.distanceSincePreviousServiceTenthsKm >= Rules.serviceIntervalTenthsKm,
                      rec.odometerTenthsKm == prevOdometer + rec.distanceSincePreviousServiceTenthsKm,
                      result.completedSchedule[idx] == .service,
                      result.completedSchedule[idx - 1].shift != nil
                else { return nil }
                recordDays.insert(idx)
                prevDayIdx = idx
                prevOdometer = rec.odometerTenthsKm
            }
            guard odometer == prevOdometer + sinceService else { return nil }
            if pending {
                guard result.completedSchedule[GameCalendar.days - 1].shift != nil else { return nil }
            }
            let scheduledServiceDays = Set(result.completedSchedule.enumerated().compactMap { $0.element == .service ? $0.offset : nil })
            guard scheduledServiceDays == recordDays, validateShiftsMatchSchedule() else { return nil }

            if resolvedBoard == .v029 {
                guard hasNoRatingFields else { return nil }
            } else {
                guard validateRatingReplay() else { return nil }
            }

            var start=0
            for (mIndex, length) in GameCalendar.lengths.enumerated() {
                let month=months[mIndex]
                let monthWeeks=result.weeks[start..<(start+length)]
                guard let mIns=month.insuranceGrosz, let mTax=month.taxGrosz,
                      let mSvc=month.serviceGrosz, let mSvcDays=month.serviceDays,
                      let mSvcRecs=month.serviceRecords, let mLiving=month.living,
                      mIns == level.monthlyInsuranceGrosz,
                      mSvcDays == mSvcRecs.count,
                      mSvc == mSvcRecs.reduce(0, { $0 + $1.costGrosz }),
                      month == Summary(parts:Array(monthWeeks))
                else { return nil }
                let expectedTax=Rules.incomeTax(base:month.netGrosz-(month.vehicleCostGrosz ?? 0)-mIns-mSvc)
                guard mTax == expectedTax,
                      mLiving.disposableBalanceGrosz == month.netGrosz - (month.vehicleCostGrosz ?? 0) - mIns - mSvc - mTax - mLiving.totalLivingCostsGrosz
                else { return nil }
                for (offset, w) in monthWeeks.enumerated() {
                    let weekNumber = start + offset + 1
                    let weekSched = result.completedSchedule[((weekNumber - 1) * 7)..<(weekNumber * 7)]
                    let weekWorked = weekSched.filter { $0.shift != nil }.count
                    guard weekWorked <= 5 else { return nil }
                    let expectedWeekCar = level.cost(days:7, shifts:weekWorked, period:length*7, offset:offset*7)
                    let expectedWeekIns = level.insuranceCost(days:7, period:length*7, offset:offset*7)
                    guard let wCar=w.vehicleCostGrosz, wCar == expectedWeekCar,
                          let wIns=w.insuranceGrosz, wIns == expectedWeekIns,
                          let wTax=w.taxGrosz,
                          let wSvc=w.serviceGrosz, let wSvcDays=w.serviceDays,
                          let wSvcRecs=w.serviceRecords, let wLiving=w.living,
                          wSvcDays == wSvcRecs.count,
                          wSvc == wSvcRecs.reduce(0, { $0 + $1.costGrosz }),
                          wSvcRecs.allSatisfy({ $0.week == weekNumber })
                    else { return nil }
                    let expectedWeekTax = (offset == length - 1) ? expectedTax : 0
                    guard wTax == expectedWeekTax,
                          wLiving.disposableBalanceGrosz == w.netGrosz - wCar - wIns - wSvc - wTax - wLiving.totalLivingCostsGrosz
                    else { return nil }
                }
                start += length
            }
            guard costs.disposableBalanceGrosz == year.netGrosz - (year.vehicleCostGrosz ?? 0) - yearIns - yearSvc - yearTax - costs.totalLivingCostsGrosz
            else { return nil }
        case .v033, .v032, .v031:
            guard hasNoLoanFields else { return nil }
            let allowRentalBuyout = (resolvedBoard == .v033)
            let useDynamicValuation = (resolvedBoard == .v033 || resolvedBoard == .v032)
            let expectedFinalFinancing: VehicleFinancing
            if allowRentalBuyout {
                guard let af = result.activeFinancing else { return nil }
                expectedFinalFinancing = af
            } else {
                guard result.activeFinancing == nil else { return nil }
                expectedFinalFinancing = level.startingFinancing
            }
            guard let odometer=result.odometerTenthsKm,
                  let activeOdo=result.activeCarOdometerTenthsKm,
                  let sinceService=result.distanceSinceServiceTenthsKm,
                  let pending=result.servicePending,
                  let records=result.serviceRecords,
                  let startModel=result.startingVehicleModel,
                  let startTariff=result.startingTariff,
                  let activeCar=result.activeCarModel,
                  let ownedVal=result.ownedCarValueGrosz,
                  let mCars=result.monthlyCars, mCars.count == 12,
                  let mFin=result.monthlyFinancing, mFin.count == 12,
                  let cHistory=result.carHistory, !cHistory.isEmpty,
                  let cTx=result.carTransactions, cTx.count % 2 == 0,
                  let yearIns=year.insuranceGrosz, let yearTax=year.taxGrosz,
                  let yearSvc=year.serviceGrosz, let yearSvcDays=year.serviceDays,
                  let yearSvcRecords=year.serviceRecords,
                  let yearSaleRev=year.carSaleRevenueGrosz,
                  let yearBuyExp=year.carPurchaseExpenseGrosz,
                  result.month == months.last,
                  startModel == level.startingCar.rawValue,
                  startTariff == level.startingCar.tariff,
                  result.vehicleModel == activeCar.rawValue,
                  result.tariff == activeCar.tariff,
                  year.carModel == activeCar,
                  year.financing == expectedFinalFinancing,
                  odometer >= 0, activeOdo >= 0, sinceService >= 0,
                  activeOdo <= odometer,
                  odometer == year.distanceTenthsKm,
                  pending == Rules.isServiceDue(distanceTenthsKm:sinceService),
                  yearSvcRecords == records,
                  yearSvcDays == records.count,
                  yearSvc == records.reduce(0, { $0 + $1.costGrosz }),
                  validateShiftsMatchSchedule(),
                  validateRatingReplay()
            else { return nil }

            if !allowRentalBuyout {
                // 0.31–0.32: Medium and Hard cannot execute car market transactions and financing cannot change.
                guard mFin.allSatisfy({ $0 == level.startingFinancing }),
                      cTx.allSatisfy({ $0.kind == .sale || $0.kind == .purchase }),
                      cHistory.allSatisfy({ $0.returnedAtWeek == nil && $0.returnedAtMonth == nil && $0.returnTransactionId == nil })
                else { return nil }
                if level != .easy {
                    guard cTx.isEmpty else { return nil }
                }
            } else {
                // 0.33: Hard remains locked from car market transactions.
                if level == .hard {
                    guard cTx.isEmpty else { return nil }
                }
            }

            // Precompute cumulative weekly distance and disposable cash before each week.
            var cumDistBeforeWeek = [Int](repeating: 0, count: 53)
            var cumCashBeforeWeek = [Int](repeating: 0, count: 53)
            for wIdx in 0..<52 {
                cumDistBeforeWeek[wIdx + 1] = cumDistBeforeWeek[wIdx] + result.weeks[wIdx].distanceTenthsKm
                guard let wLiving = result.weeks[wIdx].living else { return nil }
                cumCashBeforeWeek[wIdx + 1] = cumCashBeforeWeek[wIdx] + wLiving.disposableBalanceGrosz
            }
            var monthStartWeeks = [Int]()
            do {
                var wAcc = 1
                for len in GameCalendar.lengths {
                    monthStartWeeks.append(wAcc)
                    wAcc += len
                }
            }

            // Validate paired atomic car transactions and replay car ownership & financing timeline.
            let txPairCount = cTx.count / 2
            guard cHistory.count == txPairCount + 1 else { return nil }
            var runningCar = level.startingCar
            var runningFin = level.startingFinancing
            var prevTxWeek = 0
            var prevCarStartTotalOdo = 0
            var expectedMonthlyCars = Array(repeating: level.startingCar, count: 12)
            var expectedMonthlyFin = Array(repeating: level.startingFinancing, count: 12)
            var intraWeekCashDelta = [Int: Int]()
            var carStartTotalOdos = [0]
            var carFinancings = [level.startingFinancing]

            for pairIdx in 0..<txPairCount {
                let first = cTx[pairIdx * 2]
                let buy = cTx[pairIdx * 2 + 1]
                let expectedTxId = pairIdx + 1
                guard first.transactionId == expectedTxId, buy.transactionId == expectedTxId,
                      first.sequence == pairIdx * 2 + 1, buy.sequence == pairIdx * 2 + 2,
                      buy.kind == .purchase,
                      (1...12).contains(first.month),
                      first.month == buy.month, first.week == buy.week,
                      first.day == 0, buy.day == 0,
                      first.week == monthStartWeeks[first.month - 1],
                      first.week >= prevTxWeek,
                      result.completedSchedule[(first.week - 1) * 7] != .service,
                      first.carModel == runningCar,
                      buy.carOdometerTenthsKm == 0
                else { return nil }

                let expectedTotalOdo = cumDistBeforeWeek[first.week - 1]
                let expectedCarOdo = expectedTotalOdo - prevCarStartTotalOdo
                guard first.totalOdometerTenthsKm == expectedTotalOdo,
                      buy.totalOdometerTenthsKm == expectedTotalOdo,
                      first.carOdometerTenthsKm == expectedCarOdo,
                      expectedCarOdo >= 0,
                      buy.amountGrosz == buy.carModel.catalogPriceGrosz,
                      buy.signedCashFlowGrosz == -buy.amountGrosz
                else { return nil }

                let expectedCashBefore = cumCashBeforeWeek[first.week - 1] + (intraWeekCashDelta[first.week] ?? 0)
                guard first.cashBeforeTransactionGrosz == expectedCashBefore,
                      buy.cashBeforeTransactionGrosz == expectedCashBefore
                else { return nil }

                switch runningFin {
                case .rental:
                    guard allowRentalBuyout,
                          first.kind == .rentalReturn,
                          first.amountGrosz == 0,
                          first.signedCashFlowGrosz == 0,
                          first.cashAfterEntryGrosz == expectedCashBefore
                    else { return nil }
                    let expectedCashAfterBuy = expectedCashBefore - buy.amountGrosz
                    guard buy.cashAfterEntryGrosz == expectedCashAfterBuy,
                          expectedCashAfterBuy >= 0
                    else { return nil }
                    intraWeekCashDelta[first.week, default: 0] += -buy.amountGrosz
                    runningFin = .owned
                    runningCar = buy.carModel

                case .owned:
                    guard first.kind == .sale,
                          buy.carModel.tierRank > first.carModel.tierRank
                    else { return nil }
                    let expectedSaleAmount = useDynamicValuation
                        ? first.carModel.resaleValueGrosz(atOdometerTenthsKm: expectedCarOdo)
                        : first.carModel.resaleValueGrosz
                    let expectedCashAfterSale = expectedCashBefore + expectedSaleAmount
                    let expectedCashAfterBuy = expectedCashAfterSale - buy.amountGrosz
                    guard first.amountGrosz == expectedSaleAmount,
                          first.signedCashFlowGrosz == expectedSaleAmount,
                          first.cashAfterEntryGrosz == expectedCashAfterSale,
                          buy.cashAfterEntryGrosz == expectedCashAfterBuy,
                          expectedCashAfterBuy >= 0
                    else { return nil }
                    intraWeekCashDelta[first.week, default: 0] += expectedSaleAmount - buy.amountGrosz
                    runningCar = buy.carModel

                case .loan:
                    return nil
                }

                prevTxWeek = first.week
                prevCarStartTotalOdo = expectedTotalOdo
                carStartTotalOdos.append(expectedTotalOdo)
                carFinancings.append(runningFin)
                for m in (first.month - 1)..<12 {
                    expectedMonthlyCars[m] = runningCar
                    expectedMonthlyFin[m] = runningFin
                }
            }
            guard runningCar == activeCar, runningFin == expectedFinalFinancing,
                  mCars == expectedMonthlyCars, mFin == expectedMonthlyFin
            else { return nil }
            guard activeOdo == odometer - prevCarStartTotalOdo else { return nil }

            let expectedOwnedVal: Int
            if runningFin == .owned {
                expectedOwnedVal = useDynamicValuation
                    ? activeCar.resaleValueGrosz(atOdometerTenthsKm: activeOdo)
                    : activeCar.resaleValueGrosz
            } else {
                expectedOwnedVal = 0
            }
            guard ownedVal == expectedOwnedVal else { return nil }

            // Validate car history entries against transactions and odometers.
            var carServiceCounts = Array(repeating: 0, count: cHistory.count)
            var carServiceCosts = Array(repeating: 0, count: cHistory.count)

            // Map each week (1...52) to its active carHistory index (the last car starting at or before that week).
            func carHistoryIndex(forWeek w: Int) -> Int {
                var idx = 0
                for i in 1..<cHistory.count where cHistory[i].startWeek <= w { idx = i }
                return idx
            }

            // Validate service records chronology, per-car model/financing/cost, and both active & total odometer continuity.
            var prevDayIdx = -1
            var prevActiveOdoByCar = Array(repeating: 0, count: cHistory.count)
            var recordDays = Set<Int>()
            for rec in records {
                guard (1...52).contains(rec.week), (0...6).contains(rec.day) else { return nil }
                let idx = (rec.week - 1) * 7 + rec.day
                guard idx > prevDayIdx, idx > 0 else { return nil }
                let recMonthIdx = GameCalendar.monthsByWeek[rec.week - 1]
                let expectedCar = mCars[recMonthIdx]
                let expectedFin = mFin[recMonthIdx]
                let hIdx = carHistoryIndex(forWeek: rec.week)
                guard let recCar = rec.carModel, recCar == expectedCar,
                      let recActiveOdo = rec.activeCarOdometerTenthsKm,
                      rec.costGrosz == expectedFin.serviceCostGrosz(for: expectedCar),
                      rec.distanceSincePreviousServiceTenthsKm >= Rules.serviceIntervalTenthsKm,
                      recActiveOdo == prevActiveOdoByCar[hIdx] + rec.distanceSincePreviousServiceTenthsKm,
                      rec.odometerTenthsKm == carStartTotalOdos[hIdx] + recActiveOdo,
                      result.completedSchedule[idx] == .service,
                      result.completedSchedule[idx - 1].shift != nil
                else { return nil }
                recordDays.insert(idx)
                prevDayIdx = idx
                prevActiveOdoByCar[hIdx] = recActiveOdo
                carServiceCounts[hIdx] += 1
                carServiceCosts[hIdx] += rec.costGrosz
            }
            guard activeOdo == prevActiveOdoByCar[cHistory.count - 1] + sinceService else { return nil }
            if pending {
                guard result.completedSchedule[GameCalendar.days - 1].shift != nil else { return nil }
            }
            let scheduledServiceDays = Set(result.completedSchedule.enumerated().compactMap { $0.element == .service ? $0.offset : nil })
            guard scheduledServiceDays == recordDays else { return nil }

            // Validate every carHistory entry thoroughly.
            var totalHistoryOdo = 0
            for idx in 0..<cHistory.count {
                let h = cHistory[idx]
                guard h.index == idx + 1,
                      h.tariff == h.carModel.tariff,
                      h.farePercent == h.carModel.farePercent,
                      h.financing == carFinancings[idx],
                      h.serviceCount == carServiceCounts[idx],
                      h.serviceCostGrosz == carServiceCosts[idx]
                else { return nil }
                if idx == 0 {
                    guard h.acquisitionKind == .starting,
                          h.carModel == level.startingCar,
                          h.startWeek == 1, h.startMonth == 1,
                          h.purchasePriceGrosz == nil, h.purchaseTransactionId == nil
                    else { return nil }
                } else {
                    let buy = cTx[(idx - 1) * 2 + 1]
                    guard h.acquisitionKind == .cashPurchase,
                          h.financing == .owned,
                          h.carModel == buy.carModel,
                          h.startWeek == buy.week, h.startMonth == buy.month,
                          h.purchasePriceGrosz == buy.amountGrosz,
                          h.purchaseTransactionId == buy.transactionId
                    else { return nil }
                }
                if idx < cHistory.count - 1 {
                    let first = cTx[idx * 2]
                    if first.kind == .rentalReturn {
                        guard h.carModel == first.carModel,
                              h.soldAtWeek == nil, h.soldAtMonth == nil,
                              h.salePriceGrosz == nil, h.saleTransactionId == nil,
                              h.returnedAtWeek == first.week, h.returnedAtMonth == first.month,
                              h.returnTransactionId == first.transactionId,
                              h.odometerTenthsKm == first.carOdometerTenthsKm,
                              h.odometerTenthsKm - prevActiveOdoByCar[idx] < Rules.serviceIntervalTenthsKm
                        else { return nil }
                    } else {
                        guard h.carModel == first.carModel,
                              h.soldAtWeek == first.week, h.soldAtMonth == first.month,
                              h.salePriceGrosz == first.amountGrosz,
                              h.saleTransactionId == first.transactionId,
                              h.returnedAtWeek == nil, h.returnedAtMonth == nil,
                              h.returnTransactionId == nil,
                              h.odometerTenthsKm == first.carOdometerTenthsKm,
                              h.odometerTenthsKm - prevActiveOdoByCar[idx] < Rules.serviceIntervalTenthsKm
                        else { return nil }
                    }
                } else {
                    guard h.carModel == activeCar,
                          h.soldAtWeek == nil, h.soldAtMonth == nil,
                          h.salePriceGrosz == nil, h.saleTransactionId == nil,
                          h.returnedAtWeek == nil, h.returnedAtMonth == nil,
                          h.returnTransactionId == nil,
                          h.odometerTenthsKm == activeOdo
                    else { return nil }
                }
                totalHistoryOdo += h.odometerTenthsKm
            }
            guard totalHistoryOdo == odometer else { return nil }

            // Validate monthly and weekly ledgers with historical car/financing/insurance/service/capital separation.
            let totalSaleRev = cTx.filter { $0.kind == .sale }.reduce(0) { $0 + $1.amountGrosz }
            let totalBuyExp = cTx.filter { $0.kind == .purchase }.reduce(0) { $0 + $1.amountGrosz }
            let expectedYearIns = zip(mFin, mCars).reduce(0) { $0 + $1.0.monthlyInsuranceGrosz(for: $1.1) }
            guard yearSaleRev == totalSaleRev, yearBuyExp == totalBuyExp, yearIns == expectedYearIns else { return nil }

            var start = 0
            for (mIndex, length) in GameCalendar.lengths.enumerated() {
                let month = months[mIndex]
                let mCar = mCars[mIndex]
                let mFinMonth = mFin[mIndex]
                let monthWeeks = result.weeks[start..<(start + length)]
                let expectedMSale = cTx.filter { $0.month == mIndex + 1 && $0.kind == .sale }.reduce(0) { $0 + $1.amountGrosz }
                let expectedMBuy = cTx.filter { $0.month == mIndex + 1 && $0.kind == .purchase }.reduce(0) { $0 + $1.amountGrosz }
                guard let mIns = month.insuranceGrosz, let mTax = month.taxGrosz,
                      let mSvc = month.serviceGrosz, let mSvcDays = month.serviceDays,
                      let mSvcRecs = month.serviceRecords, let mLiving = month.living,
                      let mSale = month.carSaleRevenueGrosz, let mBuy = month.carPurchaseExpenseGrosz,
                      month.carModel == mCar, month.financing == mFinMonth,
                      mIns == mFinMonth.monthlyInsuranceGrosz(for: mCar),
                      mSale == expectedMSale, mBuy == expectedMBuy,
                      mSvcDays == mSvcRecs.count,
                      mSvc == mSvcRecs.reduce(0, { $0 + $1.costGrosz }),
                      month == Summary(parts: Array(monthWeeks))
                else { return nil }
                // Capital flows are excluded from the 12% monthly income tax base.
                let expectedTax = Rules.incomeTax(base: month.netGrosz - (month.vehicleCostGrosz ?? 0) - mIns - mSvc)
                guard mTax == expectedTax,
                      mLiving.disposableBalanceGrosz == month.netGrosz - (month.vehicleCostGrosz ?? 0) - mIns - mSvc - mTax - mLiving.totalLivingCostsGrosz + mSale - mBuy
                else { return nil }
                for (offset, w) in monthWeeks.enumerated() {
                    let weekNumber = start + offset + 1
                    let weekSched = result.completedSchedule[((weekNumber - 1) * 7)..<(weekNumber * 7)]
                    let weekWorked = weekSched.filter { $0.shift != nil }.count
                    guard weekWorked <= 5 else { return nil }
                    let expectedWeekCar = mFinMonth.cost(days: 7, shifts: weekWorked, period: length * 7, offset: offset * 7)
                    let expectedWeekIns = mFinMonth.insuranceCost(for: mCar, days: 7, period: length * 7, offset: offset * 7)
                    let expectedWSale = cTx.filter { $0.week == weekNumber && $0.kind == .sale }.reduce(0) { $0 + $1.amountGrosz }
                    let expectedWBuy = cTx.filter { $0.week == weekNumber && $0.kind == .purchase }.reduce(0) { $0 + $1.amountGrosz }
                    guard let wCar = w.vehicleCostGrosz, wCar == expectedWeekCar,
                          let wIns = w.insuranceGrosz, wIns == expectedWeekIns,
                          let wTax = w.taxGrosz,
                          let wSvc = w.serviceGrosz, let wSvcDays = w.serviceDays,
                          let wSvcRecs = w.serviceRecords, let wLiving = w.living,
                          let wSale = w.carSaleRevenueGrosz, let wBuy = w.carPurchaseExpenseGrosz,
                          w.carModel == mCar, w.financing == mFinMonth,
                          wSale == expectedWSale, wBuy == expectedWBuy,
                          wSvcDays == wSvcRecs.count,
                          wSvc == wSvcRecs.reduce(0, { $0 + $1.costGrosz }),
                          wSvcRecs.allSatisfy({ $0.week == weekNumber })
                    else { return nil }
                    let expectedWeekTax = (offset == length - 1) ? expectedTax : 0
                    guard wTax == expectedWeekTax,
                          wLiving.disposableBalanceGrosz == w.netGrosz - wCar - wIns - wSvc - wTax - wLiving.totalLivingCostsGrosz + wSale - wBuy
                    else { return nil }
                }
                start += length
            }
            guard costs.disposableBalanceGrosz == year.netGrosz - (year.vehicleCostGrosz ?? 0) - yearIns - yearSvc - yearTax - costs.totalLivingCostsGrosz + yearSaleRev - yearBuyExp
            else { return nil }

        case .current:
            guard let odometer=result.odometerTenthsKm,
                  let activeOdo=result.activeCarOdometerTenthsKm,
                  let sinceService=result.distanceSinceServiceTenthsKm,
                  let pending=result.servicePending,
                  let records=result.serviceRecords,
                  let startModel=result.startingVehicleModel,
                  let startTariff=result.startingTariff,
                  let activeCar=result.activeCarModel,
                  let finalFinancing=result.activeFinancing,
                  let ownedVal=result.ownedCarValueGrosz,
                  let carMarketVal=result.carMarketValueGrosz,
                  let netCarVal=result.netCarValueGrosz,
                  let startLoan=result.startingLoanPrincipalGrosz,
                  let loanRate=result.loanInterestRatePercent,
                  let loanInstPaid=result.loanInstallmentPaidGrosz,
                  let loanPrepayPaid=result.loanPrepaymentPaidGrosz,
                  let finalLoanBal=result.loanBalanceGrosz,
                  let mCars=result.monthlyCars, mCars.count == 12,
                  let mFin=result.monthlyFinancing, mFin.count == 12,
                  let cHistory=result.carHistory, !cHistory.isEmpty,
                  let cTx=result.carTransactions, cTx.count % 2 == 0,
                  let lTx=result.loanTransactions,
                  let yearIns=year.insuranceGrosz, let yearTax=year.taxGrosz,
                  let yearSvc=year.serviceGrosz, let yearSvcDays=year.serviceDays,
                  let yearSvcRecords=year.serviceRecords,
                  let yearSaleRev=year.carSaleRevenueGrosz,
                  let yearBuyExp=year.carPurchaseExpenseGrosz,
                  let yearLoanPrepay=year.loanPrepaymentGrosz,
                  let yearEndLoanBal=year.endLoanBalanceGrosz,
                  result.month == months.last,
                  startModel == level.startingCar.rawValue,
                  startTariff == level.startingCar.tariff,
                  startLoan == level.startingLoanPrincipalGrosz,
                  loanRate == Rules.loanInterestRatePercent,
                  startLoan >= 0, loanInstPaid >= 0, loanPrepayPaid >= 0, finalLoanBal >= 0,
                  carMarketVal >= 0, ownedVal >= 0,
                  result.vehicleModel == activeCar.rawValue,
                  result.tariff == activeCar.tariff,
                  year.carModel == activeCar,
                  year.financing == mFin[11],
                  odometer >= 0, activeOdo >= 0, sinceService >= 0,
                  activeOdo <= odometer,
                  odometer == year.distanceTenthsKm,
                  pending == Rules.isServiceDue(distanceTenthsKm:sinceService),
                  yearSvcRecords == records,
                  yearSvcDays == records.count,
                  yearSvc == records.reduce(0, { $0 + $1.costGrosz }),
                  validateShiftsMatchSchedule(),
                  validateRatingReplay()
            else { return nil }

            var cumDistBeforeWeek = [Int](repeating: 0, count: 53)
            var cumCashBeforeWeek = [Int](repeating: 0, count: 53)
            for wIdx in 0..<52 {
                cumDistBeforeWeek[wIdx + 1] = cumDistBeforeWeek[wIdx] + result.weeks[wIdx].distanceTenthsKm
                guard let wLiving = result.weeks[wIdx].living else { return nil }
                cumCashBeforeWeek[wIdx + 1] = cumCashBeforeWeek[wIdx] + wLiving.disposableBalanceGrosz
            }
            var monthStartWeeks = [Int]()
            do {
                var wAcc = 1
                for len in GameCalendar.lengths {
                    monthStartWeeks.append(wAcc)
                    wAcc += len
                }
            }

            let txPairCount = cTx.count / 2
            guard cHistory.count == txPairCount + 1 else { return nil }

            // Chronological month-by-month replay: level sets ONLY the starting state;
            // all subsequent rules depend exclusively on runningFin, runningCar, and runningLoanBal.
            var runningCar = level.startingCar
            var runningFin = level.startingFinancing
            var runningLoanBal = startLoan
            var prevCarStartTotalOdo = 0
            var carStartTotalOdos = [0]
            var carFinancings = [level.startingFinancing]
            var loanPaidOffWeek: Int? = nil
            var loanPaidOffMonth: Int? = nil
            var lTxIdx = 0
            var cPairIdx = 0
            var totalLoanInstallments = 0
            var totalLoanPrepayments = 0
            var totalSaleRev = 0
            var totalBuyExp = 0
            var start = 0

            for (mIndex, length) in GameCalendar.lengths.enumerated() {
                let monthNum = mIndex + 1
                let monthStartWeek = monthStartWeeks[mIndex]
                var runningCash = cumCashBeforeWeek[monthStartWeek - 1]
                var monthLoanPrepay = 0
                var monthSale = 0
                var monthBuy = 0

                // 1. Voluntary loan prepayments on Month Day 1 before shift/day close (never on Service Day).
                while lTxIdx < lTx.count && lTx[lTxIdx].month == monthNum {
                    let tx = lTx[lTxIdx]
                    guard tx.transactionId == lTxIdx + 1,
                          tx.week == monthStartWeek,
                          tx.day == 0,
                          result.completedSchedule[(tx.week - 1) * 7] != .service,
                          runningFin == .loan,
                          runningLoanBal > 0,
                          tx.carModel == runningCar,
                          tx.amountGrosz > 0,
                          tx.signedCashFlowGrosz == -tx.amountGrosz,
                          tx.loanBalanceBeforeGrosz == runningLoanBal,
                          tx.amountGrosz <= runningLoanBal,
                          tx.loanBalanceAfterGrosz == runningLoanBal - tx.amountGrosz,
                          tx.cashBeforeTransactionGrosz == runningCash,
                          tx.amountGrosz <= runningCash,
                          tx.cashAfterTransactionGrosz == runningCash - tx.amountGrosz,
                          tx.paidOffLoan == (tx.loanBalanceAfterGrosz == 0)
                    else { return nil }
                    runningLoanBal = tx.loanBalanceAfterGrosz
                    runningCash = tx.cashAfterTransactionGrosz
                    monthLoanPrepay += tx.amountGrosz
                    totalLoanPrepayments += tx.amountGrosz
                    if runningLoanBal == 0 {
                        runningFin = .owned
                        loanPaidOffWeek = monthStartWeek
                        loanPaidOffMonth = monthNum
                    }
                    lTxIdx += 1
                }

                // 2. Paired atomic car market transactions on Month Day 1 (identical per activeFinancing).
                while cPairIdx < txPairCount && cTx[cPairIdx * 2].month == monthNum {
                    let first = cTx[cPairIdx * 2]
                    let buy = cTx[cPairIdx * 2 + 1]
                    let expectedTxId = cPairIdx + 1
                    guard first.transactionId == expectedTxId, buy.transactionId == expectedTxId,
                          first.sequence == cPairIdx * 2 + 1, buy.sequence == cPairIdx * 2 + 2,
                          buy.kind == .purchase,
                          first.month == monthNum, buy.month == monthNum,
                          first.week == monthStartWeek, buy.week == monthStartWeek,
                          first.day == 0, buy.day == 0,
                          result.completedSchedule[(first.week - 1) * 7] != .service,
                          first.carModel == runningCar,
                          buy.carOdometerTenthsKm == 0
                    else { return nil }

                    let expectedTotalOdo = cumDistBeforeWeek[first.week - 1]
                    let expectedCarOdo = expectedTotalOdo - prevCarStartTotalOdo
                    guard first.totalOdometerTenthsKm == expectedTotalOdo,
                          buy.totalOdometerTenthsKm == expectedTotalOdo,
                          first.carOdometerTenthsKm == expectedCarOdo,
                          expectedCarOdo >= 0,
                          buy.amountGrosz == buy.carModel.catalogPriceGrosz,
                          buy.signedCashFlowGrosz == -buy.amountGrosz,
                          first.cashBeforeTransactionGrosz == runningCash,
                          buy.cashBeforeTransactionGrosz == runningCash
                    else { return nil }

                    switch runningFin {
                    case .rental:
                        guard first.kind == .rentalReturn,
                              first.amountGrosz == 0,
                              first.signedCashFlowGrosz == 0,
                              first.cashAfterEntryGrosz == runningCash
                        else { return nil }
                        let expectedCashAfterBuy = runningCash - buy.amountGrosz
                        guard buy.cashAfterEntryGrosz == expectedCashAfterBuy,
                              expectedCashAfterBuy >= 0
                        else { return nil }
                        runningCash = expectedCashAfterBuy
                        monthBuy += buy.amountGrosz
                        totalBuyExp += buy.amountGrosz
                        runningFin = .owned
                        runningCar = buy.carModel

                    case .owned:
                        guard first.kind == .sale,
                              buy.carModel.tierRank > first.carModel.tierRank
                        else { return nil }
                        let expectedSaleAmount = first.carModel.resaleValueGrosz(atOdometerTenthsKm: expectedCarOdo)
                        let expectedCashAfterSale = runningCash + expectedSaleAmount
                        let expectedCashAfterBuy = expectedCashAfterSale - buy.amountGrosz
                        guard first.amountGrosz == expectedSaleAmount,
                              first.signedCashFlowGrosz == expectedSaleAmount,
                              first.cashAfterEntryGrosz == expectedCashAfterSale,
                              buy.cashAfterEntryGrosz == expectedCashAfterBuy,
                              expectedCashAfterBuy >= 0
                        else { return nil }
                        runningCash = expectedCashAfterBuy
                        monthSale += expectedSaleAmount
                        monthBuy += buy.amountGrosz
                        totalSaleRev += expectedSaleAmount
                        totalBuyExp += buy.amountGrosz
                        runningCar = buy.carModel

                    case .loan:
                        return nil
                    }

                    prevCarStartTotalOdo = expectedTotalOdo
                    carStartTotalOdos.append(expectedTotalOdo)
                    carFinancings.append(runningFin)
                    cPairIdx += 1
                }

                // 3. Validate month and all weeks in month against runningCar, runningFin, and capped installment.
                let monthCar = runningCar
                let monthFin = runningFin
                guard mCars[mIndex] == monthCar, mFin[mIndex] == monthFin else { return nil }
                let monthInstallmentCap = (monthFin == .loan) ? min(runningLoanBal, Vehicle.installmentGrosz) : 0

                let month = months[mIndex]
                let monthWeeks = result.weeks[start..<(start + length)]
                guard let mIns = month.insuranceGrosz, let mTax = month.taxGrosz,
                      let mSvc = month.serviceGrosz, let mSvcDays = month.serviceDays,
                      let mSvcRecs = month.serviceRecords, let mLiving = month.living,
                      let mSale = month.carSaleRevenueGrosz, let mBuy = month.carPurchaseExpenseGrosz,
                      let mLoanPrepay = month.loanPrepaymentGrosz, let mEndLoanBal = month.endLoanBalanceGrosz,
                      month.carModel == monthCar, month.financing == monthFin,
                      mIns == monthFin.monthlyInsuranceGrosz(for: monthCar),
                      mSale == monthSale, mBuy == monthBuy, mLoanPrepay == monthLoanPrepay,
                      mSvcDays == mSvcRecs.count,
                      mSvc == mSvcRecs.reduce(0, { $0 + $1.costGrosz }),
                      month == Summary(parts: Array(monthWeeks))
                else { return nil }

                // Regular installment reduces monthly tax base (0.33 parity); capital trades & voluntary prepayments do NOT.
                let expectedTax = Rules.incomeTax(base: month.netGrosz - (month.vehicleCostGrosz ?? 0) - mIns - mSvc)
                guard mTax == expectedTax,
                      mLiving.disposableBalanceGrosz == month.netGrosz - (month.vehicleCostGrosz ?? 0) - mIns - mSvc - mTax - mLiving.totalLivingCostsGrosz + mSale - mBuy - mLoanPrepay
                else { return nil }

                for (offset, w) in monthWeeks.enumerated() {
                    let weekNumber = start + offset + 1
                    let weekSched = result.completedSchedule[((weekNumber - 1) * 7)..<(weekNumber * 7)]
                    let weekWorked = weekSched.filter { $0.shift != nil }.count
                    guard weekWorked <= 5 else { return nil }
                    let expectedWeekCar = monthFin.cost(days: 7, shifts: weekWorked, period: length * 7, offset: offset * 7, monthlyInstallmentGrosz: monthInstallmentCap)
                    let expectedWeekIns = monthFin.insuranceCost(for: monthCar, days: 7, period: length * 7, offset: offset * 7)
                    let expectedWSale = (offset == 0) ? monthSale : 0
                    let expectedWBuy = (offset == 0) ? monthBuy : 0
                    let expectedWLoanPrepay = (offset == 0) ? monthLoanPrepay : 0
                    if monthFin == .loan {
                        runningLoanBal -= expectedWeekCar
                        guard runningLoanBal >= 0 else { return nil }
                        totalLoanInstallments += expectedWeekCar
                    }
                    guard let wCar = w.vehicleCostGrosz, wCar == expectedWeekCar,
                          let wIns = w.insuranceGrosz, wIns == expectedWeekIns,
                          let wTax = w.taxGrosz,
                          let wSvc = w.serviceGrosz, let wSvcDays = w.serviceDays,
                          let wSvcRecs = w.serviceRecords, let wLiving = w.living,
                          let wSale = w.carSaleRevenueGrosz, let wBuy = w.carPurchaseExpenseGrosz,
                          let wLoanPrepay = w.loanPrepaymentGrosz, let wEndLoanBal = w.endLoanBalanceGrosz,
                          w.carModel == monthCar, w.financing == monthFin,
                          wSale == expectedWSale, wBuy == expectedWBuy,
                          wLoanPrepay == expectedWLoanPrepay, wEndLoanBal == runningLoanBal,
                          wSvcDays == wSvcRecs.count,
                          wSvc == wSvcRecs.reduce(0, { $0 + $1.costGrosz }),
                          wSvcRecs.allSatisfy({ $0.week == weekNumber })
                    else { return nil }
                    let expectedWeekTax = (offset == length - 1) ? expectedTax : 0
                    guard wTax == expectedWeekTax,
                          wLiving.disposableBalanceGrosz == w.netGrosz - wCar - wIns - wSvc - wTax - wLiving.totalLivingCostsGrosz + wSale - wBuy - wLoanPrepay
                    else { return nil }
                }
                guard mEndLoanBal == runningLoanBal else { return nil }

                if monthFin == .loan && runningLoanBal == 0 {
                    runningFin = .owned
                    loanPaidOffWeek = start + length
                    loanPaidOffMonth = monthNum
                }
                start += length
            }

            // All transactions must have been consumed in strict chronological order.
            guard lTxIdx == lTx.count, cPairIdx == txPairCount,
                  runningCar == activeCar, runningFin == finalFinancing,
                  runningLoanBal == finalLoanBal, yearEndLoanBal == finalLoanBal,
                  totalLoanInstallments == loanInstPaid,
                  totalLoanPrepayments == loanPrepayPaid,
                  yearLoanPrepay == loanPrepayPaid,
                  startLoan - loanInstPaid - loanPrepayPaid == finalLoanBal,
                  activeOdo == odometer - prevCarStartTotalOdo
            else { return nil }

            let expectedCarMarketVal = (runningFin != .rental)
                ? activeCar.resaleValueGrosz(atOdometerTenthsKm: activeOdo)
                : 0
            let expectedOwnedVal = (runningFin == .owned) ? expectedCarMarketVal : 0
            let expectedNetCarVal = (runningFin != .rental) ? expectedCarMarketVal - finalLoanBal : 0
            guard carMarketVal == expectedCarMarketVal,
                  ownedVal == expectedOwnedVal,
                  netCarVal == expectedNetCarVal
            else { return nil }

            var carServiceCounts = Array(repeating: 0, count: cHistory.count)
            var carServiceCosts = Array(repeating: 0, count: cHistory.count)
            func carHistoryIndex034(forWeek w: Int) -> Int {
                var idx = 0
                for i in 1..<cHistory.count where cHistory[i].startWeek <= w { idx = i }
                return idx
            }

            var prevDayIdx = -1
            var prevActiveOdoByCar = Array(repeating: 0, count: cHistory.count)
            var recordDays = Set<Int>()
            for rec in records {
                guard (1...52).contains(rec.week), (0...6).contains(rec.day) else { return nil }
                let idx = (rec.week - 1) * 7 + rec.day
                guard idx > prevDayIdx, idx > 0 else { return nil }
                let recMonthIdx = GameCalendar.monthsByWeek[rec.week - 1]
                let expectedCar = mCars[recMonthIdx]
                let expectedFin = mFin[recMonthIdx]
                let hIdx = carHistoryIndex034(forWeek: rec.week)
                guard let recCar = rec.carModel, recCar == expectedCar,
                      let recActiveOdo = rec.activeCarOdometerTenthsKm,
                      rec.costGrosz == expectedFin.serviceCostGrosz(for: expectedCar),
                      rec.distanceSincePreviousServiceTenthsKm >= Rules.serviceIntervalTenthsKm,
                      recActiveOdo == prevActiveOdoByCar[hIdx] + rec.distanceSincePreviousServiceTenthsKm,
                      rec.odometerTenthsKm == carStartTotalOdos[hIdx] + recActiveOdo,
                      result.completedSchedule[idx] == .service,
                      result.completedSchedule[idx - 1].shift != nil
                else { return nil }
                recordDays.insert(idx)
                prevDayIdx = idx
                prevActiveOdoByCar[hIdx] = recActiveOdo
                carServiceCounts[hIdx] += 1
                carServiceCosts[hIdx] += rec.costGrosz
            }
            guard activeOdo == prevActiveOdoByCar[cHistory.count - 1] + sinceService else { return nil }
            if pending {
                guard result.completedSchedule[GameCalendar.days - 1].shift != nil else { return nil }
            }
            let scheduledServiceDays = Set(result.completedSchedule.enumerated().compactMap { $0.element == .service ? $0.offset : nil })
            guard scheduledServiceDays == recordDays else { return nil }

            var totalHistoryOdo = 0
            for idx in 0..<cHistory.count {
                let h = cHistory[idx]
                guard h.index == idx + 1,
                      h.tariff == h.carModel.tariff,
                      h.farePercent == h.carModel.farePercent,
                      h.financing == carFinancings[idx],
                      h.serviceCount == carServiceCounts[idx],
                      h.serviceCostGrosz == carServiceCosts[idx]
                else { return nil }
                if idx == 0 {
                    guard h.acquisitionKind == .starting,
                          h.carModel == level.startingCar,
                          h.startWeek == 1, h.startMonth == 1,
                          h.purchasePriceGrosz == nil, h.purchaseTransactionId == nil,
                          h.loanPaidOffAtWeek == loanPaidOffWeek,
                          h.loanPaidOffAtMonth == loanPaidOffMonth
                    else { return nil }
                } else {
                    let buy = cTx[(idx - 1) * 2 + 1]
                    guard h.acquisitionKind == .cashPurchase,
                          h.financing == .owned,
                          h.carModel == buy.carModel,
                          h.startWeek == buy.week, h.startMonth == buy.month,
                          h.purchasePriceGrosz == buy.amountGrosz,
                          h.purchaseTransactionId == buy.transactionId,
                          h.loanPaidOffAtWeek == nil, h.loanPaidOffAtMonth == nil
                    else { return nil }
                }
                if idx < cHistory.count - 1 {
                    let first = cTx[idx * 2]
                    if first.kind == .rentalReturn {
                        guard h.carModel == first.carModel,
                              h.soldAtWeek == nil, h.soldAtMonth == nil,
                              h.salePriceGrosz == nil, h.saleTransactionId == nil,
                              h.returnedAtWeek == first.week, h.returnedAtMonth == first.month,
                              h.returnTransactionId == first.transactionId,
                              h.odometerTenthsKm == first.carOdometerTenthsKm,
                              h.odometerTenthsKm - prevActiveOdoByCar[idx] < Rules.serviceIntervalTenthsKm
                        else { return nil }
                    } else {
                        guard h.carModel == first.carModel,
                              h.soldAtWeek == first.week, h.soldAtMonth == first.month,
                              h.salePriceGrosz == first.amountGrosz,
                              h.saleTransactionId == first.transactionId,
                              h.returnedAtWeek == nil, h.returnedAtMonth == nil,
                              h.returnTransactionId == nil,
                              h.odometerTenthsKm == first.carOdometerTenthsKm,
                              h.odometerTenthsKm - prevActiveOdoByCar[idx] < Rules.serviceIntervalTenthsKm
                        else { return nil }
                    }
                } else {
                    guard h.carModel == activeCar,
                          h.soldAtWeek == nil, h.soldAtMonth == nil,
                          h.salePriceGrosz == nil, h.saleTransactionId == nil,
                          h.returnedAtWeek == nil, h.returnedAtMonth == nil,
                          h.returnTransactionId == nil,
                          h.odometerTenthsKm == activeOdo
                    else { return nil }
                }
                totalHistoryOdo += h.odometerTenthsKm
            }
            guard totalHistoryOdo == odometer else { return nil }

            let expectedYearIns = zip(mFin, mCars).reduce(0) { $0 + $1.0.monthlyInsuranceGrosz(for: $1.1) }
            guard yearSaleRev == totalSaleRev, yearBuyExp == totalBuyExp, yearIns == expectedYearIns,
                  costs.disposableBalanceGrosz == year.netGrosz - (year.vehicleCostGrosz ?? 0) - yearIns - yearSvc - yearTax - costs.totalLivingCostsGrosz + yearSaleRev - yearBuyExp - yearLoanPrepay
            else { return nil }
        }

        id=result.id
        self.level=level
        board=resolvedBoard
        self.date=date
        balance=costs.disposableBalanceGrosz
        ownedCarValueGrosz = (resolvedBoard == .current || resolvedBoard == .v033 || resolvedBoard == .v032 || resolvedBoard == .v031) ? result.ownedCarValueGrosz : nil
        activeCarModel = (resolvedBoard == .current || resolvedBoard == .v033 || resolvedBoard == .v032 || resolvedBoard == .v031) ? result.activeCarModel : nil
        activeFinancing = (resolvedBoard == .current || resolvedBoard == .v033) ? result.activeFinancing : nil
        loanBalanceGrosz = (resolvedBoard == .current) ? result.loanBalanceGrosz : nil
        netCarValueGrosz = (resolvedBoard == .current) ? result.netCarValueGrosz : nil
    }

    static func load(in folder:URL, board:ScoreBoard? = nil) throws -> [Score] {
        let files=try FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil)
        var seen=Set<UUID>()
        var scores=[Score]()
        for file in files.sorted(by:{$0.lastPathComponent<$1.lastPathComponent}) where file.pathExtension=="json" {
            guard let data=try? Data(contentsOf:file),
                  let result=try? JSONDecoder().decode(Result.self,from:data),
                  let score=Score(result),
                  board == nil || score.board == board,
                  seen.insert(score.id).inserted else {continue}
            scores.append(score)
        }
        return scores.sorted {
            $0.balance == $1.balance ? $0.id.uuidString < $1.id.uuidString : $0.balance > $1.balance
        }
    }

    static func top(_ scores:[Score], for level:Vehicle, board:ScoreBoard = .current) -> [Score] {
        Array(scores.filter{$0.level==level && $0.board==board}.prefix(10))
    }
}

// MARK: - Durable Atomic File I/O & Active Game Autosave (v0.35 PREVIEW)

enum AtomicFileIO {
    static func syncDescriptor(_ fd: Int32, fullSync: Bool = true) throws {
        if fullSync && fcntl(fd, F_FULLFSYNC) == 0 { return }
        if fsync(fd) == 0 { return }
        throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
    }

    static func syncDirectory(_ directory: URL) {
        let dirFd = open(directory.path, O_RDONLY)
        guard dirFd >= 0 else { return }
        defer { close(dirFd) }
        _ = fsync(dirFd)
    }

    static func writeDurableTempFile(_ data: Data, in directory: URL, prefix: String, fullSync: Bool = true) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let tmpURL = directory.appendingPathComponent(".\(prefix).tmp.\(UUID().uuidString)")
        let fd = open(tmpURL.path, O_WRONLY | O_CREAT | O_EXCL, S_IRUSR | S_IWUSR)
        guard fd >= 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        var closed = false
        var keepFile = false
        defer {
            if !closed { close(fd) }
            if !keepFile { _ = unlink(tmpURL.path) }
        }
        try data.withUnsafeBytes { rawBuffer in
            guard let base = rawBuffer.baseAddress else { return }
            var written = 0
            while written < rawBuffer.count {
                let n = Darwin.write(fd, base.advanced(by: written), rawBuffer.count - written)
                if n < 0 {
                    if errno == EINTR { continue }
                    throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
                }
                if n == 0 {
                    throw POSIXError(.EIO)
                }
                written += n
            }
        }
        try syncDescriptor(fd, fullSync: fullSync)
        if close(fd) != 0 {
            closed = true
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        closed = true
        keepFile = true
        return tmpURL
    }

    // Atomically publishes a brand-new file without overwriting an existing destination.
    static func writeNewFileAtomically(_ data: Data, to destination: URL) throws {
        let directory = destination.deletingLastPathComponent()
        let tmpURL = try writeDurableTempFile(data, in: directory, prefix: destination.deletingPathExtension().lastPathComponent)
        defer { _ = unlink(tmpURL.path) }
        if link(tmpURL.path, destination.path) == 0 {
            syncDirectory(directory)
            return
        }
        let err = errno
        if err == EEXIST {
            // Existing destination left untouched; caller verifies contents.
            return
        }
        // Fallback for filesystems without hardlink support.
        do {
            try data.write(to: destination, options: .withoutOverwriting)
            syncDirectory(directory)
        } catch CocoaError.fileWriteFileExists {
            return
        }
    }

    static func atomicReplace(_ sourceTempURL: URL, destination: URL, syncDir: Bool = true) throws {
        if rename(sourceTempURL.path, destination.path) != 0 {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        if syncDir {
            syncDirectory(destination.deletingLastPathComponent())
        }
    }

    static func copyFileAtomically(from source: URL, to destination: URL) throws {
        let data = try Data(contentsOf: source)
        let directory = destination.deletingLastPathComponent()
        let tmpURL = try writeDurableTempFile(data, in: directory, prefix: destination.deletingPathExtension().lastPathComponent)
        do {
            try atomicReplace(tmpURL, destination: destination)
        } catch {
            _ = unlink(tmpURL.path)
            throw error
        }
    }

    static func linkBackupAtomically(from source: URL, to destination: URL) throws {
        let directory = destination.deletingLastPathComponent()
        let bakTmp = directory.appendingPathComponent(".\(destination.deletingPathExtension().lastPathComponent).tmp.\(UUID().uuidString)")
        if link(source.path, bakTmp.path) == 0 {
            if rename(bakTmp.path, destination.path) == 0 {
                return
            }
            _ = unlink(bakTmp.path)
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        try copyFileAtomically(from: source, to: destination)
    }
}

enum ActiveGameLoadError: Error, LocalizedError, Equatable {
    case unreadableFile(String)
    case corruptJSON(String)
    case incompatibleSchemaVersion(found: Int, supported: Int)
    case incompatibleAppVersion(found: String, supported: Set<String>)
    case incompleteData(String)
    case completedGameNotActive
    case invalidState(String)
    case missingPrimaryWithBackup
    case missingPrimaryWithCorruptBackup(String)
    case cleanupFailedAfterCompletion(String)

    var errorDescription: String? {
        switch self {
        case .unreadableFile(let detail):
            return "Could not read active save file: \(detail)"
        case .corruptJSON(let detail):
            return "Active save file is corrupted or truncated JSON: \(detail)"
        case .incompatibleSchemaVersion(let found, let supported):
            return "Incompatible active save schema version \(found) (supported: \(supported))."
        case .incompatibleAppVersion(let found, let supported):
            let list = supported.sorted().joined(separator: ", ")
            return "Incompatible active save version '\(found)' (supported: \(list))."
        case .incompleteData(let detail):
            return "Active save file is incomplete: \(detail)"
        case .completedGameNotActive:
            return "Saved state represents a completed year and cannot be loaded as an active game."
        case .invalidState(let reason):
            return "Active save failed integrity validation: \(reason)"
        case .missingPrimaryWithBackup:
            return "Primary active save file is missing, while a valid backup save exists. Restore the backup or explicitly confirm a new game."
        case .missingPrimaryWithCorruptBackup(let detail):
            return "Primary active save file is missing and the backup save could not be loaded: \(detail)"
        case .cleanupFailedAfterCompletion(let detail):
            return "Completed year is already saved in results, but stale active save files could not be removed: \(detail)"
        }
    }
}

struct GameSnapshot: Codable, Equatable {
    let id: UUID
    let annual: Bool
    let vehicle: Vehicle
    let activeFinancing: VehicleFinancing
    let activeCar: CarModel
    let startingLoanPrincipalGrosz: Int
    let monthlyCars: [CarModel]
    let monthlyFinancing: [VehicleFinancing]
    let monthlyLoanInstallmentCapGrosz: [Int]
    let carTransactions: [CarTransaction]
    let loanTransactions: [LoanTransaction]
    let carHistory: [CarHistoryEntry]
    let odometerTenthsKm: Int
    let activeCarOdometerTenthsKm: Int
    let distanceSinceServiceTenthsKm: Int
    let servicePending: Bool
    let serviceRecords: [ServiceRecord]
    let plan: [Choice]
    let completed: [Choice]
    let housingHistory: [Tier]
    let lifestyles: [Lifestyle]
    let forecast: [Weather]
    let weeks: [Summary]
    let traces: [ShiftTrace]
    let fatigue: Double
    let rating: Double
    let startEnergy: Double
    let worked: Int
    let off: Int
    let serviced: Int
    let elapsed: Int
    let idle: Int
    let energy: Double
    let activeShift: Choice?
    let offers: [Ride]
    let log: [Entry]
    let seed: String
    let demand: Demand
    let season: Season

    init(_ game: Game) {
        self.id = game.id
        self.annual = game.annual
        self.vehicle = game.vehicle
        self.activeFinancing = game.activeFinancing
        self.activeCar = game.activeCar
        self.startingLoanPrincipalGrosz = game.startingLoanPrincipalGrosz
        self.monthlyCars = game.monthlyCars
        self.monthlyFinancing = game.monthlyFinancing
        self.monthlyLoanInstallmentCapGrosz = game.monthlyLoanInstallmentCapGrosz
        self.carTransactions = game.carTransactions
        self.loanTransactions = game.loanTransactions
        self.carHistory = game.carHistory
        self.odometerTenthsKm = game.odometerTenthsKm
        self.activeCarOdometerTenthsKm = game.activeCarOdometerTenthsKm
        self.distanceSinceServiceTenthsKm = game.distanceSinceServiceTenthsKm
        self.servicePending = game.servicePending
        self.serviceRecords = game.serviceRecords
        self.plan = game.plan
        self.completed = game.completed
        self.housingHistory = game.housingHistory
        self.lifestyles = game.lifestyles
        self.forecast = game.forecast
        self.weeks = game.weeks
        self.traces = game.traces
        self.fatigue = game.fatigue
        self.rating = game.rating
        self.startEnergy = game.shiftStartEnergy
        self.worked = game.worked
        self.off = game.off
        self.serviced = game.serviced
        self.elapsed = game.elapsed
        self.idle = game.idle
        self.energy = game.energy
        if let s = game.shift {
            self.activeShift = (s == .morning) ? .morning : .evening
        } else {
            self.activeShift = nil
        }
        self.offers = game.offers
        self.log = game.log
        self.seed = String(game.seed)
        self.demand = game.demand
        self.season = game.season
    }
}

struct ActiveGameSave: Codable, Equatable {
    static let currentSchemaVersion = 1
    static let currentAppVersion = "0.38"
    static let supportedAppVersions: Set<String> = ["0.35", "0.36", "0.37", "0.38"]

    let schemaVersion: Int
    let appVersion: String
    let savedAt: Date
    let game: GameSnapshot

    init(game: Game, savedAt: Date = Date()) {
        self.schemaVersion = Self.currentSchemaVersion
        self.appVersion = Self.currentAppVersion
        self.savedAt = savedAt
        self.game = GameSnapshot(game)
    }

    static func decodeAndValidate(from data: Data) throws -> (ActiveGameSave, Game) {
        let save: ActiveGameSave
        do {
            save = try JSONDecoder().decode(ActiveGameSave.self, from: data)
        } catch let decodeError {
            // Diagnose corrupt JSON vs incompatible schema/app version vs incomplete fields on the error path.
            let rawObj: Any
            do {
                rawObj = try JSONSerialization.jsonObject(with: data)
            } catch {
                throw ActiveGameLoadError.corruptJSON(error.localizedDescription)
            }
            guard let dict = rawObj as? [String: Any] else {
                throw ActiveGameLoadError.corruptJSON("Top-level JSON value must be an object.")
            }
            guard let rawSchema = dict["schemaVersion"] else {
                throw ActiveGameLoadError.incompleteData("Missing schemaVersion.")
            }
            guard let schemaNum = rawSchema as? NSNumber, CFGetTypeID(schemaNum) != CFBooleanGetTypeID(),
                  schemaNum.doubleValue == Double(schemaNum.intValue) else {
                throw ActiveGameLoadError.incompleteData("Invalid schemaVersion type.")
            }
            let foundSchema = schemaNum.intValue
            guard foundSchema == Self.currentSchemaVersion else {
                throw ActiveGameLoadError.incompatibleSchemaVersion(found: foundSchema, supported: Self.currentSchemaVersion)
            }
            guard let foundApp = dict["appVersion"] as? String, !foundApp.isEmpty else {
                throw ActiveGameLoadError.incompleteData("Missing appVersion.")
            }
            guard Self.supportedAppVersions.contains(foundApp) else {
                throw ActiveGameLoadError.incompatibleAppVersion(found: foundApp, supported: Self.supportedAppVersions)
            }
            if let err = decodeError as? DecodingError {
                switch err {
                case .keyNotFound(let key, _):
                    throw ActiveGameLoadError.incompleteData("Missing field '\(key.stringValue)'.")
                case .valueNotFound(_, let ctx):
                    throw ActiveGameLoadError.incompleteData(ctx.debugDescription)
                case .typeMismatch(_, let ctx), .dataCorrupted(let ctx):
                    throw ActiveGameLoadError.corruptJSON(ctx.debugDescription)
                @unknown default:
                    throw ActiveGameLoadError.corruptJSON(err.localizedDescription)
                }
            }
            throw ActiveGameLoadError.corruptJSON(decodeError.localizedDescription)
        }

        let validated = try save.validatedGame()
        return (save, validated)
    }

    func validatedGame() throws -> Game {
        guard schemaVersion == Self.currentSchemaVersion else {
            throw ActiveGameLoadError.incompatibleSchemaVersion(found: schemaVersion, supported: Self.currentSchemaVersion)
        }
        guard Self.supportedAppVersions.contains(appVersion) else {
            throw ActiveGameLoadError.incompatibleAppVersion(found: appVersion, supported: Self.supportedAppVersions)
        }

        let g = game
        func fail(_ reason: String) throws -> Never {
            throw ActiveGameLoadError.invalidState(reason)
        }

        // 1. Annual active game structure & non-completion check.
        guard g.annual else { try fail("Active save must be an annual game.") }
        guard g.season.monthNumber == 1, g.season.days.count == GameCalendar.days else {
            try fail("Season calendar length or starting month is invalid.")
        }
        guard g.forecast.count == GameCalendar.days else {
            try fail("Forecast length must be \(GameCalendar.days).")
        }
        guard g.demand.days.count == GameCalendar.days, g.demand.surgeEnabled else {
            try fail("Demand schedule length or surge flag is invalid.")
        }
        guard g.lifestyles.count == 52, g.housingHistory.count == 12 else {
            try fail("Lifestyle or housing history length is invalid.")
        }
        guard g.monthlyCars.count == 12, g.monthlyFinancing.count == 12, g.monthlyLoanInstallmentCapGrosz.count == 12 else {
            try fail("Monthly vehicle/financing/loan arrays must have 12 entries.")
        }
        guard g.weeks.count <= 52 else {
            try fail("Closed weeks count exceeds 52.")
        }
        if g.weeks.count == 52 {
            throw ActiveGameLoadError.completedGameNotActive
        }

        // Validate daily weather & demand ranges.
        for i in 0..<GameCalendar.days {
            let cond = g.season.days[i]
            switch cond.weather {
            case .dry:
                guard cond.farePercent == 100 else { try fail("Invalid dry farePercent at day \(i).") }
            case .rain:
                guard (105...115).contains(cond.farePercent) else { try fail("Invalid rain farePercent at day \(i).") }
            case .snow:
                guard (115...130).contains(cond.farePercent) else { try fail("Invalid snow farePercent at day \(i).") }
            }
            guard Demand.ranges[i % 7].contains(g.demand.days[i]) else {
                try fail("Demand value out of range at day \(i).")
            }
        }

        // 2. Strict 64-bit RNG seed parsing (exact ASCII decimal, no precision loss).
        guard !g.seed.isEmpty, g.seed.allSatisfy({ $0.isASCII && $0.isNumber }),
              let parsedSeed = UInt64(g.seed), String(parsedSeed) == g.seed else {
            try fail("Invalid RNG seed representation.")
        }

        // 3. Calendar day, week, plan & completed consistency.
        guard g.plan.count == 7 else { try fail("Weekly plan must contain 7 days.") }
        guard g.worked >= 0, g.worked <= 5, g.off >= 0, g.serviced >= 0 else {
            try fail("Day counters out of range.")
        }
        let currentDay = g.worked + g.off + g.serviced
        guard (0...6).contains(currentDay) else {
            try fail("Current day index \(currentDay) out of range 0...6.")
        }
        let currentWeek = g.weeks.count + 1
        let expectedCompletedCount = g.weeks.count * 7 + currentDay
        guard g.completed.count == expectedCompletedCount, g.completed.count < GameCalendar.days else {
            try fail("Completed schedule length \(g.completed.count) does not match calendar position \(expectedCompletedCount).")
        }
        let weekOffset = g.weeks.count * 7
        var cwWorked = 0, cwOff = 0, cwServiced = 0
        for d in 0..<currentDay {
            let c = g.completed[weekOffset + d]
            guard g.plan[d] == c else {
                try fail("Current week plan[\(d)] disagrees with completed schedule.")
            }
            switch c {
            case .morning, .evening: cwWorked += 1
            case .off: cwOff += 1
            case .service: cwServiced += 1
            }
        }
        guard cwWorked == g.worked, cwOff == g.off, cwServiced == g.serviced else {
            try fail("Current week day counters do not match completed days.")
        }
        guard g.plan.filter({ $0.shift != nil }).count <= 5 else {
            try fail("Weekly plan exceeds 5 shifts.")
        }

        // 4. Scalar bounds (energy, fatigue, rating, elapsed, idle, odometers).
        guard g.energy.isFinite, (0.0...100.0).contains(g.energy),
              g.startEnergy.isFinite, (0.0...100.0).contains(g.startEnergy),
              g.fatigue.isFinite, (0.0...100.0).contains(g.fatigue),
              g.rating.isFinite, (Rules.minRating...Rules.maxAchievableRating).contains(g.rating) else {
            try fail("Energy, fatigue, or rating value is non-finite or out of range.")
        }
        guard g.elapsed >= 0, g.elapsed <= Rules.limit, g.idle >= 0 else {
            try fail("Elapsed or idle minutes out of range.")
        }
        guard g.odometerTenthsKm >= 0, g.activeCarOdometerTenthsKm >= 0,
              g.distanceSinceServiceTenthsKm >= 0,
              g.activeCarOdometerTenthsKm <= g.odometerTenthsKm,
              g.distanceSinceServiceTenthsKm <= g.activeCarOdometerTenthsKm else {
            try fail("Odometer or service distance counters are inconsistent.")
        }
        guard g.servicePending == Rules.isServiceDue(distanceTenthsKm: g.distanceSinceServiceTenthsKm) else {
            try fail("servicePending flag disagrees with distanceSinceServiceTenthsKm.")
        }
        guard g.startingLoanPrincipalGrosz == g.vehicle.startingLoanPrincipalGrosz else {
            try fail("startingLoanPrincipalGrosz disagrees with starting vehicle.")
        }

        // 5. Active shift, offers, and Service Day placement in plan.
        let resolvedShift: Shift?
        if let activeShiftChoice = g.activeShift {
            guard activeShiftChoice == .morning || activeShiftChoice == .evening,
                  let s = activeShiftChoice.shift else {
                try fail("activeShift must be Morning, Evening, or nil.")
            }
            guard g.plan[currentDay] == activeShiftChoice else {
                try fail("activeShift disagrees with plan[day].")
            }
            guard g.worked < 5 else {
                try fail("Cannot have an active shift when 5 shifts are already completed.")
            }
            guard g.energy > 0, g.startEnergy > 0 else {
                try fail("Active shift requires positive energy and startEnergy.")
            }
            let shiftLimit = s.availableMinutes(energy: g.startEnergy)
            guard g.elapsed <= shiftLimit else {
                try fail("Active shift elapsed minutes exceed shiftLimit.")
            }
            let expectedEnergy = max(0, g.startEnergy - s.fatigue * Double(g.elapsed) / Double(Rules.limit))
            guard abs(g.energy - expectedEnergy) <= 1e-9 else {
                try fail("Active shift energy disagrees with startEnergy and elapsed minutes.")
            }
            guard g.offers.count == 3 else {
                try fail("Active shift must hold exactly 3 offers.")
            }
            let todayCond = g.season.days[expectedCompletedCount]
            let todaySurge = g.demand.surge(on: expectedCompletedCount)
            let expectedFarePct = s.farePercent(day: currentDay)
            var hasDrivable = false
            for offer in g.offers {
                guard offer.minutes > 0, offer.wait >= 1, offer.tenths > 0,
                      offer.farePercent == expectedFarePct,
                      offer.conditions == todayCond,
                      offer.vehicle == g.vehicle,
                      offer.carModel == g.activeCar,
                      offer.surgePercent == todaySurge else {
                    try fail("Active offer metadata does not match active shift/day/car conditions.")
                }
                let end = g.elapsed + offer.time
                if end <= Rules.limit && Double(end) * s.fatigue <= g.startEnergy * Double(Rules.limit) {
                    hasDrivable = true
                }
            }
            guard hasDrivable else {
                try fail("Active shift has no drivable offer remaining.")
            }
            if g.servicePending && currentDay + 1 < 7 {
                guard g.plan[currentDay + 1] == .service else {
                    try fail("Pending service must be scheduled on tomorrow's plan slot.")
                }
                for d in (currentDay + 2)..<7 {
                    guard g.plan[d] != .service else { try fail("Unexpected duplicate Service Day in plan.") }
                }
            } else {
                for d in (currentDay + 1)..<7 {
                    guard g.plan[d] != .service else { try fail("Unexpected Service Day in future plan.") }
                }
            }
            resolvedShift = s
        } else {
            guard g.offers.isEmpty else {
                try fail("Offers must be empty when no shift is active.")
            }
            guard g.elapsed == 0 else {
                try fail("Elapsed minutes must be 0 when no shift is active.")
            }
            if g.servicePending {
                guard g.plan[currentDay] == .service else {
                    try fail("Pending service must be scheduled for today when no shift is active.")
                }
            } else {
                guard g.plan[currentDay] != .service else {
                    try fail("Service Day scheduled today while servicePending is false.")
                }
            }
            for d in (currentDay + 1)..<7 {
                guard g.plan[d] != .service else {
                    try fail("Unexpected future Service Day in plan.")
                }
            }
            resolvedShift = nil
        }

        // 6. Validate ride log chronology, IDs, odometer sum, and active-shift ride match.
        var logByDay = [Int: [Entry]]()
        var totalLogTenths = 0
        var prevDayKey = -1
        var prevEndInDay = 0
        for (idx, entry) in g.log.enumerated() {
            guard entry.id == idx + 1 else { try fail("Ride log entry IDs must be strictly sequential 1...N.") }
            guard (1...currentWeek).contains(entry.week), (0...6).contains(entry.day) else {
                try fail("Ride log entry calendar coordinate out of range.")
            }
            let dayKey = (entry.week - 1) * 7 + entry.day
            if dayKey > expectedCompletedCount {
                try fail("Ride log contains entry in a future day.")
            }
            if dayKey == expectedCompletedCount && resolvedShift == nil {
                try fail("Ride log contains entry for current day while no shift is active.")
            }
            guard dayKey >= prevDayKey else { try fail("Ride log entries are not chronological.") }
            if dayKey == prevDayKey {
                guard entry.end >= prevEndInDay else { try fail("Ride log end times within a shift are not monotonic.") }
            }
            guard entry.ride.minutes > 0, entry.ride.wait >= 1, entry.ride.tenths > 0,
                  entry.ride.vehicle == g.vehicle,
                  entry.ride.conditions == g.season.days[dayKey],
                  entry.ride.surgePercent == g.demand.surge(on: dayKey) else {
                try fail("Ride log entry ride metadata is inconsistent with calendar/vehicle.")
            }
            prevDayKey = dayKey
            prevEndInDay = entry.end
            totalLogTenths += entry.ride.tenths
            logByDay[dayKey, default: []].append(entry)
        }
        guard totalLogTenths == g.odometerTenthsKm else {
            try fail("Career odometer disagrees with sum of ride log distances.")
        }
        if let s = resolvedShift {
            let todayEntries = logByDay[expectedCompletedCount] ?? []
            let todayRideMinutes = todayEntries.reduce(0) { $0 + $1.ride.time }
            guard todayRideMinutes == g.elapsed else {
                try fail("Active shift elapsed minutes disagree with today's completed rides.")
            }
            var runningClock = s.start * 60
            for e in todayEntries {
                runningClock += e.ride.time
                guard e.end == runningClock else {
                    try fail("Active shift ride end clock timestamp is inconsistent.")
                }
            }
        }

        // 7. Replay completed days: traces, energy, fatigue, rating, and idle minutes.
        var traceByDay = [Int: ShiftTrace]()
        var prevTraceDay = -1
        for trace in g.traces {
            guard (1...currentWeek).contains(trace.week), (0...6).contains(trace.day),
                  trace.shift.shift != nil else {
                try fail("Shift trace coordinate or shift type is invalid.")
            }
            let dayKey = (trace.week - 1) * 7 + trace.day
            guard dayKey > prevTraceDay, dayKey < expectedCompletedCount else {
                try fail("Shift traces are out of order or extend past completed days.")
            }
            guard g.completed[dayKey] == trace.shift else {
                try fail("Shift trace disagrees with completed schedule.")
            }
            prevTraceDay = dayKey
            traceByDay[dayKey] = trace
        }
        let completedWorkedCount = g.completed.filter { $0.shift != nil }.count
        guard g.traces.count == completedWorkedCount else {
            try fail("Shift trace count disagrees with worked days in completed schedule.")
        }

        var runningEnergy = 100.0
        var runningFatigue = 0.0
        var runningRating = Rules.initialRating
        var expectedIdle = 0
        var weekEndEnergy = [Double]()
        var weekEndFatigue = [Double]()
        var weekEndRating = [Double]()

        for dayKey in 0..<expectedCompletedCount {
            let wIdx = dayKey / 7
            let mIdx = GameCalendar.monthsByWeek[wIdx]
            let choice = g.completed[dayKey]
            let dayEntries = logByDay[dayKey] ?? []
            switch choice {
            case .off, .service:
                guard dayEntries.isEmpty, traceByDay[dayKey] == nil else {
                    try fail("Non-working day \(dayKey) cannot have rides or shift trace.")
                }
                runningEnergy = 100.0
                runningFatigue = max(0, runningFatigue - 10 * g.lifestyles[wIdx].entertainment.entertainmentPlan.relief)
            case .morning, .evening:
                guard let trace = traceByDay[dayKey], let s = choice.shift else {
                    try fail("Missing shift trace for worked day \(dayKey).")
                }
                guard trace.rides == dayEntries.count else {
                    try fail("Shift trace ride count disagrees with ride log at day \(dayKey).")
                }
                guard trace.startEnergy.isFinite, trace.endEnergy.isFinite, trace.energyAfterSleep.isFinite,
                      trace.startFatigue.isFinite, trace.fatigueBeforeSleep.isFinite, trace.fatigueAfterSleep.isFinite else {
                    try fail("Non-finite energy/fatigue value in shift trace at day \(dayKey).")
                }
                guard abs(trace.startEnergy - runningEnergy) <= 1e-9,
                      abs(trace.startFatigue - runningFatigue) <= 1e-9 else {
                    try fail("Shift trace start energy/fatigue disagrees with replayed state at day \(dayKey).")
                }
                let expectedMinutes = s.availableMinutes(energy: trace.startEnergy)
                guard trace.minutes == expectedMinutes else {
                    try fail("Shift trace minutes disagree with availableMinutes at day \(dayKey).")
                }
                let rideTimeSum = dayEntries.reduce(0) { $0 + $1.ride.time }
                guard rideTimeSum <= trace.minutes else {
                    try fail("Shift rides exceed trace minutes at day \(dayKey).")
                }
                expectedIdle += (trace.minutes - rideTimeSum)
                let expectedEndE = max(0, trace.startEnergy - s.fatigue * Double(trace.minutes) / Double(Rules.limit))
                let expectedBeforeSleep = Rules.beforeSleep(fatigue: trace.startFatigue, spent: trace.startEnergy - expectedEndE)
                let expectedAfterFatigue = max(0, expectedBeforeSleep - Rules.nightRelief(expectedEndE, entertainment: g.lifestyles[wIdx].entertainment, housing: g.housingHistory[mIdx]))
                let expectedAfterEnergy = min(100, expectedEndE + Rules.sleepRecovery(expectedBeforeSleep, food: g.lifestyles[wIdx].food, housing: g.housingHistory[mIdx]))
                let expectedReason: ShiftTrace.Reason = expectedEndE == 0 ? .exhausted : .limit
                guard abs(trace.endEnergy - expectedEndE) <= 1e-9,
                      abs(trace.fatigueBeforeSleep - expectedBeforeSleep) <= 1e-9,
                      abs(trace.fatigueAfterSleep - expectedAfterFatigue) <= 1e-9,
                      abs(trace.energyAfterSleep - expectedAfterEnergy) <= 1e-9,
                      trace.reason == expectedReason else {
                    try fail("Shift trace recovery or exhaustion disagrees with rules at day \(dayKey).")
                }
                guard let rBefore = trace.ratingBefore, rBefore.isFinite,
                      let rAfter = trace.ratingAfter, rAfter.isFinite,
                      abs(rBefore - runningRating) <= 1e-12 else {
                    try fail("Shift trace ratingBefore disagrees with replayed rating at day \(dayKey).")
                }
                if trace.rides > 0 {
                    let expectedQ = Rules.shiftQuality(fatigueBeforeSleep: trace.fatigueBeforeSleep)
                    let expectedAfterR = Rules.nextRating(current: runningRating, fatigueBeforeSleep: trace.fatigueBeforeSleep, completedRides: trace.rides)
                    guard let q = trace.shiftQuality, q.isFinite,
                          abs(q - expectedQ) <= 1e-12,
                          abs(rAfter - expectedAfterR) <= 1e-12 else {
                        try fail("Shift trace rating update disagrees with rules at day \(dayKey).")
                    }
                    runningRating = expectedAfterR
                } else {
                    guard trace.shiftQuality == nil, abs(rAfter - runningRating) <= 1e-12 else {
                        try fail("Zero-ride shift trace must not alter rating at day \(dayKey).")
                    }
                }
                runningEnergy = trace.energyAfterSleep
                runningFatigue = trace.fatigueAfterSleep
            }
            if dayKey % 7 == 6 {
                weekEndEnergy.append(runningEnergy)
                weekEndFatigue.append(runningFatigue)
                weekEndRating.append(runningRating)
            }
        }
        guard g.idle == expectedIdle else {
            try fail("Idle minutes counter disagrees with shift traces.")
        }
        guard abs(g.rating - runningRating) <= 1e-12,
              abs(g.fatigue - runningFatigue) <= 1e-9 else {
            try fail("Current rating or fatigue disagrees with replayed shift history.")
        }
        if resolvedShift != nil {
            guard abs(g.startEnergy - runningEnergy) <= 1e-9 else {
                try fail("Active shift startEnergy disagrees with replayed energy.")
            }
        } else {
            guard abs(g.energy - runningEnergy) <= 1e-9 else {
                try fail("Current energy disagrees with replayed energy.")
            }
            let expectedLastStartEnergy = g.traces.last?.startEnergy ?? 100.0
            guard abs(g.startEnergy - expectedLastStartEnergy) <= 1e-9 else {
                try fail("Stored startEnergy disagrees with last shift startEnergy.")
            }
        }

        // 8. Chronological accounting replay across closed weeks and current open month (identical to 0.34/0.35 rules).
        guard g.carTransactions.count % 2 == 0 else {
            try fail("Car transactions ledger must contain paired entries.")
        }
        let txPairCount = g.carTransactions.count / 2
        guard g.carHistory.count == txPairCount + 1 else {
            try fail("Car history count disagrees with car transactions.")
        }

        var cumDistBeforeWeek = [Int](repeating: 0, count: g.weeks.count + 1)
        var cumCashBeforeWeek = [Int](repeating: 0, count: g.weeks.count + 1)
        for wIdx in 0..<g.weeks.count {
            cumDistBeforeWeek[wIdx + 1] = cumDistBeforeWeek[wIdx] + g.weeks[wIdx].distanceTenthsKm
            guard let wLiving = g.weeks[wIdx].living, wLiving.closedDays == 7 else {
                try fail("Closed week \(wIdx + 1) missing 7-day living costs.")
            }
            cumCashBeforeWeek[wIdx + 1] = cumCashBeforeWeek[wIdx] + wLiving.disposableBalanceGrosz
        }

        var monthStartWeeks = [Int]()
        do {
            var wAcc = 1
            for len in GameCalendar.lengths {
                monthStartWeeks.append(wAcc)
                wAcc += len
            }
        }
        let currentMonthIdx = GameCalendar.monthsByWeek[currentWeek - 1]
        let currentMonthStartWeek = monthStartWeeks[currentMonthIdx]

        var logByWeek = [Int: [Entry]]()
        for entry in g.log { logByWeek[entry.week, default: []].append(entry) }
        var tracesByWeek = [Int: [ShiftTrace]]()
        for trace in g.traces { tracesByWeek[trace.week, default: []].append(trace) }
        var svcByWeek = [Int: [ServiceRecord]]()
        for rec in g.serviceRecords { svcByWeek[rec.week, default: []].append(rec) }

        var runningCar = g.vehicle.startingCar
        var runningFin = g.vehicle.startingFinancing
        var runningLoanBal = g.startingLoanPrincipalGrosz
        var prevCarStartTotalOdo = 0
        var carStartTotalOdos = [0]
        var carFinancings = [g.vehicle.startingFinancing]
        var loanPaidOffWeek: Int? = nil
        var loanPaidOffMonth: Int? = nil
        var lTxIdx = 0
        var cPairIdx = 0
        var weekStartIdx = 0

        for mIndex in 0...currentMonthIdx {
            let length = GameCalendar.lengths[mIndex]
            let monthNum = mIndex + 1
            let monthStartWeek = monthStartWeeks[mIndex]
            let isCurrentOpenMonth = (mIndex == currentMonthIdx)
            var runningCash = cumCashBeforeWeek[monthStartWeek - 1]
            var monthLoanPrepay = 0
            var monthSale = 0
            var monthBuy = 0

            func isMonthDay1Service() -> Bool {
                let idx = (monthStartWeek - 1) * 7
                if idx < g.completed.count {
                    return g.completed[idx] == .service
                }
                if monthStartWeek == currentWeek && currentDay == 0 {
                    return g.plan[0] == .service
                }
                return false
            }

            // 8a. Voluntary loan prepayments on month day 1.
            while lTxIdx < g.loanTransactions.count && g.loanTransactions[lTxIdx].month == monthNum {
                let tx = g.loanTransactions[lTxIdx]
                guard tx.transactionId == lTxIdx + 1,
                      tx.week == monthStartWeek,
                      tx.day == 0,
                      !isMonthDay1Service(),
                      runningFin == .loan,
                      runningLoanBal > 0,
                      tx.carModel == runningCar,
                      tx.amountGrosz > 0,
                      tx.signedCashFlowGrosz == -tx.amountGrosz,
                      tx.loanBalanceBeforeGrosz == runningLoanBal,
                      tx.amountGrosz <= runningLoanBal,
                      tx.loanBalanceAfterGrosz == runningLoanBal - tx.amountGrosz,
                      tx.cashBeforeTransactionGrosz == runningCash,
                      tx.amountGrosz <= runningCash,
                      tx.cashAfterTransactionGrosz == runningCash - tx.amountGrosz,
                      tx.paidOffLoan == (tx.loanBalanceAfterGrosz == 0) else {
                    try fail("Invalid loan prepayment transaction #\(tx.transactionId).")
                }
                runningLoanBal = tx.loanBalanceAfterGrosz
                runningCash = tx.cashAfterTransactionGrosz
                monthLoanPrepay += tx.amountGrosz
                if runningLoanBal == 0 {
                    runningFin = .owned
                    loanPaidOffWeek = monthStartWeek
                    loanPaidOffMonth = monthNum
                }
                lTxIdx += 1
            }

            // 8b. Paired atomic car market transactions on month day 1.
            while cPairIdx < txPairCount && g.carTransactions[cPairIdx * 2].month == monthNum {
                let first = g.carTransactions[cPairIdx * 2]
                let buy = g.carTransactions[cPairIdx * 2 + 1]
                let expectedTxId = cPairIdx + 1
                guard first.transactionId == expectedTxId, buy.transactionId == expectedTxId,
                      first.sequence == cPairIdx * 2 + 1, buy.sequence == cPairIdx * 2 + 2,
                      buy.kind == .purchase,
                      first.month == monthNum, buy.month == monthNum,
                      first.week == monthStartWeek, buy.week == monthStartWeek,
                      first.day == 0, buy.day == 0,
                      !isMonthDay1Service(),
                      first.carModel == runningCar,
                      buy.carOdometerTenthsKm == 0 else {
                    try fail("Invalid car transaction pair #\(expectedTxId).")
                }
                let expectedTotalOdo = cumDistBeforeWeek[first.week - 1]
                let expectedCarOdo = expectedTotalOdo - prevCarStartTotalOdo
                guard first.totalOdometerTenthsKm == expectedTotalOdo,
                      buy.totalOdometerTenthsKm == expectedTotalOdo,
                      first.carOdometerTenthsKm == expectedCarOdo,
                      expectedCarOdo >= 0,
                      buy.amountGrosz == buy.carModel.catalogPriceGrosz,
                      buy.signedCashFlowGrosz == -buy.amountGrosz,
                      first.cashBeforeTransactionGrosz == runningCash,
                      buy.cashBeforeTransactionGrosz == runningCash else {
                    try fail("Car transaction #\(expectedTxId) odometer or cash-before mismatch.")
                }
                switch runningFin {
                case .rental:
                    guard first.kind == .rentalReturn,
                          first.amountGrosz == 0,
                          first.signedCashFlowGrosz == 0,
                          first.cashAfterEntryGrosz == runningCash else {
                        try fail("Rental return transaction #\(expectedTxId) has invalid fields.")
                    }
                    let expectedCashAfterBuy = runningCash - buy.amountGrosz
                    guard buy.cashAfterEntryGrosz == expectedCashAfterBuy, expectedCashAfterBuy >= 0 else {
                        try fail("Rental buyout #\(expectedTxId) exceeds available cash.")
                    }
                    runningCash = expectedCashAfterBuy
                    monthBuy += buy.amountGrosz
                    runningFin = .owned
                    runningCar = buy.carModel
                case .owned:
                    guard first.kind == .sale, buy.carModel.tierRank > first.carModel.tierRank else {
                        try fail("Owned trade-in #\(expectedTxId) must sell and upgrade to a higher class.")
                    }
                    let expectedSale = first.carModel.resaleValueGrosz(atOdometerTenthsKm: expectedCarOdo)
                    let expectedCashAfterSale = runningCash + expectedSale
                    let expectedCashAfterBuy = expectedCashAfterSale - buy.amountGrosz
                    guard first.amountGrosz == expectedSale,
                          first.signedCashFlowGrosz == expectedSale,
                          first.cashAfterEntryGrosz == expectedCashAfterSale,
                          buy.cashAfterEntryGrosz == expectedCashAfterBuy,
                          expectedCashAfterBuy >= 0 else {
                        try fail("Owned trade-in #\(expectedTxId) valuation or affordability mismatch.")
                    }
                    runningCash = expectedCashAfterBuy
                    monthSale += expectedSale
                    monthBuy += buy.amountGrosz
                    runningCar = buy.carModel
                case .loan:
                    try fail("Car transaction not permitted while loan is active.")
                }
                prevCarStartTotalOdo = expectedTotalOdo
                carStartTotalOdos.append(expectedTotalOdo)
                carFinancings.append(runningFin)
                cPairIdx += 1
            }

            let monthCar = runningCar
            let monthFin = runningFin
            let expectedCap = (monthFin == .loan) ? min(runningLoanBal, Vehicle.installmentGrosz) : 0
            guard g.monthlyCars[mIndex] == monthCar,
                  g.monthlyFinancing[mIndex] == monthFin,
                  g.monthlyLoanInstallmentCapGrosz[mIndex] == expectedCap else {
                try fail("Monthly car/financing/installment cap mismatch at month \(monthNum).")
            }

            let closedWeeksInMonth = isCurrentOpenMonth ? (g.weeks.count - weekStartIdx) : length
            guard closedWeeksInMonth >= 0, closedWeeksInMonth <= length else {
                try fail("Invalid closed weeks count for month \(monthNum).")
            }

            var monthNetBeforeTax = 0
            var monthCarCost = 0
            var monthInsCost = 0
            var monthSvcCost = 0

            for offset in 0..<closedWeeksInMonth {
                let wIdx = weekStartIdx + offset
                let weekNumber = wIdx + 1
                let w = g.weeks[wIdx]
                let weekEntries = logByWeek[weekNumber] ?? []
                let weekTraces = tracesByWeek[weekNumber] ?? []
                let weekSvcRecs = svcByWeek[weekNumber] ?? []
                let weekSched = g.completed[(wIdx * 7)..<((wIdx + 1) * 7)]
                let weekWorked = weekSched.filter { $0.shift != nil }.count
                guard weekWorked <= 5, weekWorked == weekTraces.count else {
                    try fail("Closed week \(weekNumber) shift count mismatch.")
                }
                let expectedWeekCar = monthFin.cost(days: 7, shifts: weekWorked, period: length * 7, offset: offset * 7, monthlyInstallmentGrosz: expectedCap)
                let expectedWeekIns = monthFin.insuranceCost(for: monthCar, days: 7, period: length * 7, offset: offset * 7)
                let expectedWSale = (offset == 0) ? monthSale : 0
                let expectedWBuy = (offset == 0) ? monthBuy : 0
                let expectedWLoanPrepay = (offset == 0) ? monthLoanPrepay : 0
                if monthFin == .loan {
                    runningLoanBal -= expectedWeekCar
                    guard runningLoanBal >= 0 else { try fail("Negative loan balance in week \(weekNumber).") }
                }

                let weekNet = weekEntries.reduce(0) { $0 + $1.ride.fare - $1.ride.fuel - $1.ride.fee }
                let weekSvc = weekSvcRecs.reduce(0) { $0 + $1.costGrosz }
                monthNetBeforeTax += weekNet
                monthCarCost += expectedWeekCar
                monthInsCost += expectedWeekIns
                monthSvcCost += weekSvc

                let isMonthClosingWeek = (!isCurrentOpenMonth && offset == length - 1)
                let expectedWeekTax = isMonthClosingWeek
                    ? Rules.incomeTax(base: monthNetBeforeTax - monthCarCost - monthInsCost - monthSvcCost)
                    : 0

                guard abs(w.endEnergyPercent - weekEndEnergy[wIdx]) <= 1e-9,
                      abs(w.endFatigue - weekEndFatigue[wIdx]) <= 1e-9,
                      let wEndR = w.endRating, abs(wEndR - weekEndRating[wIdx]) <= 1e-12 else {
                    try fail("Closed week \(weekNumber) energy/fatigue/rating disagrees with replay.")
                }

                let expectedSummary = Summary(
                    weekEntries,
                    minutes: weekTraces.reduce(0) { $0 + $1.minutes },
                    energy: w.endEnergyPercent,
                    fatigue: w.endFatigue,
                    traces: weekTraces,
                    closedDays: 7,
                    plans: [g.lifestyles[wIdx]],
                    housing: g.housingHistory[mIndex],
                    vehicle: g.vehicle,
                    carModel: monthCar,
                    financing: monthFin,
                    period: length * 7,
                    offset: offset * 7,
                    includeInsurance: true,
                    taxGrosz: expectedWeekTax,
                    serviceRecords: weekSvcRecs,
                    endRating: wEndR,
                    carSaleRevenueGrosz: expectedWSale,
                    carPurchaseExpenseGrosz: expectedWBuy,
                    loanPrepaymentGrosz: expectedWLoanPrepay,
                    endLoanBalanceGrosz: runningLoanBal,
                    monthlyInstallmentGrosz: expectedCap
                )
                guard w == expectedSummary else {
                    try fail("Closed week \(weekNumber) summary disagrees with replayed ledger.")
                }
            }

            if !isCurrentOpenMonth && monthFin == .loan && runningLoanBal == 0 {
                runningFin = .owned
                loanPaidOffWeek = weekStartIdx + length
                loanPaidOffMonth = monthNum
            }
            weekStartIdx += closedWeeksInMonth
        }

        // All transactions must have been consumed, and future monthly projections must match current car/financing.
        guard lTxIdx == g.loanTransactions.count, cPairIdx == txPairCount else {
            try fail("Unconsumed or out-of-order car/loan transactions.")
        }
        guard runningCar == g.activeCar, runningFin == g.activeFinancing else {
            try fail("Active car or financing disagrees with replayed transactions.")
        }
        for m in (currentMonthIdx + 1)..<12 {
            guard g.monthlyCars[m] == runningCar, g.monthlyFinancing[m] == runningFin else {
                try fail("Future monthly car/financing projection mismatch at month \(m + 1).")
            }
            if runningFin == .loan {
                guard (0...Vehicle.installmentGrosz).contains(g.monthlyLoanInstallmentCapGrosz[m]) else {
                    try fail("Future loan installment cap out of range at month \(m + 1).")
                }
            } else {
                guard g.monthlyLoanInstallmentCapGrosz[m] == 0 else {
                    try fail("Non-zero future loan installment cap without active loan at month \(m + 1).")
                }
            }
        }
        guard g.activeCarOdometerTenthsKm == g.odometerTenthsKm - prevCarStartTotalOdo else {
            try fail("Active car odometer disagrees with career odometer minus previous cars.")
        }

        // 9. Validate service records and car history entries.
        var carServiceCounts = Array(repeating: 0, count: g.carHistory.count)
        var carServiceCosts = Array(repeating: 0, count: g.carHistory.count)
        func historyIdx(forWeek w: Int) -> Int {
            var idx = 0
            for i in 1..<g.carHistory.count where g.carHistory[i].startWeek <= w { idx = i }
            return idx
        }
        var prevSvcDayIdx = -1
        var prevActiveOdoByCar = Array(repeating: 0, count: g.carHistory.count)
        var recordDays = Set<Int>()
        for rec in g.serviceRecords {
            guard (1...currentWeek).contains(rec.week), (0...6).contains(rec.day) else {
                try fail("Service record calendar coordinate out of range.")
            }
            let idx = (rec.week - 1) * 7 + rec.day
            guard idx > prevSvcDayIdx, idx > 0, idx < expectedCompletedCount else {
                try fail("Service record chronology is invalid.")
            }
            let recMonthIdx = GameCalendar.monthsByWeek[rec.week - 1]
            let expectedCar = g.monthlyCars[recMonthIdx]
            let expectedFin = g.monthlyFinancing[recMonthIdx]
            let hIdx = historyIdx(forWeek: rec.week)
            guard let recCar = rec.carModel, recCar == expectedCar,
                  let recActiveOdo = rec.activeCarOdometerTenthsKm,
                  rec.costGrosz == expectedFin.serviceCostGrosz(for: expectedCar),
                  rec.distanceSincePreviousServiceTenthsKm >= Rules.serviceIntervalTenthsKm,
                  recActiveOdo == prevActiveOdoByCar[hIdx] + rec.distanceSincePreviousServiceTenthsKm,
                  rec.odometerTenthsKm == carStartTotalOdos[hIdx] + recActiveOdo,
                  g.completed[idx] == .service,
                  g.completed[idx - 1].shift != nil else {
                try fail("Service record at week \(rec.week) day \(rec.day) failed integrity check.")
            }
            recordDays.insert(idx)
            prevSvcDayIdx = idx
            prevActiveOdoByCar[hIdx] = recActiveOdo
            carServiceCounts[hIdx] += 1
            carServiceCosts[hIdx] += rec.costGrosz
        }
        guard g.activeCarOdometerTenthsKm == prevActiveOdoByCar[g.carHistory.count - 1] + g.distanceSinceServiceTenthsKm else {
            try fail("Active car odometer disagrees with service records + distanceSinceServiceTenthsKm.")
        }
        let completedServiceDays = Set(g.completed.enumerated().compactMap { $0.element == .service ? $0.offset : nil })
        guard completedServiceDays == recordDays else {
            try fail("Completed service days disagree with service records.")
        }

        // Validate every carHistory entry.
        var totalHistoryOdo = 0
        for idx in 0..<g.carHistory.count {
            let h = g.carHistory[idx]
            guard h.index == idx + 1,
                  h.tariff == h.carModel.tariff,
                  h.farePercent == h.carModel.farePercent,
                  h.financing == carFinancings[idx],
                  h.serviceCount == carServiceCounts[idx],
                  h.serviceCostGrosz == carServiceCosts[idx] else {
                try fail("Car history entry #\(idx + 1) metadata mismatch.")
            }
            if idx == 0 {
                guard h.acquisitionKind == .starting,
                      h.carModel == g.vehicle.startingCar,
                      h.startWeek == 1, h.startMonth == 1,
                      h.purchasePriceGrosz == nil, h.purchaseTransactionId == nil,
                      h.loanPaidOffAtWeek == loanPaidOffWeek,
                      h.loanPaidOffAtMonth == loanPaidOffMonth else {
                    try fail("Starting car history entry mismatch.")
                }
            } else {
                let buy = g.carTransactions[(idx - 1) * 2 + 1]
                guard h.acquisitionKind == .cashPurchase,
                      h.financing == .owned,
                      h.carModel == buy.carModel,
                      h.startWeek == buy.week, h.startMonth == buy.month,
                      h.purchasePriceGrosz == buy.amountGrosz,
                      h.purchaseTransactionId == buy.transactionId,
                      h.loanPaidOffAtWeek == nil, h.loanPaidOffAtMonth == nil else {
                    try fail("Purchased car history entry #\(idx + 1) mismatch.")
                }
            }
            if idx < g.carHistory.count - 1 {
                let first = g.carTransactions[idx * 2]
                if first.kind == .rentalReturn {
                    guard h.carModel == first.carModel,
                          h.soldAtWeek == nil, h.soldAtMonth == nil,
                          h.salePriceGrosz == nil, h.saleTransactionId == nil,
                          h.returnedAtWeek == first.week, h.returnedAtMonth == first.month,
                          h.returnTransactionId == first.transactionId,
                          h.odometerTenthsKm == first.carOdometerTenthsKm,
                          h.odometerTenthsKm - prevActiveOdoByCar[idx] < Rules.serviceIntervalTenthsKm else {
                        try fail("Returned rental car history entry #\(idx + 1) mismatch.")
                    }
                } else {
                    guard h.carModel == first.carModel,
                          h.soldAtWeek == first.week, h.soldAtMonth == first.month,
                          h.salePriceGrosz == first.amountGrosz,
                          h.saleTransactionId == first.transactionId,
                          h.returnedAtWeek == nil, h.returnedAtMonth == nil,
                          h.returnTransactionId == nil,
                          h.odometerTenthsKm == first.carOdometerTenthsKm,
                          h.odometerTenthsKm - prevActiveOdoByCar[idx] < Rules.serviceIntervalTenthsKm else {
                        try fail("Sold car history entry #\(idx + 1) mismatch.")
                    }
                }
            } else {
                guard h.carModel == g.activeCar,
                      h.soldAtWeek == nil, h.soldAtMonth == nil,
                      h.salePriceGrosz == nil, h.saleTransactionId == nil,
                      h.returnedAtWeek == nil, h.returnedAtMonth == nil,
                      h.returnTransactionId == nil,
                      h.odometerTenthsKm == g.activeCarOdometerTenthsKm else {
                    try fail("Active car history entry mismatch.")
                }
            }
            totalHistoryOdo += h.odometerTenthsKm
        }
        guard totalHistoryOdo == g.odometerTenthsKm else {
            try fail("Sum of car history odometers disagrees with career odometer.")
        }

        // Verify current-month ride carModel parity for completed rides in current open week and past weeks.
        for entry in g.log {
            let mIdx = GameCalendar.monthsByWeek[entry.week - 1]
            guard entry.ride.carModel == g.monthlyCars[mIdx] else {
                try fail("Ride log entry #\(entry.id) carModel disagrees with monthlyCars.")
            }
        }
        _ = currentMonthStartWeek

        return Game(
            restoringId: g.id,
            vehicle: g.vehicle,
            activeFinancing: g.activeFinancing,
            activeCar: g.activeCar,
            startingLoanPrincipalGrosz: g.startingLoanPrincipalGrosz,
            monthlyCars: g.monthlyCars,
            monthlyFinancing: g.monthlyFinancing,
            monthlyLoanInstallmentCapGrosz: g.monthlyLoanInstallmentCapGrosz,
            carTransactions: g.carTransactions,
            loanTransactions: g.loanTransactions,
            carHistory: g.carHistory,
            odometerTenthsKm: g.odometerTenthsKm,
            activeCarOdometerTenthsKm: g.activeCarOdometerTenthsKm,
            distanceSinceServiceTenthsKm: g.distanceSinceServiceTenthsKm,
            servicePending: g.servicePending,
            serviceRecords: g.serviceRecords,
            plan: g.plan,
            completed: g.completed,
            housingHistory: g.housingHistory,
            lifestyles: g.lifestyles,
            forecast: g.forecast,
            weeks: g.weeks,
            traces: g.traces,
            fatigue: g.fatigue,
            rating: g.rating,
            startEnergy: g.startEnergy,
            worked: g.worked,
            off: g.off,
            serviced: g.serviced,
            elapsed: g.elapsed,
            idle: g.idle,
            energy: g.energy,
            shift: resolvedShift,
            offers: g.offers,
            log: g.log,
            seed: parsedSeed,
            demand: g.demand,
            season: g.season
        )
    }
}

struct ActiveGameSaveOutcome: Equatable {
    let save: ActiveGameSave
    let cleanupError: String?
}

enum ActiveGameInspection: Equatable {
    case none
    case alreadyCompleted(Result)
    case valid(ActiveGameSave, Game)
    case invalid(ActiveGameLoadError, hasValidBackup: Bool)
}

struct ActiveGameStore: Equatable {
    static let primaryFilename = "active-game.json"
    static let backupFilename = "active-game.backup.json"

    let directory: URL
    let fullSync: Bool
    var fileURL: URL { directory.appendingPathComponent(Self.primaryFilename) }
    var backupURL: URL { directory.appendingPathComponent(Self.backupFilename) }

    static var defaultDirectory: URL {
        if let raw = getenv("TAXI_ACTIVE_SAVE_DIR"), let custom = String(validatingCString: raw), !custom.isEmpty {
            return URL(fileURLWithPath: custom, isDirectory: true)
        }
        if let raw = getenv("TAXI_RESULTS_DIR"), let custom = String(validatingCString: raw), !custom.isEmpty {
            return URL(fileURLWithPath: custom, isDirectory: true).appendingPathComponent(".active-save", isDirectory: true)
        }
        return URL.applicationSupportDirectory.appending(path: "Economy Simulator 1/ActiveGame", directoryHint: .isDirectory)
    }

    init(directory: URL = ActiveGameStore.defaultDirectory, fullSync: Bool = true) {
        self.directory = directory
        self.fullSync = fullSync
    }

    var exists: Bool {
        FileManager.default.fileExists(atPath: fileURL.path)
    }

    var backupExists: Bool {
        FileManager.default.fileExists(atPath: backupURL.path)
    }

    var hasAnySaveFile: Bool {
        exists || backupExists
    }

    private func existingCompletedResult(for gameId: UUID, in resultsFolder: URL) -> Result? {
        let finalURL = resultsFolder.appendingPathComponent(gameId.uuidString + ".json")
        guard FileManager.default.fileExists(atPath: finalURL.path),
              let rData = try? Data(contentsOf: finalURL),
              let existingResult = try? JSONDecoder().decode(Result.self, from: rData),
              existingResult.id == gameId,
              Score(existingResult) != nil else {
            return nil
        }
        return existingResult
    }

    private func loadBackupStrict() throws -> (ActiveGameSave, Game) {
        let data: Data
        do {
            data = try Data(contentsOf: backupURL)
        } catch {
            throw ActiveGameLoadError.unreadableFile(error.localizedDescription)
        }
        return try ActiveGameSave.decodeAndValidate(from: data)
    }

    private func extractPrimaryGameIdIfReadable() -> UUID? {
        guard exists,
              let data = try? Data(contentsOf: fileURL),
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let gameDict = dict["game"] as? [String: Any],
              let idStr = gameDict["id"] as? String else {
            return nil
        }
        return UUID(uuidString: idStr)
    }

    func loadValidBackup(resultsFolder: URL = Result.folder, expectedGameId: UUID? = nil) -> (ActiveGameSave, Game)? {
        guard backupExists,
              let decoded = try? loadBackupStrict(),
              existingCompletedResult(for: decoded.1.id, in: resultsFolder) == nil else {
            return nil
        }
        if let expected = expectedGameId, decoded.1.id != expected {
            return nil
        }
        return decoded
    }

    func load() throws -> (ActiveGameSave, Game) {
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch {
            throw ActiveGameLoadError.unreadableFile(error.localizedDescription)
        }
        return try ActiveGameSave.decodeAndValidate(from: data)
    }

    func inspect(resultsFolder: URL = Result.folder) -> ActiveGameInspection {
        let hasPrimary = exists
        let hasBackup = backupExists
        if !hasPrimary && !hasBackup {
            return .none
        }
        if !hasPrimary && hasBackup {
            // Primary is missing while backup exists: NEVER treat as a fresh start and NEVER delete backup silently.
            do {
                let (_, bakGame) = try loadBackupStrict()
                if let existing = existingCompletedResult(for: bakGame.id, in: resultsFolder) {
                    // Crash happened after publishing Result and removing primary, before removing backup.
                    do {
                        try clear()
                        return .alreadyCompleted(existing)
                    } catch {
                        return .invalid(.cleanupFailedAfterCompletion(error.localizedDescription), hasValidBackup: false)
                    }
                }
                return .invalid(.missingPrimaryWithBackup, hasValidBackup: true)
            } catch let err as ActiveGameLoadError {
                return .invalid(.missingPrimaryWithCorruptBackup(err.localizedDescription), hasValidBackup: false)
            } catch {
                return .invalid(.missingPrimaryWithCorruptBackup(error.localizedDescription), hasValidBackup: false)
            }
        }
        do {
            let (save, game) = try load()
            // Guard against crash between saving final Result and clearing active save.
            if let existing = existingCompletedResult(for: game.id, in: resultsFolder) {
                do {
                    try clear()
                    return .alreadyCompleted(existing)
                } catch {
                    return .invalid(.cleanupFailedAfterCompletion(error.localizedDescription), hasValidBackup: false)
                }
            }
            return .valid(save, game)
        } catch let err as ActiveGameLoadError {
            let expectedId = extractPrimaryGameIdIfReadable()
            return .invalid(err, hasValidBackup: loadValidBackup(resultsFolder: resultsFolder, expectedGameId: expectedId) != nil)
        } catch {
            let expectedId = extractPrimaryGameIdIfReadable()
            return .invalid(.unreadableFile(error.localizedDescription), hasValidBackup: loadValidBackup(resultsFolder: resultsFolder, expectedGameId: expectedId) != nil)
        }
    }

    func saveWithOutcome(_ game: Game, at date: Date = Date(), clearBackup: Bool = false) throws -> ActiveGameSaveOutcome {
        guard !game.done else {
            throw ActiveGameLoadError.completedGameNotActive
        }
        guard game.annual else {
            throw ActiveGameLoadError.invalidState("Active save supports annual games only.")
        }
        let payload = ActiveGameSave(game: game, savedAt: date)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(payload)

        // Step 1: Write durably to temp file and verify byte-for-byte read-back BEFORE touching primary or backup.
        let tmpURL = try AtomicFileIO.writeDurableTempFile(data, in: directory, prefix: "active-game", fullSync: fullSync)
        var movedPrimary = false
        defer {
            if !movedPrimary { _ = unlink(tmpURL.path) }
        }
        let readBackData = try Data(contentsOf: tmpURL)
        guard readBackData == data else {
            throw ActiveGameLoadError.invalidState("Post-write temp file read-back mismatch.")
        }

        // Step 2 (Reversible staging BEFORE commit point):
        // Stage existing backup out of the way via POSIX rename so any immutability/permission block (e.g. UF_IMMUTABLE)
        // fails cleanly BEFORE primary is touched, and so abandoned old-game backups can never remain at backupURL after commit.
        var stagedOldBackupURL: URL? = nil
        if FileManager.default.fileExists(atPath: backupURL.path) {
            let staged = directory.appendingPathComponent(".active-game.oldbak.\(UUID().uuidString)")
            guard rename(backupURL.path, staged.path) == 0 else {
                throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            }
            stagedOldBackupURL = staged
        }

        var createdNewBackup = false
        if !clearBackup && FileManager.default.fileExists(atPath: fileURL.path) {
            do {
                try AtomicFileIO.linkBackupAtomically(from: fileURL, to: backupURL)
                createdNewBackup = true
            } catch {
                if let staged = stagedOldBackupURL {
                    _ = rename(staged.path, backupURL.path)
                }
                throw error
            }
        }

        // Step 3 (SINGLE UNAMBIGUOUS COMMIT POINT): atomically publish new primary file.
        do {
            try AtomicFileIO.atomicReplace(tmpURL, destination: fileURL, syncDir: fullSync)
            movedPrimary = true
        } catch {
            // Roll back reversible staging so both primary and backup remain exactly as before the call.
            if createdNewBackup {
                _ = unlink(backupURL.path)
            }
            if let staged = stagedOldBackupURL {
                _ = rename(staged.path, backupURL.path)
            }
            throw error
        }

        // Step 4 (POST-COMMIT): primary is already durably published. NEVER throw rollback after commit!
        var cleanupErr: String? = nil
        if let staged = stagedOldBackupURL {
            if unlink(staged.path) != 0 {
                cleanupErr = POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO).localizedDescription
            } else if fullSync {
                AtomicFileIO.syncDirectory(directory)
            }
        }
        return ActiveGameSaveOutcome(save: payload, cleanupError: cleanupErr)
    }

    @discardableResult
    func save(_ game: Game, at date: Date = Date(), clearBackup: Bool = false) throws -> ActiveGameSave {
        try saveWithOutcome(game, at: date, clearBackup: clearBackup).save
    }

    func restoreBackup(resultsFolder: URL = Result.folder) throws -> (ActiveGameSave, Game) {
        let (save, game) = try loadBackupStrict()
        guard existingCompletedResult(for: game.id, in: resultsFolder) == nil else {
            throw ActiveGameLoadError.completedGameNotActive
        }
        if let expectedId = extractPrimaryGameIdIfReadable(), game.id != expectedId {
            throw ActiveGameLoadError.invalidState("Backup belongs to a different abandoned game and cannot replace the current active game.")
        }
        try AtomicFileIO.copyFileAtomically(from: backupURL, to: fileURL)
        let reloaded = try load()
        guard reloaded.1 == game else {
            throw ActiveGameLoadError.invalidState("Backup restoration verification failed.")
        }
        return (save, game)
    }

    func clear() throws {
        let fm = FileManager.default
        // Remove backup first, then primary, so any interruption before completion still sees primary (or backup checked against resultsFolder).
        if fm.fileExists(atPath: backupURL.path) {
            try fm.removeItem(at: backupURL)
        }
        if fm.fileExists(atPath: fileURL.path) {
            try fm.removeItem(at: fileURL)
        }
        AtomicFileIO.syncDirectory(directory)
    }
}

struct ActiveGameSession {
    enum StartupState: Equatable {
        case ready
        case resumePrompt(ActiveGameSave)
        case corruptSave(ActiveGameLoadError, hasValidBackup: Bool)
    }

    let store: ActiveGameStore
    let resultsFolder: URL
    private(set) var game: Game
    private(set) var startupState: StartupState
    private(set) var finalResult: Result?
    private(set) var finalResultSaved: Bool = false
    private(set) var finalResultSaveError: String?
    private(set) var pendingFinalGame: Game?
    private(set) var pendingFinalResult: Result?
    private(set) var activeSaveError: String?
    private(set) var lastSavedAt: Date?
    private(set) var saveCount: Int = 0
    private(set) var recoveredCompletedResult: Result?

    var isBlockedByStartup: Bool { startupState != .ready }
    var hasPendingFinalRetry: Bool { pendingFinalResult != nil && !finalResultSaved }
    var requiresConfirmationForNewGame: Bool {
        if game.done && finalResultSaved { return false }
        if startupState != .ready { return true }
        return store.hasAnySaveFile || !game.done
    }

    init(
        store: ActiveGameStore = ActiveGameStore(),
        resultsFolder: URL = Result.folder,
        newGame: @autoclosure () -> Game = Game(),
        now: Date = Date()
    ) {
        self.store = store
        self.resultsFolder = resultsFolder
        switch store.inspect(resultsFolder: resultsFolder) {
        case .none:
            let fresh = newGame()
            self.game = fresh
            self.startupState = .ready
            self.persistInitialGame(at: now)
        case .alreadyCompleted(let existing):
            let fresh = newGame()
            self.game = fresh
            self.startupState = .ready
            self.recoveredCompletedResult = existing
            self.persistInitialGame(at: now)
        case .valid(let save, let restored):
            self.game = restored
            self.lastSavedAt = save.savedAt
            self.startupState = .resumePrompt(save)
        case .invalid(let err, let hasBackup):
            self.game = newGame()
            self.startupState = .corruptSave(err, hasValidBackup: hasBackup)
        }
    }

    @discardableResult
    mutating func resume() -> Bool {
        guard case .resumePrompt = startupState else { return false }
        startupState = .ready
        return true
    }

    @discardableResult
    mutating func retryLoad(now: Date = Date()) -> Bool {
        guard case .corruptSave = startupState else { return false }
        switch store.inspect(resultsFolder: resultsFolder) {
        case .valid(let save, let restored):
            game = restored
            lastSavedAt = save.savedAt
            activeSaveError = nil
            startupState = .resumePrompt(save)
            return true
        case .invalid(let err, let hasBackup):
            startupState = .corruptSave(err, hasValidBackup: hasBackup)
            return false
        case .none:
            let fresh = game
            do {
                let outcome = try store.saveWithOutcome(fresh, at: now, clearBackup: true)
                lastSavedAt = outcome.save.savedAt
                saveCount += 1
                activeSaveError = outcome.cleanupError
                startupState = .ready
                return true
            } catch {
                activeSaveError = error.localizedDescription
                return false
            }
        case .alreadyCompleted(let existing):
            let fresh = game
            do {
                let outcome = try store.saveWithOutcome(fresh, at: now, clearBackup: true)
                recoveredCompletedResult = existing
                lastSavedAt = outcome.save.savedAt
                saveCount += 1
                activeSaveError = outcome.cleanupError
                startupState = .ready
                return true
            } catch {
                activeSaveError = error.localizedDescription
                return false
            }
        }
    }

    @discardableResult
    mutating func restoreBackup() -> Bool {
        guard case .corruptSave(_, true) = startupState else { return false }
        do {
            let (save, restored) = try store.restoreBackup(resultsFolder: resultsFolder)
            game = restored
            lastSavedAt = save.savedAt
            activeSaveError = nil
            startupState = .ready
            return true
        } catch {
            activeSaveError = error.localizedDescription
            return false
        }
    }

    @discardableResult
    mutating func startNewGame(confirmed: Bool, newGame: Game = Game(), now: Date = Date()) -> Bool {
        if requiresConfirmationForNewGame && !confirmed {
            return false
        }
        // Transactional around the single primary-publish commit point:
        // - Failure before commit throws -> rollback (memory, primary, and backup unchanged).
        // - Success at commit returns outcome -> memory commits (never fakes rollback after commit).
        do {
            let outcome = try store.saveWithOutcome(newGame, at: now, clearBackup: true)
            game = newGame
            finalResult = nil
            finalResultSaved = false
            finalResultSaveError = nil
            pendingFinalGame = nil
            pendingFinalResult = nil
            activeSaveError = outcome.cleanupError
            recoveredCompletedResult = nil
            startupState = .ready
            lastSavedAt = outcome.save.savedAt
            saveCount += 1
            return true
        } catch {
            activeSaveError = error.localizedDescription
            return false
        }
    }

    @discardableResult
    mutating func apply(now: Date = Date(), _ mutation: (inout Game) -> Void) -> Bool {
        guard startupState == .ready else { return false }
        var candidate = game
        mutation(&candidate)
        guard candidate != game else { return false }

        if candidate.done {
            return finalizeCompletedCandidate(candidate, at: now)
        }

        // Transactional around the single primary-publish commit point.
        do {
            let outcome = try store.saveWithOutcome(candidate, at: now, clearBackup: false)
            game = candidate
            lastSavedAt = outcome.save.savedAt
            saveCount += 1
            activeSaveError = outcome.cleanupError
            finalResultSaveError = nil
            pendingFinalGame = nil
            pendingFinalResult = nil
            return true
        } catch {
            activeSaveError = error.localizedDescription
            return false
        }
    }

    @discardableResult
    mutating func retrySaveFinalResult() -> Bool {
        if finalResultSaved {
            if store.hasAnySaveFile {
                do {
                    try store.clear()
                    activeSaveError = nil
                    return true
                } catch {
                    activeSaveError = error.localizedDescription
                    return false
                }
            }
            return true
        }
        guard let candidate = pendingFinalGame, let result = pendingFinalResult else {
            return false
        }
        do {
            try result.save(in: resultsFolder)
            game = candidate
            finalResult = result
            finalResultSaved = true
            finalResultSaveError = nil
            pendingFinalGame = nil
            pendingFinalResult = nil
            do {
                try store.clear()
                activeSaveError = nil
            } catch {
                activeSaveError = error.localizedDescription
            }
            return true
        } catch {
            finalResultSaveError = error.localizedDescription
            return false
        }
    }

    private mutating func persistInitialGame(at date: Date) {
        do {
            let outcome = try store.saveWithOutcome(game, at: date, clearBackup: true)
            lastSavedAt = outcome.save.savedAt
            saveCount += 1
            activeSaveError = outcome.cleanupError
        } catch {
            activeSaveError = error.localizedDescription
        }
    }

    private mutating func finalizeCompletedCandidate(_ candidate: Game, at date: Date) -> Bool {
        guard let result = Result(candidate, date: date) else { return false }
        do {
            try result.save(in: resultsFolder)
            game = candidate
            finalResult = result
            finalResultSaved = true
            finalResultSaveError = nil
            pendingFinalGame = nil
            pendingFinalResult = nil
            do {
                try store.clear()
                activeSaveError = nil
            } catch {
                activeSaveError = error.localizedDescription
            }
            return true
        } catch {
            // Roll back in-memory game so no unsaved finale diverges from disk, and keep both primary & backup untouched!
            pendingFinalGame = candidate
            pendingFinalResult = result
            finalResultSaved = false
            finalResultSaveError = error.localizedDescription
            return false
        }
    }
}
