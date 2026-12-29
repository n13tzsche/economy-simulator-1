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
}

struct Summary: Codable, Equatable {
    let vehicleCostGrosz, afterVehicleGrosz: Int? // Absent before 0.22
    let insuranceGrosz, taxGrosz: Int? // Absent before 0.28
    let serviceGrosz, serviceDays: Int? // Absent before 0.29
    let serviceRecords: [ServiceRecord]? // Absent before 0.29
    let endRating: Double? // Absent before 0.30
    let living: LivingCosts? // Absent in pre-0.18 reports.
    let rides, minutes, distanceTenthsKm: Int
    let revenueGrosz, fuelGrosz, feesGrosz, netGrosz: Int
    let endEnergyPercent, minimumEnergyPercent, endFatigue: Double

    init(parts:[Summary]) {
        let last=parts.last!
        endEnergyPercent=last.endEnergyPercent
        endFatigue=last.endFatigue
        endRating=last.endRating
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
        living=LivingCosts(parts:parts.compactMap(\.living))
    }

    init(_ entries: [Entry], minutes: Int, energy: Double, fatigue: Double, traces: [ShiftTrace], closedDays: Int, plans: [Lifestyle], housing: Tier = .premium, vehicle: Vehicle = .easy, period:Int = Rules.billingPeriodDays, offset:Int = 0, includeInsurance:Bool = false, taxGrosz:Int? = nil, serviceRecords:[ServiceRecord]? = nil, endRating:Double? = nil) {
        endFatigue = fatigue
        self.endRating = endRating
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
        self.serviceRecords = serviceRecords
        let svcDays = serviceRecords.map(\.count)
        let svcCost = serviceRecords.map { $0.reduce(0) { $0 + $1.costGrosz } }
        serviceDays = svcDays
        serviceGrosz = svcCost
        let available = afterCar - (insurance ?? 0) - (svcCost ?? 0) - (taxGrosz ?? 0)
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
    let servicePending: Bool? // Absent before 0.29
    let serviceRecords: [ServiceRecord]? // Absent before 0.29
    let finalRating: Double? // Absent before 0.30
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
        version = game.annual ? "0.30" : "0.24"
        completedAt = game.annual ? date : nil
        monthlyHousing = game.annual ? game.housingHistory : nil
        months = game.annual ? game.months : nil
        year = game.annual ? game.year : nil
        odometerTenthsKm = game.annual ? game.odometerTenthsKm : nil
        distanceSinceServiceTenthsKm = game.annual ? game.distanceSinceServiceTenthsKm : nil
        servicePending = game.annual ? game.servicePending : nil
        serviceRecords = game.annual ? game.serviceRecords : nil
        finalRating = game.annual ? game.rating : nil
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
    case current = "0.30"
    case v029 = "0.29"
    case v028 = "0.28"
    case legacy = "0.25–0.26"

    var versions: Set<String> {
        switch self {
        case .current: return ["0.30"]
        case .v029: return ["0.29"]
        case .v028: return ["0.28"]
        case .legacy: return ["0.25", "0.26"]
        }
    }
}

struct Score: Identifiable, Equatable {
    static let currentVersions: Set<String> = ScoreBoard.current.versions
    static let v029Versions: Set<String> = ScoreBoard.v029.versions
    static let v028Versions: Set<String> = ScoreBoard.v028.versions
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

        switch resolvedBoard {
        case .legacy:
            guard hasNoRatingFields,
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
            guard hasNoRatingFields,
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
        case .v029, .current:
            guard let odometer=result.odometerTenthsKm,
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

            // Validate service records chronology, odometer continuity, cost and schedule alignment.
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
            guard scheduledServiceDays == recordDays else { return nil }

            // Validate shift traces match completed schedule (no shift on service/off days, <= 5 worked/week).
            var shiftDays = Set<Int>()
            for trace in result.shifts {
                guard (1...52).contains(trace.week), (0...6).contains(trace.day), trace.shift.shift != nil else { return nil }
                let idx = (trace.week - 1) * 7 + trace.day
                guard shiftDays.insert(idx).inserted,
                      result.completedSchedule[idx] == trace.shift
                else { return nil }
            }
            let workedCount = result.completedSchedule.filter { $0.shift != nil }.count
            guard result.shifts.count == workedCount else { return nil }

            if resolvedBoard == .v029 {
                guard hasNoRatingFields else { return nil }
            } else {
                // Validate 0.30 driver rating replay across shifts, weeks, months and final result.
                guard let finalRating = result.finalRating, finalRating.isFinite,
                      (Rules.minRating...Rules.maxAchievableRating).contains(finalRating),
                      let yearEndRating = year.endRating, yearEndRating.isFinite,
                      abs(yearEndRating - finalRating) <= 1e-12
                else { return nil }
                var runningRating = Rules.initialRating
                var prevShiftIdx = -1
                var shiftIndex = 0
                for wIndex in 0..<52 {
                    let weekNum = wIndex + 1
                    while shiftIndex < result.shifts.count && result.shifts[shiftIndex].week == weekNum {
                        let trace = result.shifts[shiftIndex]
                        let idx = (trace.week - 1) * 7 + trace.day
                        guard idx > prevShiftIdx else { return nil }
                        prevShiftIdx = idx
                        guard trace.fatigueBeforeSleep.isFinite,
                              (0.0...100.0).contains(trace.fatigueBeforeSleep),
                              trace.rides >= 0,
                              let rBefore = trace.ratingBefore, rBefore.isFinite,
                              let rAfter = trace.ratingAfter, rAfter.isFinite,
                              abs(rBefore - runningRating) <= 1e-12
                        else { return nil }
                        if trace.rides > 0 {
                            let expectedQ = Rules.shiftQuality(fatigueBeforeSleep: trace.fatigueBeforeSleep)
                            let expectedAfter = Rules.nextRating(current: runningRating, fatigueBeforeSleep: trace.fatigueBeforeSleep, completedRides: trace.rides)
                            guard let q = trace.shiftQuality, q.isFinite,
                                  abs(q - expectedQ) <= 1e-12,
                                  abs(rAfter - expectedAfter) <= 1e-12
                            else { return nil }
                            runningRating = expectedAfter
                        } else {
                            guard trace.shiftQuality == nil,
                                  abs(rAfter - runningRating) <= 1e-12
                            else { return nil }
                        }
                        shiftIndex += 1
                    }
                    guard let wEndRating = result.weeks[wIndex].endRating, wEndRating.isFinite,
                          abs(wEndRating - runningRating) <= 1e-12
                    else { return nil }
                }
                guard shiftIndex == result.shifts.count,
                      abs(finalRating - runningRating) <= 1e-12
                else { return nil }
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
