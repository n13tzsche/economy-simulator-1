import Foundation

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
struct Ride:Equatable {
    let minutes:Int, wait:Int, tenths:Int, farePercent:Int
    var conditions:Conditions = .dry
    private(set) var vehicle: Vehicle = .easy
    private(set) var surgePercent: Int = 0
    var km:Double { Double(tenths)/10 }
    var fullFare:Int { Int(((Rules.base + km*Rules.rate)*100).rounded()) }
    // Amounts in grosz. Round each charge half up before computing the next.
    var fare:Int {
        let weekdayFare = (fullFare * farePercent + 50) / 100
        let weatherFare = (weekdayFare * conditions.farePercent + 50) / 100
        let classFare = (weatherFare * vehicle.profile.percent + 50) / 100
        return (classFare * (100 + surgePercent) + 50) / 100
    }
    var fee:Int { (fare + 5) / 10 }
    var fuel:Int { Int((km*Rules.consumption*Rules.price).rounded()) }
    var time:Int { minutes+wait }
}
struct Entry:Identifiable, Equatable {
    let id:Int, week:Int, day:Int, end:Int, ride:Ride
}
enum Choice:String, Codable, CaseIterable {
    case morning="Morning", evening="Evening", off="Day off"
    var shift:Shift? {
        switch self {
        case .morning: return .morning
        case .evening: return .evening
        case .off: return nil
        }
    }
}
enum Vehicle: String, Codable, CaseIterable {
    case easy = "Easy", medium = "Medium", hard = "Hard"
    var profile: (model: String, tariff: String, percent: Int) {
        switch self {
        case .easy: return ("Toyota Yaris", "Basic", 100)
        case .medium: return ("Toyota Corolla", "Comfort", 105)
        case .hard: return ("Toyota Camry", "Premium", 110)
        }
    }

    static let rentalGrosz = 7000
    static let installmentGrosz = 200000

    func cost(days: Int, shifts: Int) -> Int {
        switch self {
        case .easy: return 0
        case .medium: return shifts * Self.rentalGrosz
        case .hard:
            let period = Rules.billingPeriodDays
            return (days * Self.installmentGrosz + period/2) / period
        }
    }
}

struct Game:Equatable {
    private(set) var vehicle: Vehicle = .easy
    var canSetVehicle: Bool { completed.isEmpty && canSetLifestyle }
    mutating func setVehicle(_ choice: Vehicle) {
        if canSetVehicle { vehicle = choice }
    }
    var plannedVehicleGrosz: Int {
        let remaining = done ? 0 : plan[day...].filter { $0 != .off }.count + (4-week)*5
        return vehicle.cost(days: Rules.billingPeriodDays, shifts: finishedShifts + remaining)
    }

