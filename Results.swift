import Foundation

struct ShiftTrace: Codable, Equatable {
    enum Reason: String, Codable { case limit, exhausted }
    let week, day: Int
    let shift: Choice
    let minutes, rides: Int
    let startEnergy, endEnergy, energyAfterSleep: Double
    let startFatigue, fatigueBeforeSleep, fatigueAfterSleep: Double
    let reason: Reason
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

struct Summary: Codable, Equatable {
    let vehicleCostGrosz, afterVehicleGrosz: Int? // Absent before 0.22
    let insuranceGrosz, taxGrosz: Int? // Absent before 0.28
    let living: LivingCosts? // Absent in pre-0.18 reports.
    let rides, minutes, distanceTenthsKm: Int
    let revenueGrosz, fuelGrosz, feesGrosz, netGrosz: Int
    let endEnergyPercent, minimumEnergyPercent, endFatigue: Double

    init(parts:[Summary]) {
        let last=parts.last!
        endEnergyPercent=last.endEnergyPercent
        endFatigue=last.endFatigue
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
        living=LivingCosts(parts:parts.compactMap(\.living))
    }

    init(_ entries: [Entry], minutes: Int, energy: Double, fatigue: Double, traces: [ShiftTrace], closedDays: Int, plans: [Lifestyle], housing: Tier = .premium, vehicle: Vehicle = .easy, period:Int = Rules.billingPeriodDays, offset:Int = 0, includeInsurance:Bool = false, taxGrosz:Int? = nil) {
        endFatigue = fatigue
        minimumEnergyPercent = traces.reduce(energy) { min($0, $1.endEnergy) }
        rides = entries.count
        self.minutes = minutes
        distanceTenthsKm = entries.reduce(0) { $0 + $1.ride.tenths }
        revenueGrosz = entries.reduce(0) { $0 + $1.ride.fare }
        fuelGrosz = entries.reduce(0) { $0 + $1.ride.fuel }
        feesGrosz = entries.reduce(0) { $0 + $1.ride.fee }
        netGrosz = revenueGrosz - fuelGrosz - feesGrosz
        let cost = vehicle.cost(days: closedDays, shifts: traces.count, period:period, offset:offset)
        vehicleCostGrosz = cost
        let afterCar = netGrosz - cost
        afterVehicleGrosz = afterCar
        let insurance = includeInsurance ? vehicle.insuranceCost(days: closedDays, period:period, offset:offset) : nil
        insuranceGrosz = insurance
        self.taxGrosz = taxGrosz
        let available = afterCar - (insurance ?? 0) - (taxGrosz ?? 0)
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
        version = game.annual ? "0.28" : "0.24"
        completedAt = game.annual ? date : nil
        monthlyHousing = game.annual ? game.housingHistory : nil
        months = game.annual ? game.months : nil
        year = game.annual ? game.year : nil
        dailyDemandPercent = game.demand.days
        vehicle = game.vehicle
        vehicleModel = game.vehicle.profile.model
        tariff = game.vehicle.profile.tariff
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
        if let custom = ProcessInfo.processInfo.environment["TAXI_RESULTS_DIR"], !custom.isEmpty {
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
    case current = "0.28"
    case legacy = "0.25–0.26"

    var versions: Set<String> {
        switch self {
        case .current: return ["0.28"]
        case .legacy: return ["0.25", "0.26"]
        }
    }
}

struct Score: Identifiable, Equatable {
    static let currentVersions: Set<String> = ScoreBoard.current.versions
    static let legacyVersions: Set<String> = ScoreBoard.legacy.versions
    let id: UUID
    let level: Vehicle
    let board: ScoreBoard
    let date: Date
    let balance: Int

    init?(_ result:Result) {
        let resolvedBoard: ScoreBoard
        if Self.currentVersions.contains(result.version) {
            resolvedBoard = .current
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

        switch resolvedBoard {
        case .legacy:
            guard year.insuranceGrosz==nil, year.taxGrosz==nil,
                  result.weeks.allSatisfy({$0.insuranceGrosz==nil && $0.taxGrosz==nil}),
                  months.allSatisfy({$0.insuranceGrosz==nil && $0.taxGrosz==nil}),
                  costs.disposableBalanceGrosz==year.netGrosz-(year.vehicleCostGrosz ?? 0)-costs.totalLivingCostsGrosz
            else { return nil }
        case .current:
            guard let yearIns=year.insuranceGrosz, let yearTax=year.taxGrosz,
                  yearIns==level.monthlyInsuranceGrosz*12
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
        }

        id=result.id
        self.level=level
        board=resolvedBoard
        self.date=date
        balance=costs.disposableBalanceGrosz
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
