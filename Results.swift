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
        living=LivingCosts(parts:parts.compactMap(\.living))
    }

    init(_ entries: [Entry], minutes: Int, energy: Double, fatigue: Double, traces: [ShiftTrace], closedDays: Int, plans: [Lifestyle], housing: Tier = .premium, vehicle: Vehicle = .easy, period:Int = Rules.billingPeriodDays, offset:Int = 0) {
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
        let available = netGrosz - cost
        afterVehicleGrosz = available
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
        version = game.annual ? "0.26" : "0.24"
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

struct Score: Identifiable, Equatable {
    static let supportedVersions: Set<String> = ["0.25", "0.26"]
    let id: UUID
    let level: Vehicle
    let date: Date
    let balance: Int

    init?(_ result:Result) {
        guard Self.supportedVersions.contains(result.version), let level=result.vehicle, let date=result.completedAt,
              result.completedSchedule.count==GameCalendar.days, result.weeks.count==52,
              result.dailyDemandPercent?.count==GameCalendar.days, result.season.days.count==GameCalendar.days,
              result.forecast.count==GameCalendar.days, result.weeklyLifestyles?.count==52,
              result.monthlyHousing?.count==12, let months=result.months, months.count==12,
              let year=result.year, let costs=year.living, costs.closedDays==GameCalendar.days,
              result.weeks.allSatisfy({$0.living?.closedDays==7}),
              zip(months,GameCalendar.lengths).allSatisfy({$0.living?.closedDays==$1*7}),
              year==Summary(parts:months), year==Summary(parts:result.weeks),
              costs.disposableBalanceGrosz==year.netGrosz-(year.vehicleCostGrosz ?? 0)-costs.totalLivingCostsGrosz
        else { return nil }
        id=result.id
        self.level=level
        self.date=date
        balance=costs.disposableBalanceGrosz
    }

    static func load(in folder:URL) throws -> [Score] {
        let files=try FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil)
        var seen=Set<UUID>()
        var scores=[Score]()
        for file in files.sorted(by:{$0.lastPathComponent<$1.lastPathComponent}) where file.pathExtension=="json" {
            guard let data=try? Data(contentsOf:file),
                  let result=try? JSONDecoder().decode(Result.self,from:data),
                  let score=Score(result), seen.insert(score.id).inserted else {continue}
            scores.append(score)
        }
        return scores.sorted {
            $0.balance == $1.balance ? $0.id.uuidString < $1.id.uuidString : $0.balance > $1.balance
        }
    }

    static func top(_ scores:[Score], for level:Vehicle) -> [Score] {
        Array(scores.filter{$0.level==level}.prefix(10))
    }
}