    static let defaultPlan:[Choice]=[.morning,.morning,.morning,.morning,.morning,.off,.off]
    private(set) var plan=Game.defaultPlan
    private(set) var completed=[Choice]()
    private(set) var housing:Tier = .premium
    var canSetHousing:Bool { completed.isEmpty && canSetLifestyle }
    mutating func setHousing(_ tier:Tier) {
        if canSetHousing {housing=tier}
    }
    private(set) var lifestyles=Array(repeating:Lifestyle(),count:4)
    var lifestyle:Lifestyle { lifestyles[week-1] }
    var canSetLifestyle:Bool { !done && day==0 && shift==nil }
    mutating func setLifestyle(_ choice:Lifestyle) {
        guard canSetLifestyle else {return}
        // Carry the current choice forward until the next weekly edit.
        for i in (week-1)..<lifestyles.count { lifestyles[i]=choice }
    }
    var plannedCosts:Int {
        LivingCosts(days:Rules.billingPeriodDays,operatingNet:0,plans:lifestyles,housing:housing).totalLivingCostsGrosz
    }
    let forecast:[Weather]
    var planned:Int { plan.filter{$0 != .off}.count }
    func shownWeather(_ index:Int) -> Weather {
        let offset=(week-1)*7+index
        return done || index<=day ? season.days[offset].weather : forecast[offset]
    }
    func editable(_ index:Int) -> Bool {
        !done && plan.indices.contains(index) && (index>day || (index==day && shift==nil))
    }
    func canPlan(_ choice:Choice, on index:Int) -> Bool {
        editable(index) && (choice == .off || plan[index] != .off || planned<5)
    }
    mutating func setPlan(_ choice:Choice, on index:Int){
        guard canPlan(choice,on:index) else { return }
        plan[index]=choice
    }
    let id=UUID()
    var weeks=[Summary]()
    var week:Int { min(weeks.count+1,4) }
    var finishedShifts:Int { completed.filter{$0 != .off}.count }
    private(set) var traces=[ShiftTrace]()
    private(set) var fatigue=0.0
    private var startEnergy=100.0
    var month:Summary {
        Summary(log, minutes:totalMinutes, energy:energy, fatigue:fatigue, traces:traces, closedDays:completed.count, plans:lifestyles,housing:housing,vehicle:vehicle)
    }
    var current:Summary {
        let shifts=traces.filter{$0.week==week}
        return Summary(log.filter{$0.week==week}, minutes:shifts.reduce(elapsed){$0+$1.minutes},
                       energy:energy, fatigue:fatigue, traces:shifts, closedDays:done ? 7 : day, plans:[lifestyle],housing:housing,vehicle:vehicle)
    }
    static let days=["Monday","Tuesday","Wednesday","Thursday","Friday","Saturday","Sunday"]
    var worked=0, off=0, elapsed=0, idle=0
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
    func shownDemand(_ index: Int) -> String {
        if done || index <= day { return "\(demand.days[(week-1)*7+index])%" }
        let range=Demand.ranges[index]
        return "\(range.lowerBound)–\(range.upperBound)%"
    }
    let season:Season
    init(seed:UInt64 = .random(in:1...UInt64.max), season:Season = Season(), forecastSeed:UInt64 = .random(in:.min ... .max), demand:Demand = Demand()) {
        self.demand=demand
        forecast=Forecast.generate(for:season,seed:forecastSeed)
        self.seed=seed
        self.season=season
    }
    var today:Conditions { season.days[done ? 27 : weeks.count*7+day] }
    var day:Int { worked+off }
    var done:Bool { weeks.count==4 }
    var clock:Int { (shift?.start ?? 0)*60+elapsed }
    var totalMinutes:Int { traces.reduce(elapsed){$0+$1.minutes} }
    var revenue:Int { log.reduce(0){$0+$1.ride.fare} }
    var cost:Int { log.reduce(0){$0+$1.ride.fuel} }
    var fees:Int { log.reduce(0){$0+$1.ride.fee} }
    var net:Int { revenue-cost-fees }
    var distance:Double { Double(log.reduce(0){$0+$1.ride.tenths})/10 }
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
        offers.removeAll(keepingCapacity:true)
        for _ in 0..<3 {
            let minutes=draw(s.duration)
            offers.append(Ride(minutes:conditions.drivingMinutes(minutes), wait:Demand.wait(draw(s.wait), at:todayDemand),
                tenths:Int((Double(minutes*s.speed)/6).rounded()),
                farePercent:s.farePercent(day:day), conditions:conditions, vehicle:vehicle, surgePercent:todaySurge))
        }
        if firstAvailable == nil { finish() }
    }
    mutating func startToday(){
        guard !done, shift==nil, worked<5, let s=plan[day].shift else{return}
        startEnergy=energy
        shift=s
        if energy<=0 { finish(); return }
        offer()
    }
    mutating func simulateDay(){
        guard !done else {return}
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
        traces.append(ShiftTrace(week:week, day:day, shift:plan[day], minutes:elapsed,
            rides:log.reversed().prefix{$0.week==week && $0.day==day}.count, startEnergy:startEnergy,
            endEnergy:endEnergy, energyAfterSleep:energy, startFatigue:startFatigue,
            fatigueBeforeSleep:beforeSleep, fatigueAfterSleep:fatigue,
            reason:endEnergy==0 ? .exhausted : .limit))
        shift=nil
        offers.removeAll()
        elapsed=0
        closeDay()
    }
    private mutating func closeDay(){
        let choice=plan[day]
        completed.append(choice)
        if choice == .off { off+=1 } else { worked+=1 }
        if day==7 {
            let summary=current
            weeks.append(summary)
            worked=0
            off=0
            if !done { plan=Game.defaultPlan }
        }
    }
    mutating func simulate(){
        guard shift != nil else { return }
        while next != nil { drive() }
        finish()
    }
    mutating func reset(){self=Game()}
}
