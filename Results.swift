import Foundation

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
        version = game.annual ? "0.34" : "0.24"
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
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        do {
            try encoder.encode(self).write(to: url, options: .withoutOverwriting)
        } catch CocoaError.fileWriteFileExists {
            // Reopening the report is safe only if the existing record matches.
        }
        let stored = try JSONDecoder().decode(Result.self, from: Data(contentsOf: url))
        guard stored == self else { throw CocoaError(.fileReadCorruptFile) }
    }
}

enum ScoreBoard: String, CaseIterable, Equatable {
    case current = "0.34"
    case v033 = "0.33"
    case v032 = "0.32"
    case v031 = "0.31"
    case v030 = "0.30"
    case v029 = "0.29"
    case v028 = "0.28"
    case legacy = "0.25–0.26"

    var versions: Set<String> {
        switch self {
        case .current: return ["0.34"]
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
