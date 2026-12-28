import Foundation

struct Shift:Equatable {
    let name:String, start:Int, duration:ClosedRange<Int>, wait:ClosedRange<Int>, speed:Int, fatigue:Double
    func farePercent(day:Int) -> Int {
        if day == 4 || day == 5 { return 100 } // Friday and Saturday
        return start == Shift.morning.start ? 95 : 90
    }
    static let morning = Shift(name:"Morning", start:7, duration:10...23, wait:2...6, speed:26, fatigue:42)
    static let evening = Shift(name:"Evening", start:16, duration:24...44, wait:4...10, speed:35, fatigue:65)
}
enum Rules {
    static let limit=480, recovery=48.0, rest=80.0
    static let price=6.50, consumption=8.0, base=7.0, rate=2.60
}
struct Ride:Equatable {
    let minutes:Int, wait:Int, tenths:Int, farePercent:Int
    var conditions:Conditions = .dry
    var km:Double { Double(tenths)/10 }
    var fullFare:Int { Int(((Rules.base + km*Rules.rate)*100).rounded()) }
    // Amounts in grosz. Round each charge half up before computing the next.
    var fare:Int {
        let weekdayFare = (fullFare * farePercent + 50) / 100
        return (weekdayFare * conditions.farePercent + 50) / 100
    }
    var fee:Int { (fare + 5) / 10 }
    var fuel:Int { Int((km*Rules.consumption*Rules.price).rounded()) }
    var time:Int { minutes+wait }
}
struct Entry:Identifiable, Equatable {
    let id:Int, week:Int, day:Int, end:Int, ride:Ride
}
struct Game:Equatable {
    let id=UUID()
    var weeks=[Summary]()
    var week:Int { min(weeks.count+1,4) }
    var finishedShifts:Int { weeks.count*5 + worked }
    var month:Summary { Summary(log, minutes:totalMinutes, energy:energy) }
    var current:Summary {
        Summary(log.filter{$0.week==week}, minutes:worked*Rules.limit+elapsed, energy:energy)
    }
    static let days=["Monday","Tuesday","Wednesday","Thursday","Friday","Saturday","Sunday"]
    var worked=0, off=0, elapsed=0, idle=0
    var energy=100.0
    var shift:Shift?, next:Ride?
    var log=[Entry]()
    var seed:UInt64
    let season:Season
    init(seed:UInt64 = .random(in:1...UInt64.max), season:Season = Season()) {
        self.seed=seed
        self.season=season
    }
    var today:Conditions { season.days[done ? 27 : weeks.count*7+day] }
    var day:Int { worked+off }
    var done:Bool { weeks.count==4 }
    var clock:Int { (shift?.start ?? 0)*60+elapsed }
    var totalMinutes:Int { finishedShifts*Rules.limit+elapsed }
    var revenue:Int { log.reduce(0){$0+$1.ride.fare} }
    var cost:Int { log.reduce(0){$0+$1.ride.fuel} }
    var fees:Int { log.reduce(0){$0+$1.ride.fee} }
    var net:Int { revenue-cost-fees }
    var distance:Double { Double(log.reduce(0){$0+$1.ride.tenths})/10 }
    mutating func draw(_ range:ClosedRange<Int>)->Int {
        seed=seed &* 6364136223846793005 &+ 1
        return range.lowerBound + Int(seed >> 32)%range.count
    }
    mutating func offer(){
        guard let s=shift else{return}
        let minutes=draw(s.duration)
        let conditions=today
        let ride=Ride(minutes:conditions.drivingMinutes(minutes), wait:draw(s.wait), tenths:Int((Double(minutes*s.speed)/6).rounded()), farePercent:s.farePercent(day:day), conditions:conditions)
        next = ride.time+elapsed <= Rules.limit ? ride : nil
    }
    mutating func start(_ s:Shift){
        guard !done, shift==nil else{return}
        if finishedShifts>0 { energy=min(100,energy+Rules.recovery) }
        shift=s
        offer()
    }
    mutating func skip(){
        guard !done, shift==nil, off<2 else{return}
        off+=1
        energy=min(100,energy+Rules.rest)
    }
    mutating func advance(_ minutes:Int, _ s:Shift){
        elapsed+=minutes
        energy=max(0,energy-s.fatigue*Double(minutes)/Double(Rules.limit))
    }
    mutating func drive(){
        guard let r=next, let s=shift else{return}
        advance(r.time,s)
        log.append(Entry(id:log.count+1,week:week,day:day,end:clock,ride:r))
        offer()
    }
    mutating func finish(){
        guard let s=shift else{return}
        let remaining=Rules.limit-elapsed
        idle+=remaining
        advance(remaining,s)
        worked+=1
        shift=nil
        next=nil
        elapsed=0
        if worked==5 {
            // Complete the calendar before taking the Sunday energy snapshot.
            while off<2 { skip() }
            let summary=current
            weeks.append(summary)
            worked=0
            off=0
        }
    }
    mutating func simulate(){
        guard shift != nil else { return }
        while next != nil { drive() }
        finish()
    }
    mutating func reset(){self=Game()}
}
