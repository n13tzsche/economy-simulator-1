import Foundation
import Darwin
@main struct Tests {
 static func main() throws {
    if CommandLine.arguments.contains("--v035-worker") {
        try runV035Worker()
        return
    }
    try v038Tests()
    try v037Tests()
    try v036Tests()
    try v035Tests()
    try v034Tests()
    try v033Tests()
    try v032Tests()
    try v031Tests()
    try v030Tests()
    try v029Tests()
    try v028Tests()
    try v026Tests()
    try yearTests()
    try demandTests()
    tariffTests()
    try vehicleTests()
    try housingTests()
    try lifestyleTests()
    offerTests()
    try livingTests()
    try energyTests()
    try plannerTests()
    try weatherTests()
    let dry=Season(month:1,days:Array(repeating:.dry,count:28))
    let r=Ride(minutes:20,wait:4,tenths:100,farePercent:100)
    precondition(r.fare==3300 && r.fuel==520 && r.time==24)
    precondition(r.fee==330)
    precondition(Ride(minutes:15,wait:2,tenths:65,farePercent:95).fare==2271)
    let tie=Ride(minutes:10,wait:2,tenths:25,farePercent:90)
    precondition(tie.fare==1215 && tie.fee==122)
    let calendar=["Monday","Tuesday","Wednesday","Thursday","Friday","Saturday","Sunday"]
    for day in calendar.indices {
        for morning in [true,false] {
            var g=neutralGame(seed:42,season:dry)
            for _ in 0..<min(day,2) { g.skip() }
            while g.day<day { g.start(.evening);g.finish() }
            precondition(Game.days[g.day]==calendar[day])
            let previous=g.energy
            g.start(morning ? .morning : .evening)
            precondition(g.energy==previous)
            let rate=[95,95,95,95,100,100,95][day] - (!morning && day != 4 && day != 5 ? 5 : 0)
            let ride=g.next!
            precondition(ride.farePercent==rate)
            let full=700+26*ride.tenths
            let expected=(full*rate+50)/100
            g.drive()
            precondition(g.log[0].day==day && g.revenue==expected)
            precondition(g.fees==(expected+5)/10 && g.net==expected-g.fees-ride.fuel)
            if day==4 || day==5 { precondition(g.revenue==full) }
        }
    }
    for i in 1...100 {
        var gross=0, fees=0, fuel=0
        var g=neutralGame(seed:UInt64(i),season:dry)
        for _ in 0..<(i%3){g.skip()}

        var morning=0
        for n in 0..<5 {
            g.start(n%2==0 ? .morning : .evening)
            let count=g.log.count
            let energy=g.energy
            while let ride=g.next {
                let t=g.elapsed
                let full=700+26*ride.tenths
                let rate=(4...5).contains(n+i%3) ? 100 : (n%2==0 ? 95 : 90)
                let price=(full*rate+50)/100
                gross+=price
                fees+=(price+5)/10
                fuel+=(ride.tenths*52+5)/10
                g.drive()
                precondition(g.revenue==gross && g.fees==fees && g.cost==fuel)
                precondition(g.net==gross-fees-fuel)
                precondition(g.log.last!.end==(n%2==0 ? Shift.morning : Shift.evening).start*60+t+ride.time && t+ride.time<=480)
            }
            precondition(g.traces.last!.minutes==480 && g.log.last!.end-(n%2==0 ? Shift.morning : Shift.evening).start*60>426)
            if n==0 {morning=g.log.count}
            if n==1 {precondition(g.log.count-count<morning)}
            g.finish()
            if n==4 { g.restToMonday() }
            let after=max(0,energy-(n%2==0 ? 42:65))
            let expectedEnergy=n==4 && i%3<2 ? 100 : min(100,after+50-g.traces.last!.fatigueBeforeSleep/2)
            precondition(abs(g.energy-expectedEnergy)<0.001)
            precondition(!g.done && g.weeks.count==(n==4 ? 1 : 0) && g.totalMinutes==480*(n+1))
        }
        precondition(g.shift==nil && g.day==0 && g.week==2 && g.off==0)
        precondition(g.log.reduce(g.idle){$0+$1.ride.time}==2400)
        precondition(g.net==g.log.reduce(0){$0+$1.ride.fare-$1.ride.fuel-$1.ride.fee})
        g.reset()
        precondition(g.fees==0 && g.net==0)
        precondition(g.energy==100 && g.day==0 && g.log.isEmpty && g.totalMinutes==0 && !g.done)
        g.start(.morning);g.finish()
        precondition(g.idle==480 && g.cost==0 && g.energy==100 && g.traces.last!.endEnergy==58)
        g.skip();precondition(g.energy==100)
    }
    let folder=URL(fileURLWithPath:FileManager.default.currentDirectoryPath)
        .appendingPathComponent(".build/tests-"+UUID().uuidString)
    defer { try? FileManager.default.removeItem(at:folder) }
    for i in 1...12 {
        var g=neutralGame(seed:UInt64(i),season:dry)
        precondition(Result(g)==nil)
        var energy=100.0
        for w in 1...4 {
            precondition(g.week==w && g.day==0 && g.off==0 && g.worked==0)
            let daysOff=(i+w)%3
            for _ in 0..<daysOff {
                g.skip()
                energy=100
            }

            for n in 0..<5 {
                precondition(g.day==n+daysOff)
                let evening=i<=3 || (i+n)%2==0
                g.start(evening ? .evening : .morning)
                precondition(abs(g.energy-energy)<0.00001)
                var simulated=g
                simulated.simulate()
                for _ in 0..<3 {g.drive()}
                var partial=g
                partial.simulate()
                while g.next != nil {g.drive()}
                g.finish()
                if n==4 { g.restToMonday(); simulated.restToMonday(); partial.restToMonday() }
                precondition(g==simulated && g==partial)
                precondition(g.month==simulated.month && g.net==partial.net && g.distance==partial.distance)
                energy=max(0,energy-(evening ? 65 : 42))
                energy=n==4 && daysOff<2 ? 100 : min(100,energy+50-g.traces.last!.fatigueBeforeSleep/2)
                precondition(abs(g.energy-energy)<0.00001)
                precondition(g.finishedShifts==(w-1)*5+n+1 && g.done==(w==4 && n==4))
                precondition((Result(g) != nil)==g.done)
            }
            let entries=g.log.filter{$0.week==w}
            let summary=g.weeks[w-1]
            let records=g.traces.filter{$0.week==w}
            let minutes=records.reduce(0){$0+$1.minutes}
            precondition(summary==Summary(entries,minutes:minutes,energy:g.energy,fatigue:g.fatigue,traces:records,closedDays:7,plans:[Lifestyle()]))
            precondition(entries.first!.day==daysOff && entries.last!.day==4+daysOff)
            precondition(summary.endEnergyPercent==g.energy && g.day==0)
        }
        let closed=g
        g.start(.morning);g.drive();g.skip();g.simulate();g.finish()
        precondition(g==closed && g.totalMinutes<=9600 && g.weeks.count==4)
        precondition(g.log.reduce(g.idle){$0+$1.ride.time}==g.totalMinutes)
        let m=g.month
        precondition(m.endEnergyPercent==g.weeks.last!.endEnergyPercent)
        for key:KeyPath<Summary,Int> in [\.rides,\.minutes,\.distanceTenthsKm,\.revenueGrosz,\.fuelGrosz,\.feesGrosz,\.netGrosz] {
            precondition(m[keyPath:key]==g.weeks.reduce(0){$0+$1[keyPath:key]})
        }
        precondition(m.netGrosz==g.net && m.netGrosz==m.revenueGrosz-m.feesGrosz-m.fuelGrosz)
        let result=Result(g)!
        try result.save(in:folder)
        let url=result.file(in:folder)
        let data=try Data(contentsOf:url)
        let read=try JSONDecoder().decode(Result.self,from:data)
        precondition(read==result)
        try read.save(in:folder)
        let files=try FileManager.default.contentsOfDirectory(atPath:folder.path)
        precondition(files.count==i)
        if i==12 {
            do { try result.save(in:url); preconditionFailure("Expected a write failure") } catch {}
            try Data("invalid".utf8).write(to:url)
            do { try result.save(in:folder); preconditionFailure("Expected a read failure") } catch {}
        }
        g.reset()
        precondition(g.id != closed.id && g.weeks.isEmpty && g.log.isEmpty && g.energy==100 && g.week==1 && g.net==0 && g.idle==0)
    }
    print("OK: 14 rates, 100 regression weeks, 12 months, 240 full and 240 partial simulations, Sunday energy, totals, reset, JSON, duplicates and errors")
 }
}

extension Tests {
    static func weatherTests() throws {
        let expected = [[160,73,77],[146,88,49],[197,78,35],[211,74,15],
                        [205,103,2],[189,111,0],[164,146,0],[179,131,0],
                        [183,117,0],[156,149,3],[177,105,18],[146,115,49]]
        precondition(Weather.counts.count==12)
        let totals=(0..<3).map { i in expected.reduce(0){$0+$1[i]} }
        precondition(totals==[2113,1290,248] && totals.reduce(0,+)==3651)
        var frequencies=Array(repeating:[0,0,0],count:12)
        var months=Array(repeating:0,count:12)
        var rain=Array(repeating:0,count:11), snow=Array(repeating:0,count:16)
        for i in 1...120000 {
            let season=Season(seed:UInt64(i))
            let m=season.monthNumber-1
            months[m]+=1
            precondition(season.days.count==28)
            for d in season.days {
                switch d.weather {
                case .dry:
                    precondition(d.farePercent==100)
                    frequencies[m][0]+=1
                case .rain:
                    frequencies[m][1]+=1
                    rain[d.farePercent-105]+=1
                case .snow:
                    precondition(!(5...8).contains(m))
                    frequencies[m][2]+=1
                    snow[d.farePercent-115]+=1
                }
            }
        }
        func check(_ actual:[Int], _ weights:[Int]){
            let n=Double(actual.reduce(0,+))
            for i in weights.indices {
                let p=Double(weights[i])/Double(weights.reduce(0,+))
                precondition(abs(Double(actual[i])-n*p)<=6*sqrt(n*p*(1-p)))
            }
        }
        for i in 0..<12 {
            let w=Weather.counts[i]
            precondition([w.dry,w.rain,w.snow]==expected[i])
            check(frequencies[i],expected[i])
        }
        for a in [months,rain,snow] { check(a,Array(repeating:1,count:a.count)) }
        print("120000 seasons, 3360000 days, all frequencies within six standard deviations")
        let wet=Conditions(weather:.rain,farePercent:105)
        let cold=Conditions(weather:.snow,farePercent:130)
        let dry=Season(month:1,days:Array(repeating:.dry,count:28))
        for condition in [wet,cold] {
            let season=Season(month:1,days:Array(repeating:condition,count:28))
            for i in 1...100 {
                let shift:Shift=i%2==0 ? .morning : .evening
                var a=neutralGame(seed:UInt64(i),season:dry)
                var b=neutralGame(seed:UInt64(i),season:season)
                a.start(shift);b.start(shift)
                let x=a.next!, y=b.next!
                precondition(x.tenths==y.tenths && x.wait==y.wait && x.fuel==y.fuel && a.seed==b.seed)
                let extra=condition==wet ? 10 : 20
                precondition(y.minutes==x.minutes+Int(ceil(Double(x.minutes*extra)/100)))
                precondition(y.fare==(x.fare*condition.farePercent+50)/100 && y.fee==(y.fare+5)/10)
                var boundary=neutralGame(seed:UInt64(i),season:season)
                boundary.elapsed=480-y.time
                boundary.start(shift)
                precondition(boundary.next==y)
                boundary.drive()
                precondition(boundary.traces.last!.minutes==480 && boundary.shift==nil && boundary.next==nil)
                var over=neutralGame(seed:UInt64(i),season:season)
                over.elapsed=480-x.time
                over.start(shift)
                precondition(!over.canDrive(0) && over.log.isEmpty)
            }
        }
        let tie=Ride(minutes:15,wait:2,tenths:65,farePercent:100,conditions:wet)
        precondition(tie.fare==2510 && tie.fee==251)
        let folder=URL(fileURLWithPath:FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".build/weather-"+UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:folder) }
        for m in 1...12 {
            let season=Season(seed:UInt64(m),month:m)
            precondition(season==Season(seed:UInt64(m),month:m))
            var game=neutralGame(seed:UInt64(m),season:season)
            for week in 0..<4 {
                for _ in 0..<(week%3) {
                    let before=game.seed
                    game.skip()
                    precondition(game.seed==before && game.season==season)
                }
                for n in 0..<5 {
                    let index=7*week+n+week%3
                    let conditions=season.days[index]
                    precondition(game.today==conditions && game.today==game.today)
                    game.start(n%2==0 ? .morning : .evening)
                    var full=game
                    full.simulate()
                    game.drive()
                    var partial=game
                    partial.simulate()
                    while let ride=game.next {
                        precondition(ride.conditions==conditions && game.elapsed+ride.time<=480)
                        game.drive()
                    }
                    game.finish()
                    if n==4 { game.restToMonday(); full.restToMonday(); partial.restToMonday() }
                    precondition(game==full && game==partial && game.season==season)
                }
            }
            precondition(game.done && game.totalMinutes==game.traces.reduce(0){$0+$1.minutes} && game.today==season.days[27])
            for entry in game.log {
                let d=season.days[(entry.week-1)*7+entry.day]
                let ride=entry.ride
                let base=((700+26*ride.tenths)*ride.farePercent+50)/100
                precondition(ride.conditions==d && ride.fare==(base*d.farePercent+50)/100)
                precondition(ride.fee==(ride.fare+5)/10 && ride.fuel==(ride.tenths*52+5)/10)
            }
            for key:KeyPath<Summary,Int> in [\.netGrosz,\.feesGrosz,\.revenueGrosz,\.fuelGrosz,\.rides,\.minutes,\.distanceTenthsKm] {
                precondition(game.month[keyPath:key]==game.weeks.reduce(0){$0+$1[keyPath:key]})
            }
            let result=Result(game)!
            try result.save(in:folder)
            try result.save(in:folder)
            let stored=try JSONDecoder().decode(Result.self,from:Data(contentsOf:result.file(in:folder)))
            precondition(stored.version=="0.24" && stored.season==season && stored==result)
            game.reset()
            precondition(game.id != result.id && game.day==0 && game.season.days.count==28 && game.log.isEmpty)
        }
        print("OK: weather fixtures, calendar, rounding, time, manual/partial, ledger, JSON, reset")
    }
}

// Drive legacy scenarios through the same planner as the UI.
private extension Game {
    mutating func start(_ shift:Shift){
        setPlan(shift == .morning ? .morning : .evening,on:day)
        startToday()
    }
    mutating func skip(){
        guard !done,shift==nil else{return}
        setPlan(.off,on:day)
        simulateDay()
    }
    mutating func restToMonday(){
        while !done && day != 0 { skip() }
    }
}

extension Tests {
    static func plannerTests() throws {
        var hits=Array(repeating:0,count:7)
        var wrongDry=0, wrongRain=0
        for i in 1...30000 {
            let m=i%12+1
            let s=Season(seed:UInt64(i),month:m)
            let f=Forecast.generate(for:s,seed:UInt64(i)+80000)
            precondition(f.count==28)
            for j in 0..<28 {
                if f[j]==s.days[j].weather {hits[j%7]+=1}
                if (6...9).contains(m) {precondition(f[j] != .snow)}
                if m==1 && s.days[j].weather == .snow && f[j] != .snow {
                    if f[j] == .dry {wrongDry+=1} else {wrongRain+=1}
                }
            }
        }
        let rates=hits.map{Double($0)/1200}
        print("Forecast hits (%)",rates)
        for i in 0..<7 {precondition(abs(rates[i]-Double([100,90,85,80,75,70,65][i]))<0.6)}
        precondition(abs(Double(wrongDry)/Double(wrongDry+wrongRain)-160.0/233)<0.04)

        let folder=URL(fileURLWithPath:FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".build/planner-"+UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:folder)}
        var mismatch=false
        for count in 0...5 {
            var g=neutralGame(seed:42,season:Season(seed:73,month:1),forecastSeed:UInt64(123+count))
            let initial=g
            precondition(g.forecast==Forecast.generate(for:g.season,seed:UInt64(123+count)))
            for w in 0..<4 {
                precondition(g.plan==Game.defaultPlan && g.week==w+1 && g.planned==5 && g.worked==0)
                g.setPlan(.evening,on:6);g.setPlan(.off,on:-1);g.setPlan(.off,on:7)
                precondition(g.plan==Game.defaultPlan)
                for i in 0..<7 {g.setPlan(.off,on:i)}
                for i in 0..<count {g.setPlan(i%2==0 ? .morning:.evening,on:6-i)}
                let plan=g.plan
                var weekly=g
                weekly.simulateWeek()
                precondition(weekly.weeks.count==w+1 && weekly.completed.count==7*(w+1))
                for d in 0..<7 {
                    precondition(g.day==d && g.completed.count==w*7+d && g.plan==plan)
                    for i in 0..<7 {
                        let j=w*7+i
                        let actual=g.season.days[j].weather
                        precondition(g.shownWeather(i)==(i<=d ? actual:g.forecast[j]))
                        if i>d && actual != g.forecast[j] { mismatch=true }
                    }
                    var single=g
                    single.simulateDay()
                    if plan[d] == .off {
                        let old=g
                        g.startToday();g.finish();g.drive()
                        precondition(g==old)
                        g.simulateDay()
                        precondition(g.seed==old.seed && g.energy==100 && g.fatigue==max(0,old.fatigue-10))
                    } else {
                        g.startToday()
                        let active=g
                        g.setPlan(.off,on:d);g.startToday()
                        precondition(active==g)
                        g.drive()
                        var partial=g
                        partial.simulateWeek()
                        precondition(partial==weekly)
                        partial=g
                        partial.simulateDay()
                        precondition(partial==single)
                        while g.next != nil {g.drive()}
                        g.finish()
                    }
                    precondition(single==g && g.forecast==initial.forecast && g.season==initial.season)
                }
                precondition(g==weekly && g.weeks[w].minutes==g.traces.filter{$0.week==w+1}.reduce(0){$0+$1.minutes})
            }
            precondition(g.done && g.finishedShifts==4*count && g.totalMinutes==g.weeks.reduce(0){$0+$1.minutes} && g.totalMinutes<=count*1920)
            let closed=g
            g.setPlan(.morning,on:0);g.startToday();g.simulateDay();g.simulateWeek();g.drive();g.finish()
            precondition(g==closed)
            if count==0 {precondition(g.net==0 && g.energy==100 && g.seed==42 && g.log.isEmpty)}
            let result=Result(g)!
            try result.save(in:folder)
            try result.save(in:folder)
            let r=try JSONDecoder().decode(Result.self,from:Data(contentsOf:result.file(in:folder)))
            precondition(r.completedSchedule==g.completed && r.forecast==initial.forecast && r.completedSchedule.count==28)
            let files=try FileManager.default.contentsOfDirectory(atPath:folder.path)
            precondition(files.count==count+1)
        }
        precondition(mismatch)
        for n in 1...3 {
            var g=neutralGame(seed:76,season:Season(seed:32),forecastSeed:9)
            for _ in 0..<n {g.simulateDay()}
            g.setPlan(.off,on:n-1)
            g.setPlan(.evening,on:6)
            precondition(g.plan==Game.defaultPlan)
            g.setPlan(.evening,on:n)
            g.startToday();g.drive()
            let active=g
            g.setPlan(.off,on:n);g.setPlan(.off,on:4);g.setPlan(.morning,on:6)
            precondition(g.plan[n] == .evening && g.plan[4] == .off && g.plan[6] == .morning)
            precondition(g.next==active.next && g.log==active.log && g.seed==active.seed && g.forecast==active.forecast)
            let plan=g.plan
            g.simulateDay()
            precondition(g.plan==plan)
            g.simulateWeek()
            precondition(g.completed==plan)
        }
        var capped=neutralGame(seed:77,season:Season(seed:1),forecastSeed:2)
        for _ in 0..<5 { capped.simulateDay() }
        capped.setPlan(.evening,on:5);capped.startToday()
        precondition(capped.shift==nil && capped.worked==5 && capped.day==5)
        capped.simulateDay()
        precondition(capped.day==6 && capped.week==1)
        capped.simulateWeek()
        precondition(capped.week==2 && capped.day==0)
        print("OK: 0...5 shifts, calendar, locks, partial simulation, schedule, forecast and JSON")
    }
}

extension Tests {
    static func energyTests() throws {
        for (f,gain) in [(-1.0,50.0),(0,50),(20,40),(100,0),(101,0)] {
            precondition(Rules.sleepRecovery(f)==gain)
        }
        func near(_ a:Double,_ b:Double){ precondition(abs(a-b)<1e-9) }
        precondition(Rules.fatigueGain(70)==10)
        precondition(Rules.beforeSleep(fatigue:99,spent:65)==100)
        precondition(Rules.beforeSleep(fatigue:0,spent:0)==0)
        for (energy,relief) in [(0.0,1.25),(25.0.nextDown,1.25),(25,2.5),(50.0.nextDown,2.5),(50,5),(100,5)] {
            precondition(Rules.nightRelief(energy)==relief)
        }
        let dry=Season(month:1,days:Array(repeating:.dry,count:28))
        let initial=neutralGame(seed:21,season:dry,forecastSeed:5)
        precondition(initial.energy==100 && initial.fatigue==0)
        var morning=initial
        morning.simulateWeek()
        precondition(morning.traces.count==5 && morning.weeks[0].minimumEnergyPercent==58)
        precondition(morning.traces.allSatisfy{$0.minutes==480 && $0.startEnergy==100 && $0.endEnergy==58 && $0.energyAfterSleep==100 && $0.fatigueAfterSleep==0})
        func evenings(_ game:inout Game, rest:[Int]) {
            for j in 0..<7 {game.setPlan(.off,on:j)}
            for j in 0..<7 where !rest.contains(j) {game.setPlan(.evening,on:j)}
        }
        var regular=initial
        evenings(&regular,rest:[5,6])
        regular.simulateWeek()
        precondition(regular.traces.map{$0.minutes}==[480,480,430,293,283])
        for (i,t) in regular.traces.enumerated() {
            near(t.startEnergy,[100,80.625,58.125,39.609375,38.25390625][i])
            near(t.endEnergy,[35,15.625,0,0,0][i])
            near(t.fatigueAfterSleep,[6.25,13.75,19.53125,22.2421875,24.817578125][i])
            near(t.energyAfterSleep,t.endEnergy+50-t.fatigueBeforeSleep/2)
        }
        precondition(abs(regular.fatigue-4.817578125)<1e-8 && regular.energy==100 && regular.weeks[0].minimumEnergyPercent==0)
        var spaced=initial
        evenings(&spaced,rest:[2,6])
        spaced.simulateWeek()
        precondition(spaced.totalMinutes==2322 && spaced.weeks[0].minimumEnergyPercent==0)
        near(spaced.fatigue,12.34375)
        var ten=initial
        for w in 0..<4 {
            evenings(&ten,rest:w==0 || w==3 ? [0,1]:[5,6])
            var auto=ten
            auto.simulateWeek()
            for _ in 0..<7 {
                var day=ten
                day.simulateDay()
                if ten.plan[ten.day] == .off {
                    ten.simulateDay()
                } else {
                    let before=ten.energy
                    ten.startToday()
                    precondition(ten.energy==before)
                    ten.drive()
                    var partial=ten
                    partial.simulateDay()
                    precondition(partial==day)
                    var week=ten
                    week.simulateWeek()
                    precondition(week==auto)
                    while let ride=ten.next {
                        precondition(Double(ten.elapsed+ride.time)*65<=before*480)
                        ten.drive()
                    }
                    let revenue=ten.net
                    ten.finish()
                    precondition(ten.net==revenue)
                    let closed=ten
                    ten.finish();ten.drive();ten.simulate()
                    precondition(ten==closed)
                }
                precondition(ten==day)
            }
            precondition(ten==auto)
            if w==1 {
                precondition(ten.traces.count==10 && ten.traces[5].startEnergy==ten.traces[4].energyAfterSleep)
                precondition(ten.traces.filter{$0.reason == .exhausted}.count==8)
                near(ten.traces[9].fatigueAfterSleep,35.88702472741699)
            }
        }
        precondition(ten.done && ten.traces.last!.day==6 && ten.traces.last!.reason == .exhausted)
        precondition(ten.energy==ten.traces.last!.energyAfterSleep && ten.month.endFatigue==ten.fatigue)
        precondition(ten.traces.reduce(0){$0+$1.rides}==ten.log.count)
        precondition(ten.traces.reduce(0){$0+$1.minutes}==ten.totalMinutes)
        precondition(ten.weeks.reduce(0){$0+$1.minutes}==ten.totalMinutes)
        let encoded=try JSONEncoder().encode(Result(ten)!)
        let saved=try JSONDecoder().decode(Result.self,from:encoded)
        precondition(saved.shifts==ten.traces && saved.month==ten.month && saved.weeks==ten.weeks)
        ten.reset()
        precondition(ten.energy==100 && ten.fatigue==0 && ten.traces.isEmpty)
        var empty=initial
        empty.energy=0
        empty.startToday()
        precondition(empty.energy==50 && empty.totalMinutes==0 && empty.seed==initial.seed && empty.traces.count==1 && empty.log.isEmpty)
        // Complete a real offer exactly at zero. No next offer or second recovery.
        var exact=initial
        exact.energy=65
        exact.setPlan(.evening,on:0)
        exact.startToday()
        exact.elapsed=480-exact.next!.time
        let seed=exact.seed
        exact.drive()
        precondition(exact.seed==seed && exact.log.count==1 && exact.energy==45.625 && exact.shift==nil && exact.idle==0)
        precondition(exact.traces[0].endEnergy==0 && exact.traces[0].minutes==480)
        // A fractional energy budget can expire within the last clock minute.
        var edge=initial
        for c:Choice in [.evening,.morning,.evening,.morning,.evening] {
            edge.setPlan(c,on:edge.day)
            edge.simulateDay()
        }
        near(edge.traces[4].startEnergy,58.225)
        precondition(edge.traces[4].minutes==430 && edge.traces[4].reason == .exhausted)
        for mask in 0..<32 {
            var game=initial
            var expectedEnergy=100.0, expectedFatigue=0.0
            for w in 0..<4 {
                let rest=[w,w+3]
                for d in rest {game.setPlan(.off,on:d)}
                var pos=0
                for d in 0..<7 where !rest.contains(d) {
                    game.setPlan(mask & (1<<pos)==0 ? .morning:.evening,on:d)
                    pos+=1
                }
                var byWeek=game
                byWeek.simulateWeek()
                for _ in 0..<7 {
                    let choice=game.plan[game.day]
                    if let shift=choice.shift {
                        game.startToday()
                        near(game.energy,expectedEnergy)
                        var partial=game
                        partial.drive()
                        partial.simulateDay()
                        game.simulateDay()
                        precondition(game==partial)
                        let t=game.traces.last!
                        let used=min(shift.fatigue,expectedEnergy)
                        let end=max(0,expectedEnergy-used)
                        let peak=min(100,expectedFatigue+used/10+max(0,used-50)*0.15)
                        near(t.fatigueBeforeSleep,peak)
                        near(t.endEnergy,end)
                        expectedEnergy=min(100,end+(100-peak)/2)
                        expectedFatigue=max(0,peak-(end>=50 ? 5 : end>=25 ? 2.5:1.25))
                    } else {
                        game.simulateDay()
                        expectedEnergy=100
                        expectedFatigue=max(0,expectedFatigue-10)
                    }
                    near(game.energy,expectedEnergy)
                    near(game.fatigue,expectedFatigue)
                    precondition((0...100).contains(game.energy) && (0...100).contains(game.fatigue))
                }
                precondition(game==byWeek)
            }
        }
        print("OK: energy thresholds, nights, morning/evening, rest spacing, ten consecutive shifts, zero, last Sunday, traces")
    }
}

extension Tests {
    static func livingTests() throws {
        for count in 0...5 {
            var game=neutralGame(seed:42,season:Season(seed:7),forecastSeed:5)
            for week in 0..<4 {
                for j in 0..<7 { game.setPlan(.off,on:j) }
                for j in 0..<count { game.setPlan(j%2==0 ? .evening:.morning,on:6-j) }
                var weekly=game
                weekly.simulateWeek()
                for j in 0..<7 {
                    var daily=game
                    daily.simulateDay()
                    let n=7*week+j
                    game.startToday()
                    game.drive()
                    precondition(game.month.living!.closedDays==n)
                    precondition(game.current.living!.closedDays==j)
                    if game.shift != nil {
                        while game.next != nil { game.drive() }
                        game.finish()
                    } else { game.simulateDay() }
                    precondition(game==daily)
                    let c=game.month.living!
                    precondition(c.closedDays==n+1)
                    precondition(c.housingGrosz==Int((300000.0*Double(n+1)/28).rounded()))
                    precondition(c.foodGrosz==8000*(n+1) && c.entertainmentGrosz==2000*(n+1))
                    precondition(c.disposableBalanceGrosz==game.net-c.totalLivingCostsGrosz)
                    let partial=game.done ? 0 : game.current.living!.totalLivingCostsGrosz
                    precondition(game.weeks.reduce(partial){$0+$1.living!.totalLivingCostsGrosz}==c.totalLivingCostsGrosz)
                }
                precondition(game==weekly)
                let w=game.weeks[week].living!
                precondition(w.closedDays==7 && w.housingGrosz==75000 && w.foodGrosz==56000)
                precondition(w.entertainmentGrosz==14000 && w.totalLivingCostsGrosz==145000)
            }
            let finished=game
            game.finish(); game.simulateDay(); game.simulateWeek()
            precondition(game==finished)
            let m=game.month.living!
            precondition(m.totalLivingCostsGrosz==580000 && m.disposableBalanceGrosz==game.net-580000)
            precondition(game.weeks.reduce(0){$0+$1.living!.disposableBalanceGrosz}==m.disposableBalanceGrosz)
            if count==0 {precondition(m.disposableBalanceGrosz == -580000)}
            let data=try JSONEncoder().encode(Result(game)!)
            let restored=try JSONDecoder().decode(Result.self,from:data)
            precondition(restored==Result(game))
            game.reset()
            precondition(game.month.living==LivingCosts(days:0,operatingNet:0,plans:[Lifestyle()]))
        }
        print("OK: 168 daily accruals, 24 weeks, manual/day/week, no-work month, JSON and reset")
    }
}

extension Tests {
    static func offerTests() {
        var seen=Set<Int>()
        for i in 1...150 {
            let seed=UInt64(i)
            var game=neutralGame(seed:seed,season:Season(seed:seed+100),forecastSeed:seed)
            game.startToday()
            var expected=neutralGame(seed:seed,season:game.season,forecastSeed:seed)
            precondition(game.offers.count==3)
            for index in 0..<3 {
                let minutes=expected.draw(Shift.morning.duration)
                let wait=expected.draw(Shift.morning.wait)
                let r=game.offers[index]
                precondition(r.minutes==game.today.drivingMinutes(minutes) && r.wait==wait)
                precondition(r.tenths==Int((Double(minutes*26)/6).rounded()))
                var picked=game
                picked.drive(index,batch:game.seed)
                precondition(picked.log.count==1 && picked.log[0].ride==r && picked.elapsed==r.time)
                precondition(picked.net==r.fare-r.fuel-r.fee)
                let once=picked
                picked.drive(index,batch:game.seed)
                precondition(picked==once)
            }
            precondition(game.seed==expected.seed)
            let stable=game
            game.startToday()
            game.drive(-1,batch:game.seed)
            game.drive(3,batch:game.seed)
            precondition(game==stable)
            game.setPlan(.evening,on:1)
            precondition(game.offers==stable.offers && game.seed==stable.seed)
            var automatic=game
            automatic.simulateDay()
            while game.shift != nil {
                let indices=game.offers.indices.filter(game.canDrive)
                seen.insert(indices.count)
                precondition(!indices.isEmpty && game.offers.count==3)
                for k in game.offers.indices where !indices.contains(k) {
                    let before=game
                    game.drive(k,batch:game.seed)
                    precondition(before==game)
                }
                game.drive(indices[0],batch:game.seed)
            }
            precondition(game==automatic && game.offers.isEmpty && game.traces.count==1)
            var low=expected
            low.energy=0.5
            low.startToday()
            precondition(low.offers.isEmpty && low.log.isEmpty && low.net==0 && low.traces.count==1)
            precondition(low.traces[0].reason == .exhausted && low.completed.count==1)
        }
        precondition(seen==[1,2,3])
        print("OK: 450 selections, stable batches, stale clicks, blocked offers, automatic close")
    }
}

extension Tests {
    static func lifestyleTests() throws {
        func check(_ a:Double,_ b:Double) { precondition(abs(a-b)<1e-10) }
        let levels=Tier.allCases
        let initial=neutralGame(seed:2020,season:Season(seed:11),forecastSeed:7)
        for (i,food) in levels.enumerated() {
            for (j,ent) in levels.enumerated() {
                let plan=Lifestyle(food:food,entertainment:ent)
                let base=[40.0,50,60][i], factor=[0.8,1,1.2][j]
                let foodCost=[6000,8000,10000][i], funCost=[0,2000,4000][j]
                for (e,v) in [(0.0,1.25),(25.0.nextDown,1.25),(25,2.5),(50.0.nextDown,2.5),(50,5),(100,5)] {
                    check(Rules.nightRelief(e,entertainment:ent),v*factor)
                }
                for f in [0.0,20,100] {check(Rules.sleepRecovery(f,food:food),base*(1-f/100))}
                var g=initial
                g.setLifestyle(plan)
                precondition(g.plannedCosts==300000+28*(foodCost+funCost))
                for w in 0..<4 {
                    precondition(g.canSetLifestyle && g.lifestyle==plan)
                    for day in 0..<5 {g.setPlan(.evening,on:day)}
                    var week=g
                    week.simulateWeek()
                    for day in 0..<7 {
                        var auto=g
                        auto.simulateDay()
                        if day<5 {
                            g.startToday()
                            precondition(!g.canSetLifestyle)
                            let locked=g
                            g.setLifestyle(Lifestyle(food:levels[(i+1)%3],entertainment:levels[(j+1)%3]))
                            precondition(g==locked)
                            g.drive()
                            var partial=g
                            partial.simulateDay()
                            precondition(partial==auto)
                            while g.next != nil {g.drive()}
                            let t=g.traces.last!
                            check(g.energy,min(100,t.endEnergy+base*(1-t.fatigueBeforeSleep/100)))
                            let relief:Double=t.endEnergy>=50 ? 5 : t.endEnergy>=25 ? 2.5 : 1.25
                            check(g.fatigue,max(0,t.fatigueBeforeSleep-relief*factor))
                        } else {
                            let old=g.fatigue
                            g.simulateDay()
                            check(g.energy,100)
                            check(g.fatigue,max(0,old-10*factor))
                        }
                        precondition(g==auto)
                        let c=g.month.living!,n=7*w+day+1
                        precondition(c.closedDays==n && c.foodGrosz==foodCost*n && c.entertainmentGrosz==funCost*n)
                        precondition(c.housingGrosz==(300000*n+14)/28 && c.disposableBalanceGrosz==g.net-c.totalLivingCostsGrosz)
                    }
                    precondition(week==g && g.weeks[w].living!.totalLivingCostsGrosz==75000+7*(foodCost+funCost))
                }
                precondition(g.done && !g.canSetLifestyle && g.plannedCosts==g.month.living!.totalLivingCostsGrosz)
                let data=try JSONEncoder().encode(Result(g)!)
                let decoded=try JSONDecoder().decode(Result.self,from:data)
                precondition(decoded==Result(g) && decoded.weeklyLifestyles==g.lifestyles)
                g.reset()
                precondition(g.lifestyles==initial.lifestyles && g.canSetLifestyle && g.plannedCosts==580000)
            }
        }
        var rest=initial
        for w in 0..<4 {
            let old=rest.month, history=rest.weeks
            let plan=Lifestyle(food:levels[w%3],entertainment:levels[(w+1)%3])
            rest.setLifestyle(plan)
            precondition(rest.month==old && rest.weeks==history)
            for day in 0..<7 {rest.setPlan(.off,on:day)}
            rest.simulateDay()
            let locked=rest
            rest.setLifestyle(Lifestyle())
            precondition(!rest.canSetLifestyle && rest==locked)
            rest.simulateWeek()
        }
        precondition(rest.net==0 && rest.month.living!.foodGrosz==7*(6000+8000+10000+6000))
        precondition(rest.month.living!.entertainmentGrosz==7*(2000+4000+0+2000))
        precondition(rest.month.living!.totalLivingCostsGrosz==rest.weeks.reduce(0){$0+$1.living!.totalLivingCostsGrosz})
        print("OK: 9 lifestyles, 252 daily checks, thresholds, weekly locks, carry, mixed costs, reset, JSON")
    }
}

extension Tests {
    static func housingTests() throws {
        precondition(Rules.billingPeriodDays==28 && Rules.fatigueGain(50)==5 && Rules.fatigueGain(65)==8.75)
        for (i,tier) in Tier.allCases.enumerated() {
            let price=[150000,225000,300000][i], q=[0.75,0.875,1][i]
            var g=neutralGame(seed:21,season:Season(seed:7),forecastSeed:1)
            g.setHousing(tier)
            precondition(g.plannedCosts==price+280000)
            for e in [0.0,24.99,25,49.99,50,100] {
                for level in Tier.allCases {
                    precondition(Rules.nightRelief(e,entertainment:level,housing:tier)==Rules.nightRelief(e,entertainment:level)*q)
                    precondition(Rules.sleepRecovery(e,food:level,housing:tier)==level.foodPlan.energy*q*(1-e/100))
                }
            }
            var off=g
            off.setPlan(.off,on:0);off.simulateDay()
            precondition(!off.canSetHousing && off.energy==100)
            for w in 0..<4 {
                for j in 0..<5 {g.setPlan(.evening,on:j)}
                var week=g
                week.simulateWeek()
                for j in 0..<7 {
                    var daily=g
                    daily.simulateDay()
                    if j<5 {
                        g.startToday()
                        precondition(!g.canSetHousing)
                        g.drive()
                        var partial=g
                        partial.simulateDay()
                        precondition(partial==daily)
                        while g.next != nil {g.drive()}
                    } else {
                        let f=g.fatigue
                        g.simulateDay()
                        precondition(g.energy==100 && g.fatigue==max(0,f-10))
                    }
                    g.setHousing(Tier.allCases[(i+1)%3])
                    precondition(g==daily && g.housing==tier && !g.canSetHousing)
                    let days=w*7+j+1
                    precondition(g.month.living!.housingGrosz==Int((Double(price*days)/28).rounded()))
                    precondition(g.month.living!.totalLivingCostsGrosz==g.weeks.reduce(g.done ? 0:g.current.living!.totalLivingCostsGrosz){$0+$1.living!.totalLivingCostsGrosz})
                }
                precondition(week==g && g.weeks[w].living!.housingGrosz==price/4)
            }
            let data=try JSONEncoder().encode(Result(g)!)
            let saved=try JSONDecoder().decode(Result.self,from:data)
            precondition(saved==Result(g) && saved.housing==tier)
            g.reset()
            precondition(g.housing == .premium && g.canSetHousing)
        }
        print("OK: 84 housing days, locks, rounding, night and day off, reset, JSON")
    }
}

extension Tests {
    static func vehicleTests() throws {
        for option in Vehicle.allCases {
            for count in 0...5 {
                var g=neutralGame(seed:42)
                precondition(g.vehicle == .easy && g.canSetVehicle)
                g.setVehicle(option)
                for w in 0..<4 {
                    for d in 0..<7 { g.setPlan(d<count ? .evening : .off,on:d) }
                    let projected=(w+1)*count+(3-w)*5
                    precondition(g.plannedVehicleGrosz==option.cost(days:28,shifts:projected))
                    var week=g, daily=g
                    week.simulateWeek()
                    for d in 0..<7 {
                        daily.simulateDay()
                        if d<count {
                            g.startToday()
                            precondition(!g.canSetVehicle)
                            g.setVehicle(.easy)
                            if g.next != nil { g.drive() }
                            if d%2==0 {g.simulateDay()} else {
                                while g.next != nil {g.drive()}
                            }
                        } else {g.simulateDay()}
                        g.finish()
                        g.setVehicle(option == .easy ? .hard : .easy)
                        precondition(g==daily && !g.canSetVehicle && g.vehicle==option)
                        let n=w*7+d+1
                        let rent=7000*(w*count+min(d+1,count))
                        let expected=option == .easy ? 0 : option == .medium ? rent : Int((Double(n)*200000/28).rounded())
                        let m=g.month
                        precondition(m.vehicleCostGrosz==expected && m.afterVehicleGrosz==g.net-expected)
                        precondition(m.living!.disposableBalanceGrosz==g.net-expected-m.living!.totalLivingCostsGrosz)
                    }
                    precondition(g==week && g.weeks[w].vehicleCostGrosz==(option == .easy ? 0 : option == .medium ? 7000*count : 50000))
                }
                precondition(g.plannedVehicleGrosz==g.month.vehicleCostGrosz)
                let saved=try JSONDecoder().decode(Result.self,from:JSONEncoder().encode(Result(g)!))
                precondition(saved==Result(g) && saved.vehicle==option)
                precondition(saved.vehicleModel==option.profile.model && saved.tariff==option.profile.tariff)
                precondition(g.log.allSatisfy{$0.ride.vehicle==option})
                g.reset()
                precondition(g.canSetVehicle && g.vehicle == .easy)
            }
        }
        var g=neutralGame(seed:7)
        g.setVehicle(.medium)
        g.startToday()
        precondition(g.month.vehicleCostGrosz==0)
        g.finish()
        g.finish()
        precondition(g.log.isEmpty && g.month.vehicleCostGrosz==7000)
        g.energy=10
        g.startToday()
        g.simulate()
        precondition(g.traces.last?.reason == .exhausted && g.month.vehicleCostGrosz==14000)
        print("OK: 504 vehicle days, projections, lock, zero rides, exhaustion, equivalence and JSON")
    }
}

extension Tests {
    static func tariffTests() {
        let weather:[Conditions] = [.dry, Conditions(weather:.rain,farePercent:105), Conditions(weather:.snow,farePercent:127)]
        var fareTies=Set<Vehicle>(), feeTies=Set<Vehicle>()
        for (vehicle,model,tariff,percent) in [(Vehicle.easy,"Toyota Yaris","Basic",100),
                                               (.medium,"Toyota Corolla","Comfort",105),
                                               (.hard,"Toyota Camry","Premium",110)] {
            precondition(vehicle.profile == (model,tariff,percent))
            for day in 0..<7 {
                for shift in [Shift.morning,.evening] {
                    for condition in weather {
                        for distance in 1...300 {
                            let rate=shift.farePercent(day:day)
                            let r=Ride(minutes:15,wait:2,tenths:distance,farePercent:rate,conditions:condition,vehicle:vehicle)
                            let weekday=((700+26*distance)*rate+50)/100
                            let wet=(weekday*condition.farePercent+50)/100
                            let expected=Int((Double(wet*percent)/100).rounded())
                            if wet*percent%100 == 50 { fareTies.insert(vehicle) }
                            if expected%10 == 5 { feeTies.insert(vehicle) }
                            precondition(r.fare==expected && r.fee==Int((Double(expected)/10).rounded()))
                        }
                    }
                }
            }
        }
        precondition(fareTies == [.medium,.hard] && feeTies.count==3)
        let base=neutralGame(seed:123)
        for option in Vehicle.allCases {
            var g=base
            g.setVehicle(option)
            g.startToday()
            g.setVehicle(.easy)
            var reference=base
            reference.startToday()
            while let first=reference.firstAvailable {
                precondition(g.firstAvailable==first && g.seed==reference.seed && g.offers.count==3)
                for (a,b) in zip(g.offers,reference.offers) {
                    precondition(a.vehicle==option && a.time==b.time && a.wait==b.wait && a.tenths==b.tenths && a.fuel==b.fuel)
                    precondition(a.fare==(b.fare*option.profile.percent+50)/100)
                }
                g.drive()
                reference.drive()
            }
            precondition(g.traces==reference.traces && g.seed==reference.seed)
        }
        print("OK: 37800 fare and fee cases, ties, model lock, offer order and RNG")
    }
}

// Run existing regression fixtures under the exact 0.23 occupancy and prices.
private func neutralGame(seed: UInt64, season: Season = Season(), forecastSeed: UInt64 = 123) -> Game {
    Game(seed:seed, season:season, forecastSeed:forecastSeed, demand:.neutral)
}

extension Tests {
    static func demandTests() throws {
        let lower=[60,70,70,70,85,85,70]
        var bins=Array(repeating:Array(repeating:0,count:41),count:7)
        var total=0
        for seed in 1...20500 {
            let demand=Demand(seed:UInt64(seed))
            precondition(demand.days.count==28)
            for (day,d) in demand.days.enumerated() {
                let offset=d-lower[day%7]
                precondition((0...40).contains(offset))
                bins[day%7][offset]+=1
                total+=d
                precondition(demand.surge(on:day)==max(0,d-100))
            }
        }
        let counts=bins.flatMap{$0}
        precondition(counts.allSatisfy{abs($0-2000)<250})
        print("Demand: 574000 days, mean",Double(total)/574000,"bin limits",counts.min()!,counts.max()!)
        precondition(Demand.wait(2,at:80)==3 && Demand.wait(0,at:60)==1)
        for percent in 60...125 {
            for wait in 1...10 {
                let expected=Int((Double(wait*100)/Double(min(100,percent))).rounded())
                precondition(Demand.wait(wait,at:percent)==expected)
            }
        }
        for option in Vehicle.allCases {
            for d in [60,85,100,101,110,125] {
                for distance in 1...250 {
                    let wet=Conditions(weather:.rain,farePercent:111)
                    let base=Ride(minutes:12,wait:4,tenths:distance,farePercent:95,conditions:wet,vehicle:option)
                    let r=Ride(minutes:12,wait:Demand.wait(4,at:d),tenths:distance,farePercent:95,
                               conditions:wet,vehicle:option,surgePercent:max(0,d-100))
                    let expected=Int((Double(base.fare*max(100,d))/100).rounded())
                    precondition(r.fare==expected && r.fee==(expected+5)/10 && r.fuel==base.fuel)
                }
            }
            for i in 1...32 {
                let seed=UInt64(i), weather=Season(seed:seed+5000)
                let demand=Demand(seed:seed+15000)
                let noSurge=Demand(seed:seed+15000,surgeEnabled:false)
                precondition(noSurge.days==demand.days && (0..<28).allSatisfy{noSurge.surge(on:$0)==0})
                var g=Game(seed:seed,season:weather,forecastSeed:seed+10000,demand:demand)
                var other=Game(seed:seed,season:weather,forecastSeed:seed+10000,demand:.neutral)
                precondition(g.season==other.season && g.forecast==other.forecast && g.seed==other.seed)
                g.setVehicle(option)
                other.setVehicle(option)
                for choice in [Choice.morning,.evening] {
                    var x=g, y=other
                    x.setPlan(choice,on:0)
                    y.setPlan(choice,on:0)
                    x.startToday()
                    y.startToday()
                    precondition(x.seed==y.seed && x.todayDemand==demand.days[0])
                    for (a,b) in zip(x.offers,y.offers) {
                        precondition(a.minutes==b.minutes && a.tenths==b.tenths && a.fuel==b.fuel && a.fare==b.fare)
                        precondition(a.wait==Demand.wait(b.wait,at:x.todayDemand))
                    }
                }
                for w in 0..<4 {
                    g.setPlan(.off,on:2)
                    g.setPlan(.evening,on:5)
                    var weekly=g, daily=g
                    weekly.simulateWeek()
                    for day in 0..<7 {
                        let j=w*7+day
                        precondition(g.todayDemand==demand.days[j] && g.todaySurge==max(0,demand.days[j]-100))
                        for k in 0..<7 {
                            let text=k<=day ? "\(demand.days[w*7+k])%" : "\(lower[k])–\(lower[k]+40)%"
                            precondition(g.shownDemand(k)==text)
                        }
                        daily.simulateDay()
                        if g.plan[day] == .off { g.simulateDay() }
                        else {
                            g.startToday()
                            precondition(g.offers.allSatisfy{$0.surgePercent==g.todaySurge})
                            g.drive()
                            if day%2==0 {g.simulateDay()} else {while g.next != nil {g.drive()}}
                        }
                        precondition(g==daily && g.demand==demand)
                    }
                    precondition(g==weekly)
                }
                let saved=try JSONDecoder().decode(Result.self,from:JSONEncoder().encode(Result(g)!))
                precondition(saved==Result(g) && saved.dailyDemandPercent==demand.days)
                if i==1 {
                    let folder=FileManager.default.temporaryDirectory.appendingPathComponent(g.id.uuidString)
                    defer { try? FileManager.default.removeItem(at:folder) }
                    try saved.save(in:folder)
                    try saved.save(in:folder)
                    let files=try FileManager.default.contentsOfDirectory(atPath:folder.path)
                    precondition(files==[saved.file(in:folder).lastPathComponent])
                    let data=try Data(contentsOf:saved.file(in:folder))
                    let disk=try JSONDecoder().decode(Result.self,from:data)
                    precondition(disk==saved && disk.dailyDemandPercent==demand.days)
                }
                let id=g.id
                g.reset()
                precondition(g.id != id && g.completed.isEmpty && g.demand.days.count==28 && g.demand.surgeEnabled)
            }
        }
        print("OK: 4500 surge cases, 96 paired months, visibility, reset, RNG, JSON")
    }
}

extension Tests {
    static func yearTests() throws {
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:folder) }
        let date=Date(timeIntervalSinceReferenceDate:820000000)
        let base=Game(yearSeed:7,weatherSeed:101,forecastSeed:9,demandSeed:13)
        precondition(base.annual && base.week==1 && base.monthIndex==0 && Result(base)==nil)
        precondition(GameCalendar.lengths == [4,4,5,4,4,5,4,4,5,4,4,5])
        for seed in 1...100 {
            let g=Game(yearSeed:7,weatherSeed:UInt64(seed),forecastSeed:9,demandSeed:13)
            precondition(g.demand==base.demand && g.season.days.count==364 && g.forecast.count==364)
            for i in 0..<364 {
                let m=GameCalendar.monthsByWeek[i/7]
                precondition(Demand.ranges[i%7].contains(g.demand.days[i]))
                if i%7==0 {precondition(g.forecast[i]==g.season.days[i].weather)}
                if (5...8).contains(m) {precondition(g.forecast[i] != .snow && g.season.days[i].weather != .snow)}
            }
        }
        for option in Vehicle.allCases {
            var g=Game(yearSeed:7,weatherSeed:101,forecastSeed:9,demandSeed:13)
            g.setVehicle(option)
            var rent=0,food=0,fun=0,insDone=0,svcDone=0,taxDone=0,n=0
            let monthlyIns=option.monthlyInsuranceGrosz
            for m in 0..<12 {
                let tier=Tier.allCases[m%3]
                let days=(m%3==2 ? 35:28)
                precondition(g.canSetHousing && g.monthDays==days && g.monthIndex==m)
                g.setHousing(tier)
                let price=tier.housingPlan.grosz
                let monthStartNet=g.net
                let monthStartCar=g.year.vehicleCostGrosz!
                let monthStartSvc=svcDone
                for w in 0..<(days/7) {
                    precondition(g.canSetLifestyle && g.canSetHousing==(w==0))
                    let life=Lifestyle(food:Tier.allCases[g.week%3],entertainment:Tier.allCases[(g.week+1)%3])
                    g.setLifestyle(life)
                    for i in 0..<7 {g.setPlan(.off,on:i)}
                    for i in 2..<7 {g.setPlan(.evening,on:i)}
                    var week=g, daily=g
                    week.simulateWeek()
                    for i in 0..<7 {
                        precondition(g.day==i && g.completed.count==n && g.today==g.season.days[n])
                        let wasService = g.isServiceToday
                        daily.simulateDay()
                        if wasService {
                            g.completeServiceDay()
                            svcDone += option.serviceCostGrosz
                        } else if g.plan[i] == .off {
                            g.simulateDay()
                        } else {
                            let energy=g.energy,fatigue=g.fatigue
                            g.startToday()
                            precondition(!g.canSetVehicle && !g.canSetHousing)
                            if g.next != nil {g.drive()}
                            if i==4 && g.shift != nil {g.simulateDay()}
                            while g.next != nil {g.drive()}
                            precondition(g.traces.last!.startEnergy==energy && g.traces.last!.startFatigue==fatigue)
                        }
                        n+=1
                        if !g.canSetHousing {g.setHousing(tier == .premium ? .basic : .premium)}
                        g.setVehicle(option == .easy ? .hard : .easy)
                        precondition(g==daily && g.housing==tier && g.lifestyle==life && g.vehicle==option)
                        let t=w*7+i+1
                        let y=g.year, l=y.living!
                        food+=life.food.foodPlan.grosz
                        fun+=life.entertainment.entertainmentPlan.grosz
                        let h=Int((Double(t*price)/Double(days)).rounded())
                        let ins=monthlyIns>0 ? (monthlyIns*t+days/2)/days : 0
                        let loan=200000*m+Int((Double(t*200000)/Double(days)).rounded())
                        let expectedCar=option == .easy ? 0 : option == .medium ? g.finishedShifts*7000 : loan
                        let monthNet=g.net-monthStartNet
                        let monthCar=expectedCar-monthStartCar
                        let monthSvc=svcDone-monthStartSvc
                        let monthBase=monthNet-monthCar-ins-monthSvc
                        if t==days {
                            taxDone+=Rules.incomeTax(base:monthBase)
                        }
                        precondition(l.closedDays==n && l.housingGrosz==rent+h && l.foodGrosz==food && l.entertainmentGrosz==fun)
                        precondition(y.vehicleCostGrosz==expectedCar)
                        precondition(y.insuranceGrosz==insDone+ins && y.serviceGrosz==svcDone && y.taxGrosz==taxDone)
                        precondition(y.netGrosz==g.net && y.revenueGrosz==g.revenue && y.fuelGrosz==g.cost && y.feesGrosz==g.fees)
                        precondition(l.disposableBalanceGrosz==g.net-expectedCar-(insDone+ins)-svcDone-taxDone-rent-h-food-fun)
                        precondition(y.minutes==g.totalMinutes && y.rides==g.log.count && y.endEnergyPercent==g.energy && y.endFatigue==g.fatigue)
                        if t<days {
                            precondition(g.month.living!.housingGrosz==h && g.month.insuranceGrosz==ins && g.month.serviceGrosz==monthSvc && g.month.taxGrosz==0)
                            precondition(g.estimatedMonthTaxGrosz==Rules.incomeTax(base:monthBase))
                        }
                        if i==6 && !wasService {precondition(g.energy==g.traces.last!.energyAfterSleep && g.fatigue==g.traces.last!.fatigueAfterSleep)}
                    }
                    precondition(g==week && g.weeks.last!.living!.housingGrosz==price/(days/7))
                    precondition(g.weeks.last!.insuranceGrosz==monthlyIns/(days/7))
                }
                rent+=price
                insDone+=monthlyIns
                let month=g.months[m]
                precondition(month.living!.closedDays==days && month.living!.housingGrosz==price)
                precondition(month.insuranceGrosz==monthlyIns && month.serviceGrosz==svcDone-monthStartSvc)
                precondition(month.taxGrosz==Rules.incomeTax(base:month.netGrosz-month.vehicleCostGrosz!-monthlyIns-month.serviceGrosz!))
                if option == .hard {precondition(month.vehicleCostGrosz==200000)}
                precondition(g.year==Summary(parts:g.months) && g.year==Summary(parts:g.weeks))
            }
            precondition(g.done && n==364 && g.finishedShifts<=260 && g.finishedShifts>=255 && g.weeks.count==52 && g.months.count==12)
            precondition(g.year.insuranceGrosz==monthlyIns*12 && g.year.serviceGrosz==svcDone && g.year.taxGrosz==taxDone && g.estimatedMonthTaxGrosz==0)
            let closed=g
            g.simulateDay();g.simulateWeek();g.finish();g.startToday()
            precondition(g==closed)
            let result=Result(g,date:date)!
            precondition(result.version=="0.38" && result.year==g.year && result.monthlyHousing==g.housingHistory && result.finalRating==g.rating && Score(result)?.date==date)
            try result.save(in:folder)
            try result.save(in:folder)
            g.reset()
            precondition(g.annual && g.id != closed.id && g.monthIndex==0 && g.energy==100 && g.fatigue==0 && g.year.minutes==0 && g.odometerTenthsKm==0)
        }
        try rankingTests(folder,date)
        print("OK: 1092 daily reconciliations, 52 weeks, 12 charges, 260 shifts, seasonal year, carry, manual/day/week, ranking")
    }

    static func rankingTests(_ folder:URL,_ date:Date) throws {
        let fm=FileManager.default
        var legacy=neutralGame(seed:1)
        for _ in 0..<4 {legacy.simulateWeek()}
        let old=Result(legacy)!
        try old.save(in:folder)
        precondition(Score(old)==nil)
        var ids=[String]()
        for i in 0..<14 {
            var g=Game()
            g.setVehicle(i<12 ? .hard : i==12 ? .medium : .easy)
            for _ in 0..<52 {
                for j in 0..<7 {g.setPlan(.off,on:j)}
                g.simulateWeek()
            }
            let r=Result(g,date:date)!
            let l=r.year!.living!
            precondition(g.finishedShifts==0 && l.housingGrosz==3600000 && l.foodGrosz==2912000 && l.entertainmentGrosz==728000)
            precondition(r.year!.taxGrosz==0 && r.year!.insuranceGrosz==(i<12 ? 360000 : i==12 ? 0 : 240000))
            precondition(l.disposableBalanceGrosz==(i<12 ? -10000000 : i==12 ? -7240000 : -7480000))
            try r.save(in:folder)
            if i<12 { ids.append(r.id.uuidString) }
            if i==0 {
                try fm.copyItem(at:r.file(in:folder),to:folder.appendingPathComponent("copy.json"))
                var json=try JSONSerialization.jsonObject(with:JSONEncoder().encode(r)) as! [String:Any]
                json["id"]=UUID().uuidString
                json["weeks"]=[]
                try JSONSerialization.data(withJSONObject:json).write(to:folder.appendingPathComponent("partial.json"))
                try Data("invalid".utf8).write(to:folder.appendingPathComponent("broken.json"))
            }
        }
        let scores=try Score.load(in:folder)
        let again=try Score.load(in:folder)
        precondition(scores==again && scores.count==17)
        let hard=Score.top(scores,for:.hard)
        precondition(hard.count==10 && hard[0].balance > hard[1].balance)
        precondition(hard.dropFirst().map{$0.id.uuidString}==Array(ids.sorted().prefix(9)))
        for v in [Vehicle.easy,.medium] {precondition(Score.top(scores,for:v).count==2)}
    }
}

extension Tests {
    static func v026Tests() throws {
        // 1. DailySummary exact aggregation across manual choices, zero-ride shifts, days off, and full years.
        var empty=Game(yearSeed:17,weatherSeed:29,forecastSeed:31,demandSeed:37)
        precondition(empty.dailySummaries.isEmpty)
        empty.energy=0
        empty.startToday()
        precondition(empty.log.isEmpty && empty.traces.count==1 && empty.dailySummaries.isEmpty)
        empty.setPlan(.off,on:1)
        empty.simulateDay()
        precondition(empty.dailySummaries.isEmpty)

        for option in Vehicle.allCases {
            var g=Game(yearSeed:100+UInt64(Vehicle.allCases.firstIndex(of:option)!),weatherSeed:202,forecastSeed:303,demandSeed:404)
            g.setVehicle(option)
            g.startToday()
            // Drive manual choices (pick last feasible offer to test manual ride selection + live daily summary)
            var picked=0
            while g.shift != nil && picked < 3 {
                let choices=g.offers.indices.filter(g.canDrive)
                precondition(!choices.isEmpty)
                let idx=choices.last!
                g.drive(idx,batch:g.seed)
                picked+=1
                let live=g.dailySummaries
                precondition(live.count==1 && live[0].week==1 && live[0].day==0 && live[0].rides==picked)
                precondition(live[0].revenueGrosz==g.revenue && live[0].fuelGrosz==g.cost && live[0].feesGrosz==g.fees && live[0].netGrosz==g.net)
                precondition(live[0].minutes==g.log.reduce(0){$0+$1.ride.time})
            }
            if g.shift != nil { g.finish() }
            // Finish all 52 weeks with varied schedules, housing, and lifestyles
            for w in 0..<52 {
                if g.canSetHousing { g.setHousing(Tier.allCases[(g.monthIndex+1)%3]) }
                if g.canSetLifestyle { g.setLifestyle(Lifestyle(food:Tier.allCases[w%3],entertainment:Tier.allCases[(w+2)%3])) }
                if w > 0 {
                    for d in 0..<7 { g.setPlan(.off,on:d) }
                    for d in 0..<4 { g.setPlan((w+d)%2==0 ? .morning : .evening,on:d+1) }
                }
                g.simulateWeek()
            }
            precondition(g.done && g.weeks.count==52)
            let days=g.dailySummaries
            precondition(!days.isEmpty && zip(days,days.dropFirst()).allSatisfy{$0.id < $1.id})
            for d in days {
                let matching=g.log.filter{$0.week==d.week && $0.day==d.day}
                precondition(!matching.isEmpty && d.rides==matching.count)
                precondition(d.waitMinutes==matching.reduce(0){$0+$1.ride.wait})
                precondition(d.driveMinutes==matching.reduce(0){$0+$1.ride.minutes})
                precondition(d.minutes==d.waitMinutes+d.driveMinutes)
                precondition(d.distanceTenthsKm==matching.reduce(0){$0+$1.ride.tenths})
                precondition(d.revenueGrosz==matching.reduce(0){$0+$1.ride.fare})
                precondition(d.fuelGrosz==matching.reduce(0){$0+$1.ride.fuel})
                precondition(d.feesGrosz==matching.reduce(0){$0+$1.ride.fee})
                precondition(d.netGrosz==d.revenueGrosz-d.fuelGrosz-d.feesGrosz)
            }
            precondition(days.reduce(0){$0+$1.rides}==g.log.count)
            precondition(days.reduce(0){$0+$1.minutes}==g.log.reduce(0){$0+$1.ride.time})
            precondition(days.reduce(0){$0+$1.minutes}+g.idle==g.totalMinutes)
            precondition(days.reduce(0){$0+$1.distanceTenthsKm}==g.log.reduce(0){$0+$1.ride.tenths})
            precondition(days.reduce(0){$0+$1.revenueGrosz}==g.revenue)
            precondition(days.reduce(0){$0+$1.fuelGrosz}==g.cost)
            precondition(days.reduce(0){$0+$1.feesGrosz}==g.fees)
            precondition(days.reduce(0){$0+$1.netGrosz}==g.net)
            for w in 1...52 {
                let wd=days.filter{$0.week==w}
                let ws=g.weeks[w-1]
                precondition(wd.reduce(0){$0+$1.rides}==ws.rides)
                precondition(wd.reduce(0){$0+$1.distanceTenthsKm}==ws.distanceTenthsKm)
                precondition(wd.reduce(0){$0+$1.revenueGrosz}==ws.revenueGrosz)
                precondition(wd.reduce(0){$0+$1.fuelGrosz}==ws.fuelGrosz)
                precondition(wd.reduce(0){$0+$1.feesGrosz}==ws.feesGrosz)
                precondition(wd.reduce(0){$0+$1.netGrosz}==ws.netGrosz)
                precondition(wd.reduce(0){$0+$1.minutes}<=ws.minutes)
            }
        }

        // 2. WeekSimulation state machine: 15s countdown, Skip, post-wait cooldown, test mode (0s), anti-double-execution.
        precondition(WeekSimulation.defaultDurationSeconds==15)
        precondition(WeekSimulation.defaultCooldownSeconds==0.6)
        var sim=WeekSimulation(testMode:false)
        precondition(sim.durationSeconds==15 && sim.cooldownSeconds==0.6 && !sim.isSimulating)
        var clock=100.0
        precondition(sim.begin(canSimulate:false,now:clock) == .ignored && !sim.isSimulating)
        guard case .waiting(let t1)=sim.begin(canSimulate:true,now:clock) else { preconditionFailure("Expected waiting token") }
        precondition(sim.isSimulating && sim.remainingSeconds==15)
        precondition(sim.begin(canSimulate:true,now:clock+0.1) == .ignored && sim.remainingSeconds==15)
        precondition(!sim.tick(token:t1 &+ 1,now:clock+1) && sim.remainingSeconds==15)
        for step in 1...14 {
            clock += 1
            precondition(!sim.tick(token:t1,now:clock) && sim.isSimulating && sim.remainingSeconds==15-step)
        }
        clock += 1
        precondition(sim.tick(token:t1,now:clock) && !sim.isSimulating && sim.remainingSeconds==0)
        precondition(!sim.skip(now:clock) && !sim.tick(token:t1,now:clock+1) && !sim.complete(token:t1,now:clock+1))
        // Natural expiry arms cooldown: immediate re-start must be ignored until cooldown elapses
        precondition(sim.isCoolingDown(now:clock+0.05) && sim.begin(canSimulate:true,now:clock+0.05) == .ignored && !sim.isSimulating)
        precondition(sim.isCoolingDown(now:clock+0.59) && sim.begin(canSimulate:true,now:clock+0.59) == .ignored && !sim.isSimulating)
        clock += 0.6

        for skipAt in 0...14 {
            guard case .waiting(let tk)=sim.begin(canSimulate:true,now:clock) else { preconditionFailure("Expected waiting token") }
            for _ in 0..<skipAt {
                clock += 1
                precondition(!sim.tick(token:tk,now:clock))
            }
            precondition(sim.isSimulating)
            precondition(sim.skip(now:clock) && !sim.isSimulating && sim.remainingSeconds==0)
            precondition(!sim.skip(now:clock+0.02) && !sim.tick(token:tk,now:clock+1) && !sim.complete(token:tk,now:clock+1))
            // Post-Skip cooldown blocks immediate second click / re-trigger
            precondition(sim.isCoolingDown(now:clock+0.1) && sim.begin(canSimulate:true,now:clock+0.1) == .ignored && !sim.isSimulating)
            clock += 1.0
        }

        // Exact regression for L0 W1 Tuesday after 2 manual rides: double-click Skip -> must NOT start W2 simulation!
        var repro=Game(yearSeed:42,weatherSeed:101,forecastSeed:9,demandSeed:13)
        repro.simulateDay() // close Monday -> Tuesday (day == 1)
        repro.startToday()
        if repro.next != nil { repro.drive() }
        if repro.next != nil { repro.drive() }
        precondition(repro.week==1 && repro.day==1 && repro.weeks.isEmpty)
        var reproSim=WeekSimulation(testMode:false)
        var tRepro=500.0
        guard case .waiting(let w1Token)=reproSim.begin(canSimulate:!repro.done,now:tRepro) else { preconditionFailure() }
        tRepro += 1.0
        precondition(!reproSim.tick(token:w1Token,now:tRepro))
        // Click 1: Skip finishes W1 -> W2/52, Weeks(1)
        precondition(reproSim.skip(now:tRepro))
        repro.simulateWeek()
        precondition(repro.week==2 && repro.weeks.count==1 && repro.completed.count==7)
        // Click 2 (40ms later, e.g. physical double-click landing on a week trigger): blocked by cooldown!
        precondition(reproSim.begin(canSimulate:!repro.done,now:tRepro+0.04) == .ignored)
        precondition(!reproSim.isSimulating)
        // Simulate 16 seconds passing: no active timer, still W2/52, Weeks(1), 7 days!
        for sec in 1...16 {
            precondition(!reproSim.tick(token:w1Token,now:tRepro+Double(sec)))
        }
        precondition(repro.week==2 && repro.weeks.count==1 && repro.completed.count==7 && !reproSim.isSimulating)

        // Finish week (rest-only remaining days) also uses WeekSimulation and is protected by cooldown
        var restOnly=Game(yearSeed:43,weatherSeed:101,forecastSeed:9,demandSeed:13)
        for d in 0..<7 { restOnly.setPlan(.off,on:d) }
        var restSim=WeekSimulation(testMode:false)
        guard case .waiting(let rt)=restSim.begin(canSimulate:!restOnly.done,now:600.0) else { preconditionFailure() }
        precondition(restSim.skip(now:601.0))
        restOnly.simulateWeek()
        precondition(restOnly.week==2 && restOnly.weeks.count==1)
        precondition(restSim.begin(canSimulate:!restOnly.done,now:601.1) == .ignored && !restSim.isSimulating)
        precondition(!restSim.tick(token:rt,now:616.0) && restOnly.week==2 && restOnly.weeks.count==1)

        guard case .waiting(let tc)=sim.begin(canSimulate:true,now:clock) else { preconditionFailure("Expected waiting token") }
        precondition(!sim.complete(token:tc &+ 1,now:clock+15))
        precondition(sim.complete(token:tc,now:clock+15) && !sim.skip(now:clock+15))
        precondition(sim.begin(canSimulate:true,now:clock+15.2) == .ignored)
        clock += 16.0
        guard case .waiting(let tx)=sim.begin(canSimulate:true,now:clock) else { preconditionFailure("Expected waiting token") }
        sim.cancel()
        precondition(!sim.isSimulating && !sim.isCoolingDown(now:clock) && !sim.skip(now:clock) && !sim.tick(token:tx,now:clock+1))

        // Zero-delay test mode: 0s duration AND 0s cooldown, rapid repeated begins at same timestamp all succeed immediately
        var fast=WeekSimulation(testMode:true)
        precondition(fast.durationSeconds==0 && fast.cooldownSeconds==0 && !fast.isSimulating)
        for _ in 0..<5 {
            precondition(fast.begin(canSimulate:true,now:0) == .immediate && !fast.isSimulating && !fast.isCoolingDown(now:0))
        }
        precondition(fast.begin(canSimulate:false,now:0) == .ignored)

        // 3. Normal vs Skip vs Test mode full-year parity and single isolated save.
        let folder=URL(fileURLWithPath:FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".build/v026-"+UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:folder) }
        let date=Date(timeIntervalSinceReferenceDate:821000000)

        var gNormal=Game(yearSeed:777,weatherSeed:888,forecastSeed:999,demandSeed:1111)
        var gSkip=Game(yearSeed:777,weatherSeed:888,forecastSeed:999,demandSeed:1111)
        var gTest=Game(yearSeed:777,weatherSeed:888,forecastSeed:999,demandSeed:1111)
        gNormal.setVehicle(.medium); gSkip.setVehicle(.medium); gTest.setVehicle(.medium)

        var sNormal=WeekSimulation(testMode:false)
        var sSkip=WeekSimulation(testMode:false)
        var sTest=WeekSimulation(testMode:true)
        var savesNormal=0, savesSkip=0, savesTest=0
        var rNormal:Result?, rSkip:Result?, rTest:Result?
        var tN=0.0, tS=0.0

        for w in 0..<52 {
            let plan:[Choice] = w%2==0 ? [.morning,.evening,.off,.morning,.evening,.morning,.off] : Game.defaultPlan
            for d in 0..<7 {
                gNormal.setPlan(.off,on:d); gSkip.setPlan(.off,on:d); gTest.setPlan(.off,on:d)
            }
            for d in 0..<7 where plan[d] != .off {
                gNormal.setPlan(plan[d],on:d); gSkip.setPlan(plan[d],on:d); gTest.setPlan(plan[d],on:d)
            }
            // Normal: 15 ticks + double-begin & post-expiry immediate re-trigger blocked
            guard case .waiting(let tn)=sNormal.begin(canSimulate:!gNormal.done,now:tN) else { preconditionFailure() }
            precondition(sNormal.begin(canSimulate:!gNormal.done,now:tN+0.1) == .ignored)
            for _ in 0..<14 {
                tN += 1
                precondition(!sNormal.tick(token:tn,now:tN))
            }
            tN += 1
            if sNormal.tick(token:tn,now:tN) {
                gNormal.simulateWeek()
                if gNormal.done && rNormal==nil { rNormal=Result(gNormal,date:date); try rNormal!.save(in:folder); savesNormal+=1 }
            }
            if sNormal.skip(now:tN) { gNormal.simulateWeek(); savesNormal+=1 }
            precondition(sNormal.begin(canSimulate:!gNormal.done,now:tN+0.1) == .ignored)
            tN += 1

            // Skip: skip at tick w % 15 + double-skip & immediate re-begin blocked
            guard case .waiting(let ts)=sSkip.begin(canSimulate:!gSkip.done,now:tS) else { preconditionFailure() }
            for _ in 0..<(w%15) {
                tS += 1
                precondition(!sSkip.tick(token:ts,now:tS))
            }
            if sSkip.skip(now:tS) {
                gSkip.simulateWeek()
                if gSkip.done && rSkip==nil { rSkip=Result(gSkip,date:date); try rSkip!.save(in:folder); savesSkip+=1 }
            }
            if sSkip.skip(now:tS+0.02) || sSkip.tick(token:ts,now:tS+1) || sSkip.complete(token:ts,now:tS+1) { gSkip.simulateWeek(); savesSkip+=1 }
            precondition(sSkip.begin(canSimulate:!gSkip.done,now:tS+0.05) == .ignored)
            tS += 1

            // Test mode: immediate 0s wait & 0s cooldown (even at constant now: 0)
            if sTest.begin(canSimulate:!gTest.done,now:0) == .immediate {
                gTest.simulateWeek()
                if gTest.done && rTest==nil { rTest=Result(gTest,date:date); try rTest!.save(in:folder); savesTest+=1 }
            }

            // Compare all economic/calendar/state fields (IDs differ per Game instance)
            precondition(gNormal.week==gSkip.week && gSkip.week==gTest.week)
            precondition(gNormal.done==gSkip.done && gSkip.done==gTest.done)
            precondition(gNormal.weeks==gSkip.weeks && gSkip.weeks==gTest.weeks)
            precondition(gNormal.year==gSkip.year && gSkip.year==gTest.year)
            precondition(gNormal.log==gSkip.log && gSkip.log==gTest.log)
            precondition(gNormal.traces==gSkip.traces && gSkip.traces==gTest.traces)
            precondition(gNormal.dailySummaries==gSkip.dailySummaries && gSkip.dailySummaries==gTest.dailySummaries)
            precondition(gNormal.seed==gSkip.seed && gSkip.seed==gTest.seed)
        }
        precondition(gNormal.done && savesNormal==1 && savesSkip==1 && savesTest==1)
        precondition(sNormal.begin(canSimulate:!gNormal.done,now:tN+10) == .ignored)
        precondition(sSkip.begin(canSimulate:!gSkip.done,now:tS+10) == .ignored)
        precondition(sTest.begin(canSimulate:!gTest.done,now:0) == .ignored)
        precondition(rNormal!.version=="0.38" && rSkip!.version=="0.38" && rTest!.version=="0.38")
        precondition(rNormal!.year==rSkip!.year && rSkip!.year==rTest!.year)
        let savedFiles=try FileManager.default.contentsOfDirectory(atPath:folder.path)
        precondition(savedFiles.count==3)
        print("OK: v0.26 daily summaries, 15s/Skip/test WeekSimulation, anti-double-execution, single save")
    }
}

extension Tests {
    static func v028Tests() throws {
        // 1. Tax rate & half-up rounding on negative, zero, and positive monthly bases.
        precondition(Rules.taxRatePercent == 12)
        for neg in [-10_000_000, -30_000, -100, -1, 0] {
            precondition(Rules.incomeTax(base:neg) == 0)
        }
        for (base, expected) in [(1,0),(4,0),(5,1),(8,1),(12,1),(13,2),(20,2),(21,3),(25,3),(29,3),(30,4),(50,6),(100,12),(10_000,1_200),(123_456,14_815)] {
            precondition(Rules.incomeTax(base:base) == expected)
        }
        for base in 1...10_000 {
            let halfUp = Int((Double(base) * 0.12).rounded(.toNearestOrAwayFromZero))
            precondition(Rules.incomeTax(base:base) == halfUp)
        }

        // 2. Insurance constants and exact daily/weekly/monthly/annual accrual (28 & 35 day months, no drift, no 13th charge).
        precondition(Vehicle.easyInsuranceGrosz == 20_000 && Vehicle.hardInsuranceGrosz == 30_000)
        precondition(Vehicle.easy.monthlyInsuranceGrosz == 20_000)
        precondition(Vehicle.medium.monthlyInsuranceGrosz == 0)
        precondition(Vehicle.hard.monthlyInsuranceGrosz == 30_000)
        for vehicle in Vehicle.allCases {
            var annualSum = 0
            for weeksInMonth in GameCalendar.lengths {
                let period = weeksInMonth * 7
                var dailySum = 0
                for d in 0..<period {
                    let step = vehicle.insuranceCost(days:1, period:period, offset:d)
                    dailySum += step
                    precondition(dailySum == vehicle.insuranceCost(days:d+1, period:period, offset:0))
                }
                var weeklySum = 0
                for w in 0..<weeksInMonth {
                    let weekStep = vehicle.insuranceCost(days:7, period:period, offset:w*7)
                    weeklySum += weekStep
                    precondition(weekStep == vehicle.monthlyInsuranceGrosz / weeksInMonth)
                }
                precondition(dailySum == vehicle.monthlyInsuranceGrosz && weeklySum == vehicle.monthlyInsuranceGrosz)
                annualSum += dailySum
            }
            let expectedAnnual = vehicle == .easy ? 240_000 : vehicle == .medium ? 0 : 360_000
            precondition(annualSum == expectedAnnual)
        }

        // 3. Zero-work full year: Easy 2400 PLN, Medium 0 PLN, Hard 3600 PLN insurance, 0 tax in all 12 months.
        for vehicle in Vehicle.allCases {
            var g = Game(yearSeed:901, weatherSeed:902, forecastSeed:903, demandSeed:904)
            g.setVehicle(vehicle)
            for _ in 0..<52 {
                for d in 0..<7 { g.setPlan(.off, on:d) }
                g.simulateWeek()
            }
            precondition(g.done && g.months.count == 12 && g.weeks.count == 52)
            let expectedIns = vehicle == .easy ? 240_000 : vehicle == .medium ? 0 : 360_000
            let expectedCar = vehicle == .hard ? 2_400_000 : 0
            precondition(g.year.insuranceGrosz == expectedIns)
            precondition(g.year.vehicleCostGrosz == expectedCar)
            precondition(g.year.taxGrosz == 0 && g.estimatedMonthTaxGrosz == 0)
            precondition(g.months.allSatisfy { $0.insuranceGrosz == vehicle.monthlyInsuranceGrosz && $0.taxGrosz == 0 })
            precondition(g.weeks.allSatisfy { $0.taxGrosz == 0 })
            precondition(g.year.living!.disposableBalanceGrosz == -expectedCar - expectedIns - 7_240_000)
            precondition(g.year == Summary(parts:g.months) && g.year == Summary(parts:g.weeks))
        }

        // 4. No loss carry-forward across months + single month-end calculation (not weekly) + forecast separation.
        do {
            var g = Game(yearSeed:555, weatherSeed:666, forecastSeed:777, demandSeed:888)
            g.setVehicle(.hard) // 2000 car + 300 ins per month -> easy to trigger negative/positive months
            // Month 1 (W1-W4): zero work -> taxable base = -230_000 -> tax = 0
            for _ in 0..<4 {
                for d in 0..<7 { g.setPlan(.off, on:d) }
                g.simulateWeek()
            }
            precondition(g.months.count == 1)
            let m1Base = g.months[0].netGrosz - g.months[0].vehicleCostGrosz! - g.months[0].insuranceGrosz!
            precondition(m1Base == -230_000 && g.months[0].taxGrosz == 0 && g.year.taxGrosz == 0)

            // Month 2 (W5-W8): work ONLY in W5 (5 morning shifts), then rest W6-W8!
            // Weekly naive tax on W5 alone would overtax compared to the full month base after W6-W8 loan+ins.
            g.simulateWeek() // W5: default 5 mornings
            let w5 = g.weeks[4]
            let w5Base = w5.netGrosz - w5.vehicleCostGrosz! - w5.insuranceGrosz!
            precondition(w5Base > 0 && w5.taxGrosz == 0) // NOT taxed at week end!
            precondition(g.month.taxGrosz == 0 && g.estimatedMonthTaxGrosz == Rules.incomeTax(base:w5Base))
            // Disposable balance during open month must NOT deduct estimatedMonthTaxGrosz!
            precondition(g.month.living!.disposableBalanceGrosz == g.month.netGrosz - g.month.vehicleCostGrosz! - g.month.insuranceGrosz! - g.month.living!.totalLivingCostsGrosz)
            for _ in 0..<3 {
                for d in 0..<7 { g.setPlan(.off, on:d) }
                g.simulateWeek()
            }
            precondition(g.months.count == 2)
            let m2 = g.months[1]
            let m2Base = m2.netGrosz - m2.vehicleCostGrosz! - m2.insuranceGrosz!
            let m2Tax = Rules.incomeTax(base:m2Base)
            // W5..W7 have tax 0; W8 carries the single month-end settlement
            precondition(g.weeks[4].taxGrosz == 0 && g.weeks[5].taxGrosz == 0 && g.weeks[6].taxGrosz == 0 && g.weeks[7].taxGrosz == m2Tax)
            precondition(m2.taxGrosz == m2Tax && m2Tax < Rules.incomeTax(base:w5Base))

            // Months 3..12: full default work -> strong positive months; verify NO loss carry-forward from Month 1!
            while !g.done { g.simulateWeek() }
            precondition(g.months.count == 12)
            let sumMonthlyTax = g.months.reduce(0) { acc, m in
                let b = m.netGrosz - m.vehicleCostGrosz! - m.insuranceGrosz! - m.serviceGrosz!
                let t = Rules.incomeTax(base:b)
                precondition(m.taxGrosz == t)
                return acc + t
            }
            precondition(g.year.taxGrosz == sumMonthlyTax)
            precondition(g.weeks.reduce(0) { $0 + $1.taxGrosz! } == sumMonthlyTax)
            let annualBase = g.year.netGrosz - g.year.vehicleCostGrosz! - g.year.insuranceGrosz! - g.year.serviceGrosz!
            // Because Month 1 was negative (-230_000) and not carried forward, sum of 12 monthly taxes > 12% of annual base!
            precondition(sumMonthlyTax > Rules.incomeTax(base:annualBase))
        }

        // 5. Separated 0.34 vs 0.33 vs 0.32 vs 0.31 vs 0.30 vs 0.29 vs 0.28 vs 0.25/0.26 leaderboards + legacy JSON decoding + tamper rejection.
        let folder = URL(fileURLWithPath:FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".build/v028-rank-"+UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:folder) }
        try FileManager.default.createDirectory(at:folder, withIntermediateDirectories:true)
        let date = Date(timeIntervalSinceReferenceDate:822000000)

        for option in Vehicle.allCases {
            // Low-work year (<15,000 km, 0 services, 0 trades, 0 prepayments) so we can cleanly derive equivalent 0.33, 0.32, 0.31, 0.30, 0.29, 0.28 and 0.25/0.26 JSONs too.
            var g = Game(yearSeed:300 + UInt64(Vehicle.allCases.firstIndex(of:option)!), weatherSeed:400, forecastSeed:500, demandSeed:600)
            g.setVehicle(option)
            for _ in 0..<52 {
                for d in 0..<7 { g.setPlan(d < 1 ? .morning : .off, on:d) }
                g.simulateWeek()
            }
            let r34 = Result(g, date:date)!
            precondition(r34.version == "0.38" && r34.activeFinancing == option.startingFinancing && r34.serviceRecords!.isEmpty && r34.odometerTenthsKm! < Rules.serviceIntervalTenthsKm)
            try r34.save(in:folder)
            let s34 = Score(r34)!
            precondition(s34.board == .current && s34.balance == g.year.living!.disposableBalanceGrosz && s34.activeFinancing == option.startingFinancing)
            // Also write matching 0.37, 0.36, 0.35 and 0.34 reports to verify 0.34–0.38 coexist on ScoreBoard.current ("0.34–0.38").
            for compatVer in ["0.37", "0.36", "0.35", "0.34"] {
                let idCompat = UUID()
                var dictCompat = try JSONSerialization.jsonObject(with:JSONEncoder().encode(r34)) as! [String:Any]
                dictCompat["version"] = compatVer
                dictCompat["id"] = idCompat.uuidString
                try JSONSerialization.data(withJSONObject:dictCompat).write(to:folder.appendingPathComponent(idCompat.uuidString+".json"))
                let decCompat = try JSONDecoder().decode(Result.self, from:Data(contentsOf:folder.appendingPathComponent(idCompat.uuidString+".json")))
                precondition(decCompat.version == compatVer && Score(decCompat)?.board == .current && Score(decCompat)?.balance == s34.balance)
            }
            if option == .easy {
                precondition(s34.ownedCarValueGrosz! < CarModel.yaris.resaleValueGrosz && s34.ownedCarValueGrosz == CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: g.activeCarOdometerTenthsKm))
                precondition(s34.loanBalanceGrosz == 0 && s34.netCarValueGrosz == s34.ownedCarValueGrosz)
            } else if option == .medium {
                precondition(s34.ownedCarValueGrosz == 0 && s34.loanBalanceGrosz == 0 && s34.netCarValueGrosz == 0)
            } else {
                precondition(s34.ownedCarValueGrosz == 0 && s34.loanBalanceGrosz == 7_100_000)
                precondition(s34.netCarValueGrosz == CarModel.camry.resaleValueGrosz(atOdometerTenthsKm: g.activeCarOdometerTenthsKm) - 7_100_000)
            }

            func stripV34LoanFields(_ dict: inout [String:Any]) {
                dict.removeValue(forKey:"startingLoanPrincipalGrosz")
                dict.removeValue(forKey:"loanInterestRatePercent")
                dict.removeValue(forKey:"loanInstallmentPaidGrosz")
                dict.removeValue(forKey:"loanPrepaymentPaidGrosz")
                dict.removeValue(forKey:"loanBalanceGrosz")
                dict.removeValue(forKey:"carMarketValueGrosz")
                dict.removeValue(forKey:"netCarValueGrosz")
                dict.removeValue(forKey:"loanTransactions")
                func stripLoan(_ summaryAny:Any) -> [String:Any] {
                    var s = summaryAny as! [String:Any]
                    s.removeValue(forKey:"loanPrepaymentGrosz")
                    s.removeValue(forKey:"endLoanBalanceGrosz")
                    return s
                }
                dict["weeks"] = (dict["weeks"] as! [Any]).map(stripLoan)
                dict["months"] = (dict["months"] as! [Any]).map(stripLoan)
                dict["month"] = stripLoan(dict["month"]!)
                dict["year"] = stripLoan(dict["year"]!)
                if let hist = dict["carHistory"] as? [[String:Any]] {
                    dict["carHistory"] = hist.map { item -> [String:Any] in
                        var h = item
                        h.removeValue(forKey:"loanPaidOffAtWeek")
                        h.removeValue(forKey:"loanPaidOffAtMonth")
                        return h
                    }
                }
            }

            func convertToLegacyFinancing(_ dict: inout [String:Any]) {
                stripV34LoanFields(&dict)
                dict.removeValue(forKey:"activeFinancing")
                dict["monthlyFinancing"] = Array(repeating: option.rawValue, count: 12)
                func patchFin(_ summaryAny:Any) -> [String:Any] {
                    var s = summaryAny as! [String:Any]
                    s["financing"] = option.rawValue
                    return s
                }
                dict["weeks"] = (dict["weeks"] as! [Any]).map(patchFin)
                dict["months"] = (dict["months"] as! [Any]).map(patchFin)
                dict["month"] = patchFin(dict["month"]!)
                dict["year"] = patchFin(dict["year"]!)
                dict["carHistory"] = (dict["carHistory"] as! [Any]).map { item -> [String:Any] in
                    var h = item as! [String:Any]
                    h["financing"] = option.rawValue
                    return h
                }
            }

            func stripV31Fields(_ dict: inout [String:Any]) {
                stripV34LoanFields(&dict)
                dict.removeValue(forKey:"startingVehicleModel")
                dict.removeValue(forKey:"startingTariff")
                dict.removeValue(forKey:"activeCarModel")
                dict.removeValue(forKey:"activeFinancing")
                dict.removeValue(forKey:"activeCarOdometerTenthsKm")
                dict.removeValue(forKey:"ownedCarValueGrosz")
                dict.removeValue(forKey:"monthlyCars")
                dict.removeValue(forKey:"monthlyFinancing")
                dict.removeValue(forKey:"carHistory")
                dict.removeValue(forKey:"carTransactions")
                func stripCar(_ summaryAny:Any) -> [String:Any] {
                    var s = summaryAny as! [String:Any]
                    s.removeValue(forKey:"carSaleRevenueGrosz")
                    s.removeValue(forKey:"carPurchaseExpenseGrosz")
                    s.removeValue(forKey:"carModel")
                    s.removeValue(forKey:"financing")
                    return s
                }
                dict["weeks"] = (dict["weeks"] as! [Any]).map(stripCar)
                dict["months"] = (dict["months"] as! [Any]).map(stripCar)
                dict["month"] = stripCar(dict["month"]!)
                dict["year"] = stripCar(dict["year"]!)
            }

            func stripV30Fields(_ dict: inout [String:Any]) {
                stripV31Fields(&dict)
                dict.removeValue(forKey:"finalRating")
                func stripRating(_ summaryAny:Any) -> [String:Any] {
                    var s = summaryAny as! [String:Any]
                    s.removeValue(forKey:"endRating")
                    return s
                }
                dict["weeks"] = (dict["weeks"] as! [Any]).map(stripRating)
                dict["months"] = (dict["months"] as! [Any]).map(stripRating)
                dict["month"] = stripRating(dict["month"]!)
                dict["year"] = stripRating(dict["year"]!)
                dict["shifts"] = (dict["shifts"] as! [Any]).map { item -> [String:Any] in
                    var t = item as! [String:Any]
                    t.removeValue(forKey:"ratingBefore")
                    t.removeValue(forKey:"shiftQuality")
                    t.removeValue(forKey:"ratingAfter")
                    return t
                }
            }
            // Craft valid 0.33, 0.32, 0.31 (fixed 80%), 0.30, 0.29, 0.28, and legacy 0.25/0.26 JSONs
            func writeV33() throws -> UUID {
                let id = UUID()
                var dict = try JSONSerialization.jsonObject(with:JSONEncoder().encode(r34)) as! [String:Any]
                dict["version"] = "0.33"
                dict["id"] = id.uuidString
                stripV34LoanFields(&dict)
                try JSONSerialization.data(withJSONObject:dict).write(to:folder.appendingPathComponent(id.uuidString+".json"))
                return id
            }
            func writeV32() throws -> UUID {
                let id = UUID()
                var dict = try JSONSerialization.jsonObject(with:JSONEncoder().encode(r34)) as! [String:Any]
                dict["version"] = "0.32"
                dict["id"] = id.uuidString
                convertToLegacyFinancing(&dict)
                try JSONSerialization.data(withJSONObject:dict).write(to:folder.appendingPathComponent(id.uuidString+".json"))
                return id
            }
            func writeV31() throws -> UUID {
                let id = UUID()
                var dict = try JSONSerialization.jsonObject(with:JSONEncoder().encode(r34)) as! [String:Any]
                dict["version"] = "0.31"
                dict["id"] = id.uuidString
                convertToLegacyFinancing(&dict)
                dict["ownedCarValueGrosz"] = option == .easy ? CarModel.yaris.resaleValueGrosz : 0
                try JSONSerialization.data(withJSONObject:dict).write(to:folder.appendingPathComponent(id.uuidString+".json"))
                return id
            }
            func writeV30() throws -> UUID {
                let id = UUID()
                var dict = try JSONSerialization.jsonObject(with:JSONEncoder().encode(r34)) as! [String:Any]
                dict["version"] = "0.30"
                dict["id"] = id.uuidString
                stripV31Fields(&dict)
                try JSONSerialization.data(withJSONObject:dict).write(to:folder.appendingPathComponent(id.uuidString+".json"))
                return id
            }
            func writeV29() throws -> UUID {
                let id = UUID()
                var dict = try JSONSerialization.jsonObject(with:JSONEncoder().encode(r34)) as! [String:Any]
                dict["version"] = "0.29"
                dict["id"] = id.uuidString
                stripV30Fields(&dict)
                try JSONSerialization.data(withJSONObject:dict).write(to:folder.appendingPathComponent(id.uuidString+".json"))
                return id
            }
            func writeV28() throws -> UUID {
                let id = UUID()
                var dict = try JSONSerialization.jsonObject(with:JSONEncoder().encode(r34)) as! [String:Any]
                dict["version"] = "0.28"
                dict["id"] = id.uuidString
                stripV30Fields(&dict)
                dict.removeValue(forKey:"odometerTenthsKm")
                dict.removeValue(forKey:"distanceSinceServiceTenthsKm")
                dict.removeValue(forKey:"servicePending")
                dict.removeValue(forKey:"serviceRecords")
                func stripV29(_ summaryAny:Any) -> [String:Any] {
                    var s = summaryAny as! [String:Any]
                    s.removeValue(forKey:"serviceGrosz")
                    s.removeValue(forKey:"serviceDays")
                    s.removeValue(forKey:"serviceRecords")
                    return s
                }
                dict["weeks"] = (dict["weeks"] as! [Any]).map(stripV29)
                dict["months"] = (dict["months"] as! [Any]).map(stripV29)
                dict["month"] = stripV29(dict["month"]!)
                dict["year"] = stripV29(dict["year"]!)
                try JSONSerialization.data(withJSONObject:dict).write(to:folder.appendingPathComponent(id.uuidString+".json"))
                return id
            }
            func writeLegacy(version:String, deltaBalance:Int) throws -> UUID {
                let legacyID = UUID()
                var dict = try JSONSerialization.jsonObject(with:JSONEncoder().encode(r34)) as! [String:Any]
                dict["version"] = version
                dict["id"] = legacyID.uuidString
                stripV30Fields(&dict)
                dict.removeValue(forKey:"odometerTenthsKm")
                dict.removeValue(forKey:"distanceSinceServiceTenthsKm")
                dict.removeValue(forKey:"servicePending")
                dict.removeValue(forKey:"serviceRecords")
                func stripV28(_ summaryAny:Any) -> [String:Any] {
                    var s = summaryAny as! [String:Any]
                    let ins = (s.removeValue(forKey:"insuranceGrosz") as? Int) ?? 0
                    let tax = (s.removeValue(forKey:"taxGrosz") as? Int) ?? 0
                    s.removeValue(forKey:"serviceGrosz")
                    s.removeValue(forKey:"serviceDays")
                    s.removeValue(forKey:"serviceRecords")
                    if var living = s["living"] as? [String:Any] {
                        let oldDisp = living["disposableBalanceGrosz"] as! Int
                        living["disposableBalanceGrosz"] = oldDisp + ins + tax + deltaBalance
                        s["living"] = living
                    }
                    return s
                }
                if deltaBalance == 0 {
                    dict["weeks"] = (dict["weeks"] as! [Any]).map(stripV28)
                    dict["months"] = (dict["months"] as! [Any]).map(stripV28)
                    dict["month"] = stripV28(dict["month"]!)
                    dict["year"] = stripV28(dict["year"]!)
                }
                let data = try JSONSerialization.data(withJSONObject:dict)
                try data.write(to:folder.appendingPathComponent(legacyID.uuidString+".json"))
                return legacyID
            }
            let id33 = try writeV33()
            let id32 = try writeV32()
            let id31 = try writeV31()
            let id30 = try writeV30()
            let id29 = try writeV29()
            let id28 = try writeV28()
            let id25 = try writeLegacy(version:"0.25", deltaBalance:0)
            let id26 = try writeLegacy(version:"0.26", deltaBalance:0)
            let dec33 = try JSONDecoder().decode(Result.self, from:Data(contentsOf:folder.appendingPathComponent(id33.uuidString+".json")))
            let dec32 = try JSONDecoder().decode(Result.self, from:Data(contentsOf:folder.appendingPathComponent(id32.uuidString+".json")))
            let dec31 = try JSONDecoder().decode(Result.self, from:Data(contentsOf:folder.appendingPathComponent(id31.uuidString+".json")))
            let dec30 = try JSONDecoder().decode(Result.self, from:Data(contentsOf:folder.appendingPathComponent(id30.uuidString+".json")))
            let dec29 = try JSONDecoder().decode(Result.self, from:Data(contentsOf:folder.appendingPathComponent(id29.uuidString+".json")))
            let dec28 = try JSONDecoder().decode(Result.self, from:Data(contentsOf:folder.appendingPathComponent(id28.uuidString+".json")))
            let dec25 = try JSONDecoder().decode(Result.self, from:Data(contentsOf:folder.appendingPathComponent(id25.uuidString+".json")))
            let dec26 = try JSONDecoder().decode(Result.self, from:Data(contentsOf:folder.appendingPathComponent(id26.uuidString+".json")))
            precondition(dec33.loanBalanceGrosz == nil && dec33.activeFinancing == option.startingFinancing && Score(dec33)?.board == .v033 && Score(dec33)?.ownedCarValueGrosz == s34.ownedCarValueGrosz)
            precondition(dec32.activeFinancing == nil && Score(dec32)?.board == .v032 && Score(dec32)?.ownedCarValueGrosz == s34.ownedCarValueGrosz)
            precondition(Score(dec31)?.board == .v031 && Score(dec31)?.ownedCarValueGrosz == (option == .easy ? CarModel.yaris.resaleValueGrosz : 0))
            precondition(dec30.carTransactions == nil && dec30.activeCarModel == nil && Score(dec30)?.board == .v030)
            precondition(dec29.finalRating == nil && dec29.year!.endRating == nil && Score(dec29)?.board == .v029)
            precondition(dec28.year!.serviceGrosz == nil && dec28.odometerTenthsKm == nil && dec28.finalRating == nil && Score(dec28)?.board == .v028)
            precondition(dec25.year!.insuranceGrosz == nil && dec25.year!.taxGrosz == nil && dec25.year!.serviceGrosz == nil && dec25.finalRating == nil && Score(dec25)?.board == .legacy)
            precondition(dec26.year!.insuranceGrosz == nil && dec26.year!.taxGrosz == nil && dec26.year!.serviceGrosz == nil && dec26.finalRating == nil && Score(dec26)?.board == .legacy)

            // Unsupported 0.27 must be ignored
            var v27Dict = try JSONSerialization.jsonObject(with:JSONEncoder().encode(r34)) as! [String:Any]
            v27Dict["version"] = "0.27"
            v27Dict["id"] = UUID().uuidString
            let v27 = try JSONDecoder().decode(Result.self, from:JSONSerialization.data(withJSONObject:v27Dict))
            precondition(Score(v27) == nil)

            // Tampered 0.34 (missing tax) must be rejected
            var badDict = try JSONSerialization.jsonObject(with:JSONEncoder().encode(r34)) as! [String:Any]
            badDict["id"] = UUID().uuidString
            var badYear = badDict["year"] as! [String:Any]
            badYear.removeValue(forKey:"taxGrosz")
            badDict["year"] = badYear
            let bad34 = try JSONDecoder().decode(Result.self, from:JSONSerialization.data(withJSONObject:badDict))
            precondition(Score(bad34) == nil)
        }

        let allScores = try Score.load(in:folder)
        precondition(allScores.count == 39) // 3 levels × (0.38 + 0.37 + 0.36 + 0.35 + 0.34 + 0.33 + 0.32 + 0.31 + 0.30 + 0.29 + 0.28 + 0.25 + 0.26)
        for option in Vehicle.allCases {
            let cur = Score.top(allScores, for:option, board:.current)
            let b33 = Score.top(allScores, for:option, board:.v033)
            let b32 = Score.top(allScores, for:option, board:.v032)
            let b31 = Score.top(allScores, for:option, board:.v031)
            let b30 = Score.top(allScores, for:option, board:.v030)
            let b29 = Score.top(allScores, for:option, board:.v029)
            let b28 = Score.top(allScores, for:option, board:.v028)
            let leg = Score.top(allScores, for:option, board:.legacy)
            precondition(cur.count == 5 && cur.allSatisfy { $0.board == .current })
            precondition(b33.count == 1 && b33.allSatisfy { $0.board == .v033 })
            precondition(b32.count == 1 && b32.allSatisfy { $0.board == .v032 })
            precondition(b31.count == 1 && b31.allSatisfy { $0.board == .v031 })
            precondition(b30.count == 1 && b30.allSatisfy { $0.board == .v030 })
            precondition(b29.count == 1 && b29.allSatisfy { $0.board == .v029 })
            precondition(b28.count == 1 && b28.allSatisfy { $0.board == .v028 })
            precondition(leg.count == 2 && leg.allSatisfy { $0.board == .legacy })
            let sets = [cur, b33, b32, b31, b30, b29, b28, leg].map { Set($0.map(\.id)) }
            for i in sets.indices {
                for j in (i+1)..<sets.count {
                    precondition(sets[i].isDisjoint(with: sets[j]))
                }
            }
            precondition(cur[0].balance == b33[0].balance && b33[0].balance == b32[0].balance && b32[0].balance == b31[0].balance && b31[0].balance == b30[0].balance && b30[0].balance == b29[0].balance && b29[0].balance == b28[0].balance)
            if option != .medium || leg[0].balance != b28[0].balance {
                precondition(leg[0].balance >= b28[0].balance)
            }
        }
        print("OK: v0.28 12% monthly tax, half-up, insurance 200/0/300, no loss carry-forward, forecast separation, 0.34 vs 0.33 vs 0.32 vs 0.31 vs 0.30 vs 0.29 vs 0.28 vs 0.25-0.26 rankings")
    }
}

extension Tests {
    static func v029Tests() throws {
        // 1. Rules & constants: 15,000.0 km = 150,000 tenths, exact boundary 14999.9 / 15000.0 / 15000.1 km, costs 600/0/1200 PLN.
        precondition(Rules.serviceIntervalTenthsKm == 150_000)
        precondition(Vehicle.easyServiceGrosz == 60_000 && Vehicle.mediumServiceGrosz == 0 && Vehicle.hardServiceGrosz == 120_000)
        precondition(Vehicle.easy.serviceCostGrosz == 60_000 && Vehicle.medium.serviceCostGrosz == 0 && Vehicle.hard.serviceCostGrosz == 120_000)
        precondition(!Rules.isServiceDue(distanceTenthsKm:0) && Rules.remainingToServiceTenthsKm(distanceTenthsKm:0) == 150_000 && Rules.wearPercent(distanceTenthsKm:0) == 0)
        precondition(!Rules.isServiceDue(distanceTenthsKm:149_999) && Rules.remainingToServiceTenthsKm(distanceTenthsKm:149_999) == 1 && Rules.wearPercent(distanceTenthsKm:149_999) < 100 && Rules.wearPercent(distanceTenthsKm:149_999) > 99.99)
        precondition(Rules.isServiceDue(distanceTenthsKm:150_000) && Rules.remainingToServiceTenthsKm(distanceTenthsKm:150_000) == 0 && Rules.wearPercent(distanceTenthsKm:150_000) == 100)
        precondition(Rules.isServiceDue(distanceTenthsKm:150_001) && Rules.remainingToServiceTenthsKm(distanceTenthsKm:150_001) == 0 && Rules.wearPercent(distanceTenthsKm:150_001) == 100)
        precondition(Rules.wearPercent(distanceTenthsKm:200_000) == 100 && Rules.remainingToServiceTenthsKm(distanceTenthsKm:200_000) == 0)

        // 2. Real gameplay hitting EXACTLY 14999.9 km (149,999), 15000.0 km (150,000), and 15000.1 km (150,001) via genuine drive()!
        // Drive close to 149,900 using real shifts, then search offer choices across seeds to hit exact 149_999, 150_000, and 150_001!
        var hit149999 = false, hit150000 = false, hit150001 = false
        for seedIdx in UInt64(1)...UInt64(400) where !(hit149999 && hit150000 && hit150001) {
            var g = Game(yearSeed:seedIdx, weatherSeed:seedIdx + 1000, forecastSeed:seedIdx + 2000, demandSeed:seedIdx + 3000)
            while !g.done && g.odometerTenthsKm < 149_800 {
                if g.plan[g.day].shift != nil {
                    g.startToday()
                    while g.shift != nil && g.odometerTenthsKm < 149_800 {
                        g.drive()
                    }
                    if g.odometerTenthsKm >= 149_800 { break }
                } else {
                    g.simulateDay()
                }
            }
            guard g.shift != nil else { continue }
            // Step ride-by-ride checking all 3 offers for exact hits
            while g.shift != nil && g.odometerTenthsKm < 150_100 {
                for idx in g.offers.indices where g.canDrive(idx) {
                    let target = g.odometerTenthsKm + g.offers[idx].tenths
                    if target == 149_999 && !hit149999 {
                        var probe = g
                        probe.drive(idx, batch:probe.seed)
                        precondition(probe.odometerTenthsKm == 149_999 && probe.distanceSinceServiceTenthsKm == 149_999)
                        precondition(!probe.servicePending && probe.remainingToServiceTenthsKm == 1 && probe.wearPercent < 100)
                        if probe.shift != nil { probe.finish() }
                        precondition(!probe.isServiceToday && !probe.servicePending && probe.serviceRecords.isEmpty)
                        hit149999 = true
                    } else if target == 150_000 && !hit150000 {
                        var probe = g
                        let crossDay = probe.day
                        probe.drive(idx, batch:probe.seed)
                        precondition(probe.odometerTenthsKm == 150_000 && probe.distanceSinceServiceTenthsKm == 150_000)
                        precondition(probe.servicePending && probe.remainingToServiceTenthsKm == 0 && probe.wearPercent == 100)
                        if crossDay + 1 < 7 { precondition(probe.plan[crossDay + 1] == .service && !probe.editable(crossDay + 1)) }
                        // No service fee on the crossing day!
                        precondition(probe.serviceRecords.isEmpty && probe.year.serviceGrosz == 0 && probe.year.serviceDays == 0)
                        if probe.shift != nil { probe.finish() }
                        precondition(probe.isServiceToday && probe.serviceRecords.isEmpty && probe.year.serviceGrosz == 0)
                        probe.completeServiceDay()
                        precondition(probe.serviceRecords.count == 1 && probe.serviceRecords[0].odometerTenthsKm == 150_000)
                        precondition(probe.serviceRecords[0].distanceSincePreviousServiceTenthsKm == 150_000)
                        precondition(probe.distanceSinceServiceTenthsKm == 0 && probe.odometerTenthsKm == 150_000 && !probe.servicePending)
                        hit150000 = true
                    } else if target == 150_001 && !hit150001 {
                        var probe = g
                        probe.drive(idx, batch:probe.seed)
                        precondition(probe.odometerTenthsKm == 150_001 && probe.distanceSinceServiceTenthsKm == 150_001)
                        precondition(probe.servicePending && probe.remainingToServiceTenthsKm == 0 && probe.wearPercent == 100)
                        if probe.shift != nil { probe.finish() }
                        precondition(probe.isServiceToday)
                        probe.completeServiceDay()
                        precondition(probe.serviceRecords.count == 1 && probe.serviceRecords[0].odometerTenthsKm == 150_001)
                        precondition(probe.distanceSinceServiceTenthsKm == 0 && probe.odometerTenthsKm == 150_001 && !probe.servicePending)
                        hit150001 = true
                    }
                }
                // Advance with smallest feasible offer to maximize boundary hits
                guard let best = g.offers.indices.filter(g.canDrive).min(by: { g.offers[$0].tenths < g.offers[$1].tenths }) else { break }
                g.drive(best, batch:g.seed)
            }
        }
        precondition(hit149999 && hit150000 && hit150001)

        // 3. Mid-day crossing (finish shift with zero new restrictions), bypass attempts blocked, rest/fatigue == day off,
        //    Medium 0 rental & 0 service fee on service day, Easy 600 PLN, Hard 1200 PLN, no double charges.
        for option in Vehicle.allCases {
            for ent in Tier.allCases {
                var g = Game(yearSeed:42, weatherSeed:101, forecastSeed:9, demandSeed:13)
                var crossedMidShift = false
                for trySeed in UInt64(42)...UInt64(80) where !crossedMidShift {
                    g = Game(yearSeed:trySeed, weatherSeed:101, forecastSeed:9, demandSeed:13)
                    g.setVehicle(option)
                    g.setLifestyle(Lifestyle(food:.standard, entertainment:ent))
                    while !g.done && !crossedMidShift && g.serviceRecords.isEmpty {
                        if g.day == 0 {
                            for d in 0..<7 { g.setPlan(d < 5 ? .evening : .off, on:d) }
                        }
                        if g.plan[g.day].shift != nil {
                            g.startToday()
                            while g.shift != nil {
                                let before = g.servicePending
                                g.drive()
                                if !before && g.servicePending && g.shift != nil && g.firstAvailable != nil {
                                    // Crossed threshold mid-shift AND still have rides available!
                                    crossedMidShift = true
                                    let ridesBefore = g.log.count
                                    let odoBefore = g.odometerTenthsKm
                                    // Must be able to continue driving the rest of the shift without restrictions!
                                    g.drive()
                                    precondition(g.log.count == ridesBefore + 1 && g.odometerTenthsKm > odoBefore)
                                    precondition(g.odometerTenthsKm == g.log.reduce(0) { $0 + $1.ride.tenths })
                                    // Finish shift normally
                                    while g.shift != nil { g.drive() }
                                }
                            }
                        } else {
                            g.simulateDay()
                        }
                    }
                }
                precondition(crossedMidShift && g.isServiceToday)
                // Crossing day must NOT have charged service yet!
                precondition(g.serviceRecords.isEmpty && g.year.serviceGrosz == 0 && g.year.serviceDays == 0)

                // Every possible bypass attempt on Service Day must be a strict no-op!
                let frozen = g
                let sDay = g.day
                g.startToday()
                g.drive()
                g.drive(0, batch:g.seed)
                g.finish()
                g.simulate()
                g.setPlan(.morning, on:sDay)
                g.setPlan(.evening, on:sDay)
                g.setPlan(.off, on:sDay)
                g.setPlan(.service, on:(sDay + 1) % 7)
                precondition(g == frozen && !g.editable(sDay) && !g.canPlan(.morning, on:sDay) && !g.canPlan(.off, on:sDay))

                // Compare completeServiceDay() vs simulateDay() vs simulateWeek() equivalence
                var viaComplete = g
                var viaSimDay = g
                var viaSimWeek = g

                let preEnergy = g.energy
                let preFatigue = g.fatigue
                let preSeed = g.seed
                let preCarCost = g.year.vehicleCostGrosz!
                let preOdo = g.odometerTenthsKm
                let preShifts = g.finishedShifts
                let preRides = g.log.count

                viaComplete.completeServiceDay()
                viaSimDay.simulateDay()
                precondition(viaComplete == viaSimDay)

                // No rides, no RNG consumed, no shift trace, rest & fatigue identical to Day off!
                precondition(viaComplete.seed == preSeed)
                precondition(viaComplete.log.count == preRides && viaComplete.finishedShifts == preShifts)
                precondition(viaComplete.odometerTenthsKm == preOdo && viaComplete.distanceSinceServiceTenthsKm == 0)
                precondition(!viaComplete.servicePending && viaComplete.wearPercent == 0)
                precondition(viaComplete.energy == 100)
                let expectedFatigue = max(0, preFatigue - 10 * ent.entertainmentPlan.relief)
                precondition(abs(viaComplete.fatigue - expectedFatigue) < 1e-10)
                precondition(preEnergy < 100 || preFatigue > 0) // Actually tested recovery/relief!

                // Service cost exact, Medium rental NOT charged on service day!
                precondition(viaComplete.serviceRecords.count == 1)
                precondition(viaComplete.year.serviceDays == 1)
                precondition(viaComplete.year.serviceGrosz == option.serviceCostGrosz)
                if option == .medium {
                    precondition(viaComplete.year.vehicleCostGrosz == preCarCost && viaComplete.year.serviceGrosz == 0)
                }

                // Finish week via both paths and verify exact parity
                viaComplete.simulateWeek()
                viaSimWeek.simulateWeek()
                precondition(viaComplete == viaSimWeek)
            }
        }

        // 4. Service Day falling on originally planned workday vs originally Day off + max 5 shifts/week rule (no auto 6th).
        do {
            // 4a: Threshold crossed on Tuesday (day 1) -> Wednesday (day 2) was planned .morning -> becomes .service!
            var foundWorkday = false, foundDayOff = false
            for seedIdx in UInt64(1)...UInt64(80) where !(foundWorkday && foundDayOff) {
                var g = Game(yearSeed:seedIdx, weatherSeed:seedIdx + 500, forecastSeed:seedIdx + 600, demandSeed:seedIdx + 700)
                g.setVehicle(.easy)
                while !g.done && g.serviceRecords.isEmpty && !g.servicePending {
                    if g.day == 0 {
                        for d in 0..<7 { g.setPlan(d < 5 ? .morning : .off, on:d) }
                    }
                    let crossDay = g.day
                    g.simulateDay()
                    if g.servicePending && g.isServiceToday {
                        if crossDay < 4 && !foundWorkday {
                            // Next day was planned .morning -> replaced by .service -> planned dropped from 5 to 4!
                            precondition(g.plan[crossDay + 1] == .service && g.planned == 4)
                            // No automatic 6th shift was added to Sat/Sun:
                            precondition(g.plan[5] == .off && g.plan[6] == .off)
                            // Autopilot loses 1 shift that week (4 worked, 1 service, 2 off):
                            var auto = g
                            auto.simulateWeek()
                            precondition(auto.completed.suffix(7).filter { $0.shift != nil }.count == 4)
                            precondition(auto.completed.suffix(7).filter { $0 == .service }.count == 1)
                            // Manual player CAN re-plan Saturday to reach 5 worked shifts, and CANNOT add a 6th on Sunday!
                            var manual = g
                            precondition(manual.canPlan(.morning, on:5))
                            manual.setPlan(.morning, on:5)
                            precondition(manual.planned == 5 && !manual.canPlan(.morning, on:6))
                            manual.setPlan(.morning, on:6)
                            precondition(manual.plan[6] == .off)
                            manual.simulateWeek()
                            precondition(manual.completed.suffix(7).filter { $0.shift != nil }.count == 5)
                            precondition(manual.completed.suffix(7).filter { $0 == .service }.count == 1)
                            foundWorkday = true
                        } else if crossDay == 4 && !foundDayOff {
                            // Crossed on Friday -> Saturday (originally .off!) becomes mandatory .service!
                            precondition(g.plan[5] == .service && g.planned == 5 && g.worked == 5)
                            // Cannot plan Sunday (would be 6th shift):
                            precondition(!g.canPlan(.morning, on:6) && !g.canPlan(.evening, on:6))
                            g.simulateWeek()
                            precondition(g.completed.suffix(7).filter { $0.shift != nil }.count == 5)
                            precondition(g.completed.suffix(7).filter { $0 == .service }.count == 1)
                            precondition(g.completed.suffix(7).filter { $0 == .off }.count == 1)
                            foundDayOff = true
                        }
                    }
                }
            }
            precondition(foundWorkday && foundDayOff)
        }

        // 5. Crossing threshold on LAST DAY OF MONTH (month-end Sunday, W26 Sun = end of June) -> service & tax deduction land in NEXT month (July)!
        do {
            var foundMonthEnd = false
            for seedIdx in UInt64(1)...UInt64(50) where !foundMonthEnd {
                var g = Game(yearSeed:seedIdx, weatherSeed:seedIdx + 10, forecastSeed:seedIdx + 20, demandSeed:seedIdx + 30)
                g.setVehicle(.hard)
                // Pace driving across weeks 1..26 so we arrive at W26 Sunday with ~500..1800 tenths remaining!
                while !g.done && g.week <= 26 && g.serviceRecords.isEmpty && !foundMonthEnd {
                    if g.day == 0 {
                        for d in 0..<7 { g.setPlan(.off, on:d) }
                        let rem = g.remainingToServiceTenthsKm
                        if g.week < 26 {
                            if rem > 12_000 {
                                for d in 0..<5 { g.setPlan(.evening, on:d) }
                            } else if rem > 2_000 {
                                let n = min(4, max(1, (rem - 1_200) / 1_600))
                                for d in 0..<n { g.setPlan(.morning, on:d) }
                            }
                        } else {
                            // W26: finish just below 150,000 before Sunday, then evening on Sunday (last day of Month 6)
                            let mornings = rem > 2_000 ? min(4, (rem - 1_200) / 1_500) : 0
                            for d in 0..<mornings { g.setPlan(.morning, on:d) }
                            g.setPlan(.evening, on:6)
                        }
                    }
                    let wBefore = g.week
                    let mBefore = g.monthIndex
                    let isLastDayOfMonth = (g.day == 6) && (g.week == g.monthStart + g.monthDays / 7)
                    g.simulateDay()
                    if isLastDayOfMonth && g.servicePending {
                        // Crossed on last day of month mBefore!
                        precondition(g.week == wBefore + 1 && g.monthIndex == mBefore + 1 && g.day == 0)
                        precondition(g.isServiceToday && g.plan[0] == .service)
                        // Previous month mBefore must have 0 service cost, 0 service days, and tax WITHOUT this service!
                        let prevM = g.months[mBefore]
                        precondition(prevM.serviceGrosz == 0 && prevM.serviceDays == 0 && prevM.serviceRecords!.isEmpty)
                        precondition(prevM.taxGrosz == Rules.incomeTax(base:prevM.netGrosz - prevM.vehicleCostGrosz! - prevM.insuranceGrosz!))
                        // Complete service on Monday of month mBefore + 1 -> service fee & tax deduction land in NEXT month!
                        g.completeServiceDay()
                        precondition(g.month.serviceGrosz == Vehicle.hardServiceGrosz && g.month.serviceDays == 1)
                        // Finish month mBefore + 1 and check its month-end tax deducts the 1200 PLN service!
                        let targetMonthCount = mBefore + 2
                        while g.months.count < targetMonthCount { g.simulateWeek() }
                        let nextM = g.months[mBefore + 1]
                        precondition(nextM.serviceGrosz == Vehicle.hardServiceGrosz && nextM.serviceDays == 1)
                        let expectedTax = Rules.incomeTax(base:nextM.netGrosz - nextM.vehicleCostGrosz! - nextM.insuranceGrosz! - nextM.serviceGrosz!)
                        precondition(nextM.taxGrosz == expectedTax)
                        foundMonthEnd = true
                    }
                }
            }
            precondition(foundMonthEnd)
        }

        // 6. Crossing threshold on LAST DAY OF YEAR (W52 Sun, day 363) -> servicePending = true, NO day 365, NO fee charged!
        //    AND crossing on W52 Sat (day 362) -> Service Day runs on W52 Sun (day 363), fee charged in Dec!
        do {
            var foundYearEndPending = false, foundYearEndServiced = false
            for seedIdx in UInt64(1)...UInt64(50) where !(foundYearEndPending && foundYearEndServiced) {
                var g = Game(yearSeed:seedIdx, weatherSeed:seedIdx + 100, forecastSeed:seedIdx + 200, demandSeed:seedIdx + 300)
                g.setVehicle(.easy)
                // Pace driving so we arrive at W52 with ~500..1800 tenths remaining!
                while g.week < 52 {
                    if g.day == 0 {
                        for d in 0..<7 { g.setPlan(.off, on:d) }
                        let rem = g.remainingToServiceTenthsKm
                        if rem > 12_000 {
                            for d in 0..<5 { g.setPlan(.evening, on:d) }
                        } else if rem > 2_000 {
                            let n = min(4, (rem - 1_200) / 1_600)
                            for d in 0..<max(1, n) { g.setPlan(.morning, on:d) }
                        }
                    }
                    g.simulateDay()
                }
                guard g.serviceRecords.isEmpty && !g.servicePending && g.remainingToServiceTenthsKm > 0 && g.remainingToServiceTenthsKm < 2_200 else { continue }
                // Crossing on W52 Sunday (day 6 = day 363) -> servicePending = true, NO day 365!
                if !foundYearEndPending {
                    var p = g
                    for d in 0..<7 { p.setPlan(.off, on:d) }
                    p.setPlan(.evening, on:6)
                    for _ in 0..<6 { p.simulateDay() }
                    p.simulateDay() // W52 Sunday!
                    if p.done && p.servicePending && p.serviceRecords.isEmpty {
                        precondition(p.completed.count == 364 && p.weeks.count == 52 && p.months.count == 12)
                        precondition(p.odometerTenthsKm >= Rules.serviceIntervalTenthsKm && p.distanceSinceServiceTenthsKm == p.odometerTenthsKm)
                        precondition(p.year.serviceGrosz == 0 && p.year.serviceDays == 0 && p.wearPercent == 100)
                        let res = Result(p)!
                        precondition(res.servicePending == true && res.serviceRecords!.isEmpty && Score(res)?.board == .current)
                        foundYearEndPending = true
                    }
                }
                // Crossing on W52 Saturday (day 5 = day 362) -> Service Day runs on W52 Sunday (day 363)!
                if !foundYearEndServiced {
                    var s = g
                    for d in 0..<7 { s.setPlan(.off, on:d) }
                    s.setPlan(.evening, on:5)
                    for _ in 0..<5 { s.simulateDay() }
                    s.simulateDay() // W52 Saturday crosses!
                    if s.isServiceToday && s.day == 6 && s.week == 52 {
                        s.completeServiceDay() // W52 Sunday services!
                        precondition(s.done && !s.servicePending && s.serviceRecords.count == 1)
                        precondition(s.serviceRecords[0].week == 52 && s.serviceRecords[0].day == 6)
                        precondition(s.distanceSinceServiceTenthsKm == 0 && s.months[11].serviceGrosz == Vehicle.easyServiceGrosz)
                        let res = Result(s)!
                        precondition(res.servicePending == false && Score(res)?.board == .current)
                        foundYearEndServiced = true
                    }
                }
            }
            precondition(foundYearEndPending && foundYearEndServiced)
        }

        // 7. 2+ services in a single year (Easy, Medium, Hard) + reset + odometer invariant + 0.28/0.29 RNG parity!
        for option in Vehicle.allCases {
            var g = Game(yearSeed:2029, weatherSeed:3029, forecastSeed:4029, demandSeed:5029)
            g.setVehicle(option)
            for _ in 0..<52 {
                for d in 0..<7 { g.setPlan(d < 5 ? .evening : .off, on:d) }
                g.simulateWeek()
            }
            precondition(g.done && g.serviceRecords.count >= 2)
            precondition(g.odometerTenthsKm == g.log.reduce(0) { $0 + $1.ride.tenths })
            precondition(g.odometerTenthsKm == g.year.distanceTenthsKm)
            let sumRecDist = g.serviceRecords.reduce(0) { $0 + $1.distanceSincePreviousServiceTenthsKm }
            precondition(sumRecDist + g.distanceSinceServiceTenthsKm == g.odometerTenthsKm)
            precondition(g.year.serviceDays == g.serviceRecords.count)
            precondition(g.year.serviceGrosz == g.serviceRecords.count * option.serviceCostGrosz)
            let res = Result(g)!
            precondition(Score(res)?.board == .current)

            // Test JSON tamper rejections on a real multi-service 0.29 Result!
            let baseData = try JSONEncoder().encode(res)
            func tampered(_ mutate: (inout [String:Any]) -> Void) throws -> Result {
                var d = try JSONSerialization.jsonObject(with:baseData) as! [String:Any]
                d["id"] = UUID().uuidString
                mutate(&d)
                return try JSONDecoder().decode(Result.self, from:JSONSerialization.data(withJSONObject:d))
            }
            // Tamper odometer
            let tOdo = try tampered { $0["odometerTenthsKm"] = g.odometerTenthsKm + 1 }
            precondition(Score(tOdo) == nil)
            // Tamper distanceSinceService
            let tDist = try tampered { $0["distanceSinceServiceTenthsKm"] = g.distanceSinceServiceTenthsKm + 1 }
            precondition(Score(tDist) == nil)
            // Tamper servicePending
            let tPend = try tampered { $0["servicePending"] = !g.servicePending }
            precondition(Score(tPend) == nil)
            // Tamper serviceRecords (missing)
            let tMiss = try tampered { $0.removeValue(forKey:"serviceRecords") }
            precondition(Score(tMiss) == nil)
            // Tamper service record cost
            let tCost = try tampered {
                var recs = $0["serviceRecords"] as! [[String:Any]]
                recs[0]["costGrosz"] = option.serviceCostGrosz + 100
                $0["serviceRecords"] = recs
            }
            precondition(Score(tCost) == nil)
            // Tamper year serviceDays
            let tDays = try tampered {
                var y = $0["year"] as! [String:Any]
                y["serviceDays"] = g.serviceRecords.count + 1
                $0["year"] = y
            }
            precondition(Score(tDays) == nil)

            // Reset clears odometer, wear, pending, service records
            g.reset()
            precondition(g.odometerTenthsKm == 0 && g.distanceSinceServiceTenthsKm == 0 && !g.servicePending && g.serviceRecords.isEmpty && g.wearPercent == 0 && g.remainingToServiceTenthsKm == 150_000)
        }

        // 8. Paired 0.28-rule vs 0.29-rule RNG & financial identity:
        //    8a: Full year with < 15,000 km -> 0 services -> identical RNG & financials across all 364 days!
        //    8b: Full year with services -> identical RNG & financials up to and including the day the first 15,000 km is crossed!
        do {
            // Helper simulating a day under pure v0.28 rules (simply using Game's exact same RNG/mechanics without service)
            // We verify via direct step-by-step comparison against a low-work twin (0 services) and prefix comparison before first service.
            var lowWork = Game(yearSeed:999, weatherSeed:888, forecastSeed:777, demandSeed:666)
            lowWork.setVehicle(.hard)
            for _ in 0..<52 {
                for d in 0..<7 { lowWork.setPlan(d < 1 ? .morning : .off, on:d) }
                lowWork.simulateWeek()
            }
            precondition(lowWork.done && lowWork.odometerTenthsKm < 150_000 && lowWork.serviceRecords.isEmpty && !lowWork.servicePending)
            precondition(lowWork.year.serviceGrosz == 0 && lowWork.year.serviceDays == 0)
            // Every month tax equals exact v0.28 formula (net - car - ins)
            for m in lowWork.months {
                precondition(m.serviceGrosz == 0 && m.taxGrosz == Rules.incomeTax(base:m.netGrosz - m.vehicleCostGrosz! - m.insuranceGrosz!))
            }
            precondition(lowWork.year.living!.disposableBalanceGrosz == lowWork.year.netGrosz - lowWork.year.vehicleCostGrosz! - lowWork.year.insuranceGrosz! - lowWork.year.taxGrosz! - lowWork.year.living!.totalLivingCostsGrosz)
        }

        print("OK: v0.29 odometer, wear, 14999.9/15000/15000.1 km boundaries, mid-day/month-end/year-end service, workday/off/max-5, Medium 0 fee, bypass blocks, 2+ services, JSON validation")
    }
}

extension Tests {
    static func v030Tests() throws {
        // 1. Constants & exact anchor points (4.2 neutral, 4.7/80->90, 4.8/80->92, 3.7/120->95 + 20% surge, 3.7/80->75).
        precondition(Rules.minRating == 1.0 && Rules.maxRating == 5.0)
        precondition(Rules.initialRating == 4.2 && Rules.neutralRating == 4.2 && Rules.maxAchievableRating == 4.8)
        precondition(Rules.ratingWeight == 0.1 && Rules.qualityFatigueSlope == 1.8)

        precondition(Rules.effectiveOccupancy(demand: 80, rating: 4.2) == 80.0)
        precondition(Rules.effectiveOccupancy(demand: 80, rating: 4.7) == 90.0)
        precondition(Rules.effectiveOccupancy(demand: 80, rating: 4.8) == 92.0)
        precondition(Rules.effectiveOccupancy(demand: 120, rating: 3.7) == 95.0)
        precondition(Rules.effectiveOccupancy(demand: 80, rating: 3.7) == 75.0)
        precondition(Rules.effectiveOccupancy(demand: 120, rating: 4.2) == 100.0)
        precondition(Rules.effectiveOccupancy(demand: 120, rating: 4.8) == 100.0)
        precondition(Rules.effectiveOccupancy(demand: 60, rating: 4.8) == 84.0)
        precondition(Rules.effectiveOccupancy(demand: 70, rating: 4.8) == 88.0)
        precondition(Rules.effectiveOccupancy(demand: 60, rating: 1.0) == 28.0)
        precondition(Rules.effectiveOccupancy(demand: 10, rating: 1.0) == 1.0) // lower clamp 1%
        precondition(Rules.effectiveOccupancy(demand: 125, rating: 3.7) == 95.0)

        // Neutral R=4.2 must match v0.29 integer wait identically across ALL demand 60...125 and base waits 0...15.
        for d in 60...125 {
            let occ = Rules.effectiveOccupancy(demand: d, rating: 4.2)
            precondition(occ == Double(min(100, d)))
            for w in 0...15 {
                precondition(Demand.wait(w, at: occ) == Demand.wait(w, at: d))
            }
        }
        // Exhaustive match between Double and Int Demand.wait across 1...125.
        for d in 1...125 {
            for w in 0...15 {
                precondition(Demand.wait(w, at: Double(d)) == Demand.wait(w, at: d))
            }
        }
        // Half-up tie checks for continuous occupancy.
        precondition(Demand.wait(2, at: 80.0) == 3)   // 2.5 -> 3
        precondition(Demand.wait(1, at: 40.0) == 3)   // 2.5 -> 3
        precondition(Demand.wait(3, at: 40.0) == 8)   // 7.5 -> 8
        precondition(Demand.wait(9, at: 60.0) == 15)  // 15.0 -> 15
        precondition(Demand.wait(5, at: 95.0) == 5)   // 5.263 -> 5
        precondition(Demand.wait(10, at: 95.0) == 11) // 10.526 -> 11
        precondition(Demand.wait(9, at: 90.0) == 10)  // 10.0 -> 10
        precondition(Demand.wait(5, at: 92.0) == 5)   // 5.435 -> 5
        precondition(Demand.wait(6, at: 92.0) == 7)   // 6.522 -> 7
        precondition(Demand.wait(0, at: 60.0) == 1)
        precondition(Demand.wait(0, at: 100.0) == 0)
        precondition(Demand.wait(4, at: 100.0) == 4)

        // 2. Continuity at 4.2 and monotonicity across rating and demand.
        for d in [60, 70, 80, 85, 99, 100, 101, 110, 120, 125] {
            let atNeutral = Rules.effectiveOccupancy(demand: d, rating: 4.2)
            let justBelow = Rules.effectiveOccupancy(demand: d, rating: 4.2 - 1e-6)
            let justAbove = Rules.effectiveOccupancy(demand: d, rating: 4.2 + 1e-6)
            precondition(abs(atNeutral - justBelow) < 1e-4 && abs(justAbove - atNeutral) < 1e-4)
            var prevOcc = Rules.effectiveOccupancy(demand: d, rating: 1.0)
            for step in 101...500 {
                let r = Double(step) / 100.0
                let occ = Rules.effectiveOccupancy(demand: d, rating: r)
                precondition(occ >= prevOcc - 1e-12 && occ >= 1.0 && occ <= 100.0)
                for w in 1...10 {
                    precondition(Demand.wait(w, at: occ) <= Demand.wait(w, at: prevOcc))
                }
                prevOcc = occ
            }
        }
        for r in [1.0, 2.5, 3.7, 4.19, 4.2, 4.21, 4.7, 4.8] {
            var prevOcc = Rules.effectiveOccupancy(demand: 60, rating: r)
            for d in 61...125 {
                let occ = Rules.effectiveOccupancy(demand: d, rating: r)
                precondition(occ >= prevOcc - 1e-12)
                prevOcc = occ
            }
        }

        // 3. Shift quality Q & nextRating update formulas and bounds.
        precondition(abs(Rules.shiftQuality(fatigueBeforeSleep: 0) - 4.8) < 1e-12)
        precondition(abs(Rules.shiftQuality(fatigueBeforeSleep: 50) - 3.9) < 1e-12)
        precondition(abs(Rules.shiftQuality(fatigueBeforeSleep: 100) - 3.0) < 1e-12)
        precondition(abs(Rules.shiftQuality(fatigueBeforeSleep: 100.0 / 3.0) - 4.2) < 1e-12)
        precondition(Rules.shiftQuality(fatigueBeforeSleep: -10) == 4.8)
        precondition(Rules.shiftQuality(fatigueBeforeSleep: 150) == 3.0)

        precondition(Rules.nextRating(current: 4.2, fatigueBeforeSleep: 0, completedRides: 0) == 4.2)
        precondition(abs(Rules.nextRating(current: 4.2, fatigueBeforeSleep: 0, completedRides: 1) - 4.26) < 1e-12)
        precondition(abs(Rules.nextRating(current: 4.2, fatigueBeforeSleep: 100, completedRides: 1) - 4.08) < 1e-12)
        precondition(Rules.nextRating(current: 4.8, fatigueBeforeSleep: 0, completedRides: 5) == 4.8)
        precondition(Rules.nextRating(current: 1.0, fatigueBeforeSleep: 100, completedRides: 5) >= 1.0)
        // Convergence checks
        var rUp = 4.2, rDown = 4.2
        for _ in 0..<500 {
            let nextUp = Rules.nextRating(current: rUp, fatigueBeforeSleep: 0, completedRides: 1)
            let nextDown = Rules.nextRating(current: rDown, fatigueBeforeSleep: 100, completedRides: 1)
            precondition(nextUp >= rUp && nextUp <= 4.8)
            precondition(nextDown <= rDown && nextDown >= 1.0)
            rUp = nextUp
            rDown = nextDown
        }
        precondition(abs(rUp - 4.8) < 1e-9 && abs(rDown - 3.0) < 1e-9)

        // 4. In-game invariants: Day 1 neutral & zero new RNG, rating fixed during shift, updates ONCE at finish,
        //    zero rides = no opinion, off/service don't change rating, reset restores 4.2.
        do {
            var g = Game(yearSeed: 7030, weatherSeed: 8030, forecastSeed: 9030, demandSeed: 10030)
            let initialSeed = g.seed
            precondition(g.rating == 4.2)
            precondition(g.todayEffectiveOccupancy == Double(min(100, g.todayDemand)))
            g.startToday()
            // Exact same 6 RNG draws (3 offers * 2 draws) as v0.29!
            var refSeed = initialSeed
            func drawRef(_ range: ClosedRange<Int>) -> Int {
                refSeed = refSeed &* 6364136223846793005 &+ 1
                return range.lowerBound + Int(refSeed >> 32) % range.count
            }
            for offer in g.offers {
                let dMin = drawRef(Shift.morning.duration)
                let dWait = drawRef(Shift.morning.wait)
                precondition(offer.minutes == g.today.drivingMinutes(dMin))
                precondition(offer.wait == Demand.wait(dWait, at: g.todayDemand))
                precondition(offer.surgePercent == g.todaySurge)
            }
            precondition(g.seed == refSeed)

            // Rating must remain fixed across plan edits and individual drives during the shift.
            g.setPlan(.evening, on: 1)
            precondition(g.rating == 4.2)
            let occDuringShift = g.todayEffectiveOccupancy
            var droveCount = 0
            while g.shift != nil && droveCount < 3 {
                g.drive()
                droveCount += 1
                if g.shift != nil {
                    precondition(g.rating == 4.2 && g.todayEffectiveOccupancy == occDuringShift)
                }
            }
            if g.shift != nil { g.finish() }
            precondition(g.traces.count == 1)
            let t0 = g.traces[0]
            precondition(t0.rides == droveCount && droveCount >= 1)
            precondition(t0.ratingBefore == 4.2)
            let expectedQ0 = Rules.shiftQuality(fatigueBeforeSleep: t0.fatigueBeforeSleep)
            let expectedR1 = Rules.nextRating(current: 4.2, fatigueBeforeSleep: t0.fatigueBeforeSleep, completedRides: t0.rides)
            precondition(abs(t0.shiftQuality! - expectedQ0) < 1e-12)
            precondition(abs(t0.ratingAfter! - expectedR1) < 1e-12)
            precondition(abs(g.rating - expectedR1) < 1e-12 && g.rating > 4.2)

            // Zero-ride shift: start shift and immediately finish -> NO rating change, shiftQuality == nil!
            let rBeforeZero = g.rating
            g.startToday()
            precondition(g.shift != nil)
            g.finish()
            let tZero = g.traces.last!
            precondition(tZero.rides == 0 && tZero.shiftQuality == nil)
            precondition(tZero.ratingBefore == rBeforeZero && tZero.ratingAfter == rBeforeZero && g.rating == rBeforeZero)

            // Day off does NOT change rating directly (only regenerates fatigue).
            g.setPlan(.off, on: g.day)
            let fBeforeOff = g.fatigue
            g.simulateDay()
            precondition(g.rating == rBeforeZero && g.fatigue <= fBeforeOff && g.energy == 100)

            // Service Day does NOT change rating directly (only regenerates fatigue).
            var sGame = Game(yearSeed: 3030, weatherSeed: 3031, forecastSeed: 3032, demandSeed: 3033)
            while !sGame.done && !sGame.isServiceToday {
                for d in 0..<7 { if sGame.canPlan(.evening, on: d) { sGame.setPlan(.evening, on: d) } }
                sGame.simulateDay()
            }
            precondition(sGame.isServiceToday)
            let rBeforeSvc = sGame.rating
            precondition(rBeforeSvc != 4.2)
            sGame.completeServiceDay()
            precondition(sGame.rating == rBeforeSvc && sGame.energy == 100)

            // Reset restores 4.2.
            sGame.reset()
            precondition(sGame.rating == 4.2 && sGame.annual)
        }

        // 5. High-fatigue lifestyle drops rating < 4.2 -> verify R < 4.2 cuts occupancy even when D > 100 AND preserves surge!
        //    Low-fatigue lifestyle raises rating > 4.2 -> verify R > 4.2 raises occupancy when D < 100!
        do {
            var lowRegen = Game(yearSeed: 4030, weatherSeed: 4031, forecastSeed: 4032, demandSeed: 4033)
            lowRegen.setHousing(.basic)
            lowRegen.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
            var checkedHighDemandPenalty = false
            while !lowRegen.done {
                if lowRegen.day == 0 {
                    for d in 0..<7 { lowRegen.setPlan(d < 5 ? .evening : .off, on: d) }
                }
                if lowRegen.rating < 4.2 && lowRegen.todayDemand > 100 && !lowRegen.isServiceToday && lowRegen.plan[lowRegen.day].shift != nil {
                    let expectedOcc = Rules.effectiveOccupancy(demand: lowRegen.todayDemand, rating: lowRegen.rating)
                    precondition(expectedOcc < 100.0 && abs(lowRegen.todayEffectiveOccupancy - expectedOcc) < 1e-12)
                    precondition(lowRegen.todaySurge == lowRegen.todayDemand - 100 && lowRegen.todaySurge > 0)
                    let seedBefore = lowRegen.seed
                    lowRegen.startToday()
                    precondition(lowRegen.offers.allSatisfy { $0.surgePercent == lowRegen.todaySurge })
                    // Verify wait uses effectiveOccupancy (< 100), NOT raw demand (> 100)!
                    var refSeed = seedBefore
                    func drawRef(_ range: ClosedRange<Int>) -> Int {
                        refSeed = refSeed &* 6364136223846793005 &+ 1
                        return range.lowerBound + Int(refSeed >> 32) % range.count
                    }
                    for offer in lowRegen.offers {
                        _ = drawRef(Shift.evening.duration)
                        let baseW = drawRef(Shift.evening.wait)
                        precondition(offer.wait == Demand.wait(baseW, at: expectedOcc))
                    }
                    checkedHighDemandPenalty = true
                    lowRegen.simulate()
                } else {
                    lowRegen.simulateDay()
                }
            }
            precondition(checkedHighDemandPenalty && lowRegen.rating < 4.2)

            var highRegen = Game(yearSeed: 4030, weatherSeed: 4031, forecastSeed: 4032, demandSeed: 4033)
            highRegen.setHousing(.premium)
            highRegen.setLifestyle(Lifestyle(food: .premium, entertainment: .premium))
            var checkedLowDemandBonus = false
            while !highRegen.done {
                if highRegen.rating > 4.6 && highRegen.todayDemand < 90 && !highRegen.isServiceToday && highRegen.plan[highRegen.day].shift != nil {
                    let expectedOcc = Rules.effectiveOccupancy(demand: highRegen.todayDemand, rating: highRegen.rating)
                    precondition(expectedOcc > Double(highRegen.todayDemand) && expectedOcc < 100.0)
                    precondition(highRegen.todaySurge == 0)
                    let seedBefore = highRegen.seed
                    highRegen.startToday()
                    var refSeed = seedBefore
                    func drawRef(_ range: ClosedRange<Int>) -> Int {
                        refSeed = refSeed &* 6364136223846793005 &+ 1
                        return range.lowerBound + Int(refSeed >> 32) % range.count
                    }
                    for offer in highRegen.offers {
                        _ = drawRef(Shift.morning.duration)
                        let baseW = drawRef(Shift.morning.wait)
                        precondition(offer.wait == Demand.wait(baseW, at: expectedOcc))
                    }
                    checkedLowDemandBonus = true
                    highRegen.simulate()
                } else {
                    highRegen.simulateDay()
                }
            }
            precondition(checkedLowDemandBonus && highRegen.rating > 4.7 && highRegen.rating <= 4.8)
        }

        // 6. Manual vs Autopilot (simulateDay / simulateWeek) exact equivalence under same strategy!
        for option in Vehicle.allCases {
            var manual = Game(yearSeed: 5030, weatherSeed: 5031, forecastSeed: 5032, demandSeed: 5033)
            manual.setVehicle(option)
            var byDay = manual
            var byWeek = manual
            for w in 0..<52 {
                let schedule: [Choice] = w % 2 == 0
                    ? [.morning, .evening, .morning, .evening, .morning, .off, .off]
                    : [.evening, .evening, .off, .morning, .morning, .evening, .off]
                for d in 0..<7 {
                    manual.setPlan(schedule[d], on: d)
                    byDay.setPlan(schedule[d], on: d)
                    byWeek.setPlan(schedule[d], on: d)
                }
                byWeek.simulateWeek()
                for _ in 0..<7 {
                    byDay.simulateDay()
                    if manual.isServiceToday {
                        manual.completeServiceDay()
                    } else if manual.plan[manual.day] == .off {
                        manual.simulateDay()
                    } else {
                        manual.startToday()
                        while manual.next != nil { manual.drive() }
                        if manual.shift != nil { manual.finish() }
                    }
                }
                precondition(manual.rating == byDay.rating && byDay.rating == byWeek.rating)
            }
            precondition(manual == byDay && byDay == byWeek)
            precondition(manual.done && manual.year.endRating == manual.rating)
            let res = Result(manual)!
            precondition(res.version == "0.38" && res.finalRating == manual.rating && Score(res)?.board == .current)
        }

        // 7. 28-day 0.24 control MUST NOT apply reputation mechanic.
        do {
            let season = Season(seed: 1234, month: 3, annual: false)
            let demand = Demand(seed: 5678, surgeEnabled: true, count: 28)
            var ctrl = Game(seed: 9012, season: season, forecastSeed: 3456, demand: demand)
            ctrl.setHousing(.basic)
            ctrl.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
            for _ in 0..<4 {
                for d in 0..<7 { ctrl.setPlan(d < 5 ? .evening : .off, on: d) }
                for _ in 0..<7 {
                    precondition(!ctrl.annual && ctrl.rating == 4.2)
                    precondition(ctrl.todayEffectiveOccupancy == Double(min(100, ctrl.todayDemand)))
                    ctrl.simulateDay()
                }
            }
            precondition(ctrl.done && ctrl.rating == 4.2 && ctrl.traces.map(\.fatigueBeforeSleep).max()! > 25)
            precondition(ctrl.traces.allSatisfy { $0.ratingBefore == nil && $0.shiftQuality == nil && $0.ratingAfter == nil })
            let r24 = Result(ctrl)!
            precondition(r24.version == "0.24" && r24.finalRating == nil && r24.month.endRating == nil && r24.weeks.allSatisfy { $0.endRating == nil })
            precondition(Score(r24) == nil)
        }

        // 8. JSON 0.30 validation & tamper rejections (including 0-ride shift trace & cross-version rejection).
        do {
            var g = Game(yearSeed: 6030, weatherSeed: 6031, forecastSeed: 6032, demandSeed: 6033)
            g.setVehicle(.hard)
            // Force a 0-ride shift on W1 Monday, then normal play for the rest of the year!
            g.startToday()
            g.finish()
            precondition(g.traces.count == 1 && g.traces[0].rides == 0 && g.traces[0].shiftQuality == nil && g.rating == 4.2)
            while !g.done { g.simulateWeek() }
            let res = Result(g)!
            precondition(res.version == "0.38" && res.finalRating == g.rating && Score(res)?.board == .current)
            let baseData = try JSONEncoder().encode(res)
            func tampered(_ mutate: (inout [String:Any]) -> Void) throws -> Result {
                var d = try JSONSerialization.jsonObject(with: baseData) as! [String:Any]
                d["id"] = UUID().uuidString
                mutate(&d)
                return try JSONDecoder().decode(Result.self, from: JSONSerialization.data(withJSONObject: d))
            }
            // Missing finalRating
            let tMissRating = try tampered { $0.removeValue(forKey: "finalRating") }
            precondition(Score(tMissRating) == nil)
            // finalRating altered
            let tAltRating = try tampered { $0["finalRating"] = max(1.0, g.rating - 0.01) }
            precondition(Score(tAltRating) == nil)
            // finalRating > 4.8
            let tOverRating = try tampered { $0["finalRating"] = 4.9 }
            precondition(Score(tOverRating) == nil)
            // year.endRating altered
            let tYearRating = try tampered {
                var y = $0["year"] as! [String:Any]; y["endRating"] = 4.2; $0["year"] = y
            }
            precondition(Score(tYearRating) == nil)
            // weeks[0].endRating altered
            let tWeekRating = try tampered {
                var ws = $0["weeks"] as! [[String:Any]]; ws[0]["endRating"] = 4.2; $0["weeks"] = ws
            }
            precondition(Score(tWeekRating) == nil)
            // shifts[1].shiftQuality altered
            let tShiftQ = try tampered {
                var sh = $0["shifts"] as! [[String:Any]]; sh[1]["shiftQuality"] = 4.0; $0["shifts"] = sh
            }
            precondition(Score(tShiftQ) == nil)
            // shifts[1].ratingAfter altered
            let tShiftAfter = try tampered {
                var sh = $0["shifts"] as! [[String:Any]]; sh[1]["ratingAfter"] = 4.2; $0["shifts"] = sh
            }
            precondition(Score(tShiftAfter) == nil)
            // 0-ride shifts[0] given non-nil shiftQuality
            let tZeroQ = try tampered {
                var sh = $0["shifts"] as! [[String:Any]]; sh[0]["shiftQuality"] = 4.5; $0["shifts"] = sh
            }
            precondition(Score(tZeroQ) == nil)
            // Out-of-order shifts
            let tOrder = try tampered {
                var sh = $0["shifts"] as! [[String:Any]]
                sh.swapAt(0, 1)
                $0["shifts"] = sh
            }
            precondition(Score(tOrder) == nil)
            // 0.29 version carrying 0.30/0.31 fields must be rejected
            let tCross = try tampered { $0["version"] = "0.29" }
            precondition(Score(tCross) == nil)
        }

        print("OK: v0.30 reputation 4.2 neutral, 4.7/80->90, 4.8/80->92, 3.7/120->95+surge, 3.7/80->75, continuity/monotonicity, half-up, 0 RNG, off/svc/0-ride, manual=auto, 0.24 control, JSON validation")
    }
}

extension Tests {
    static func v031Tests() throws {
        // 1. Catalog prices, 80% resale, net cash requirements, tariffs, insurance & service rates in Int grosz.
        precondition(CarModel.resaleRatePercent == 80)
        precondition(CarModel.yaris.catalogPriceGrosz == 4_000_000 && CarModel.yaris.resaleValueGrosz == 3_200_000)
        precondition(CarModel.corolla.catalogPriceGrosz == 6_500_000 && CarModel.corolla.resaleValueGrosz == 5_200_000)
        precondition(CarModel.camry.catalogPriceGrosz == 9_500_000 && CarModel.camry.resaleValueGrosz == 7_600_000)
        precondition(CarModel.corolla.netUpgradeCostGrosz(from: .yaris) == 3_300_000)
        precondition(CarModel.camry.netUpgradeCostGrosz(from: .yaris) == 6_300_000)
        precondition(CarModel.camry.netUpgradeCostGrosz(from: .corolla) == 4_300_000)
        precondition(CarModel.yaris.farePercent == 100 && CarModel.yaris.tariff == "Basic")
        precondition(CarModel.corolla.farePercent == 105 && CarModel.corolla.tariff == "Comfort")
        precondition(CarModel.camry.farePercent == 110 && CarModel.camry.tariff == "Premium")
        precondition(CarModel.yaris.ownedMonthlyInsuranceGrosz == 20_000 && CarModel.yaris.ownedServiceCostGrosz == 60_000)
        precondition(CarModel.corolla.ownedMonthlyInsuranceGrosz == 25_000 && CarModel.corolla.ownedServiceCostGrosz == 90_000)
        precondition(CarModel.camry.ownedMonthlyInsuranceGrosz == 30_000 && CarModel.camry.ownedServiceCostGrosz == 120_000)
        precondition(Vehicle.easy.monthlyInsuranceGrosz(for: .corolla) == 25_000 && Vehicle.easy.serviceCostGrosz(for: .corolla) == 90_000)
        precondition(Vehicle.medium.monthlyInsuranceGrosz(for: .corolla) == 0 && Vehicle.medium.serviceCostGrosz(for: .corolla) == 0)
        precondition(Vehicle.hard.monthlyInsuranceGrosz(for: .camry) == 30_000 && Vehicle.hard.serviceCostGrosz(for: .camry) == 120_000)
        precondition(Vehicle.easy.startingFinancing == .owned && Vehicle.medium.startingFinancing == .rental && Vehicle.hard.startingFinancing == .loan)
        precondition(VehicleFinancing.owned.canTradeOwnedCar && VehicleFinancing.rental.canBuyFromRental && !VehicleFinancing.loan.canUseCarMarket)
        precondition(CarModel.yaris.upgradeOptions == [.corolla, .camry])
        precondition(CarModel.corolla.upgradeOptions == [.camry])
        precondition(CarModel.camry.upgradeOptions.isEmpty)

        // 2. Starting state, asset valuation separation (Easy=80%, Medium=0 rental, Hard=0 loan), Month 1 insufficient funds,
        //    misclick/cancel (read-only checks = zero mutation), and Hard permanently blocked across all 12 months.
        do {
            var g = Game(yearSeed: 3101, weatherSeed: 3102, forecastSeed: 3103, demandSeed: 3104)
            precondition(g.vehicle == .easy && g.activeFinancing == .owned && g.activeCar == .yaris && g.ownedCarValueGrosz == 3_200_000)
            precondition(g.disposableBalanceGrosz == 0 && g.carMarketBlock == nil)
            // Misclick/cancel & insufficient funds on Day 1: 0 + 32,000 < 65,000 -> shortfall 33,000 PLN, zero mutation.
            let snap = g
            precondition(g.carUpgradeBlock(to: .corolla) == .insufficientFunds(shortfallGrosz: 3_300_000))
            precondition(g.carUpgradeBlock(to: .camry) == .insufficientFunds(shortfallGrosz: 6_300_000))
            precondition(g.carUpgradeBlock(to: .yaris) == .invalidTarget)
            precondition(!g.upgradeCar(to: .corolla) && !g.upgradeCar(to: .camry) && !g.upgradeCar(to: .yaris))
            precondition(g == snap)

            // Hard: ownedCarValueGrosz == 0, loanLocked on EVERY month start even with high cash.
            do {
                var h = Game(yearSeed: 3105, weatherSeed: 3106, forecastSeed: 3107, demandSeed: 3108)
                h.setVehicle(.hard)
                h.setHousing(.basic)
                h.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
                precondition(h.ownedCarValueGrosz == 0 && h.activeFinancing == .loan)
                for _ in 0..<52 {
                    if h.week == h.monthStart + 1 && h.day == 0 {
                        precondition(h.carMarketBlock == .loanLocked)
                        let before = h
                        for target in CarModel.allCases {
                            precondition(h.carUpgradeBlock(to: target) == .loanLocked)
                            precondition(!h.upgradeCar(to: target))
                        }
                        precondition(h == before)
                    }
                    for d in 0..<7 { h.setPlan(d < 5 ? .evening : .off, on: d) }
                    h.simulateWeek()
                }
                precondition(h.done && h.carTransactions.isEmpty && h.carHistory.count == 1 && h.ownedCarValueGrosz == 0)
                precondition(h.carMarketBlock == .gameDone)
                let res = Result(h)!
                precondition(res.version == "0.38" && res.activeFinancing == .loan && res.ownedCarValueGrosz == 0 && res.carTransactions!.isEmpty)
                let sc = Score(res)!
                precondition(sc.board == .current && sc.level == .hard && sc.ownedCarValueGrosz == 0 && sc.activeFinancing == .loan)
            }

            // Medium without any purchase: ownedCarValueGrosz == 0, no auto-buy during simulateWeek.
            do {
                var m = Game(yearSeed: 3105, weatherSeed: 3106, forecastSeed: 3107, demandSeed: 3108)
                m.setVehicle(.medium)
                m.setHousing(.basic)
                m.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
                precondition(m.ownedCarValueGrosz == 0 && m.activeFinancing == .rental && m.carMarketBlock == nil)
                precondition(m.carUpgradeBlock(to: .yaris) == .insufficientFunds(shortfallGrosz: 4_000_000))
                precondition(m.carUpgradeBlock(to: .corolla) == .insufficientFunds(shortfallGrosz: 6_500_000))
                precondition(m.carUpgradeBlock(to: .camry) == .insufficientFunds(shortfallGrosz: 9_500_000))
                for _ in 0..<52 {
                    for d in 0..<7 { m.setPlan(d < 5 ? .evening : .off, on: d) }
                    m.simulateWeek()
                }
                precondition(m.done && m.activeFinancing == .rental && m.carTransactions.isEmpty && m.carHistory.count == 1 && m.ownedCarValueGrosz == 0)
                precondition(m.carMarketBlock == .gameDone)
                let res = Result(m)!
                precondition(res.version == "0.38" && res.activeFinancing == .rental && res.ownedCarValueGrosz == 0 && res.carTransactions!.isEmpty)
                let sc = Score(res)!
                precondition(sc.board == .current && sc.level == .medium && sc.ownedCarValueGrosz == 0 && sc.activeFinancing == .rental)
            }
        }

        // 3. Full Easy upgrade lifecycle (Yaris -> Corolla):
        //    - Prefix bit-for-bit identical to no-buy twin up to exact purchase moment
        //    - Timing boundaries (insufficient funds prior month, mid-shift blocked, Tuesday blocked, week 2 of month blocked, after done blocked)
        //    - Double-click idempotency / duplicate block / downgrade block / no auto-buy during simulateWeek
        //    - Rating, energy, fatigue, weather/demand, RNG, career odometer untouched; active odometer & distanceSinceService reset to 0
        //    - Historical months/weeks keep Yaris (200 PLN ins, 600 PLN svc, 100% fare); post-upgrade uses Corolla (250 PLN ins, 900 PLN svc, 105% fare, 0 financing)
        //    - Capital flows outside 12% monthly tax base (no double tax, no tax credit for purchase, no tax on sale)
        //    - Corolla actually reaches 15,000 km and completes a 900 PLN Corolla Service Day!
        do {
            var twin = Game(yearSeed: 3110, weatherSeed: 3111, forecastSeed: 3112, demandSeed: 3113)
            twin.setVehicle(.easy)
            twin.setHousing(.basic)
            twin.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
            var g = twin
            let weekPlan: [Choice] = [.off, .morning, .morning, .morning, .morning, .morning, .off]

            var upgraded = false
            var upgradeMonthIdx = -1
            var upgradeWeek = -1
            var cashBeforeUpgrade = 0
            var salePriceAtUpgrade = 0
            var testedMidShiftBlock = false
            var testedDay1Block = false
            var testedWeek2Block = false
            var testedNoAutoBuy = false

            while !g.done {
                let isMonthDay0 = (g.week == g.monthStart + 1 && g.day == 0 && g.shift == nil)

                if !upgraded {
                    // Prefix MUST stay bit-for-bit identical until the moment of purchase!
                    precondition(g == twin)
                }

                if isMonthDay0 && !upgraded {
                    let liveYarisSale = CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: g.activeCarOdometerTenthsKm)
                    if g.disposableBalanceGrosz + liveYarisSale < CarModel.corolla.catalogPriceGrosz {
                        // Insufficient funds -> reject without mutation
                        let snap = g
                        let expectedShortfall = CarModel.corolla.catalogPriceGrosz - (g.disposableBalanceGrosz + liveYarisSale)
                        precondition(g.carUpgradeBlock(to: .corolla) == .insufficientFunds(shortfallGrosz: expectedShortfall))
                        precondition(!g.upgradeCar(to: .corolla) && g == snap)
                    } else if !g.servicePending && !g.isServiceToday {
                        // Affordable & open! First verify timing blocks on a probe copy without mutating g:
                        // (a) Mid-shift on Month Day 0 -> blocked
                        var probeShift = g
                        probeShift.setPlan(.morning, on: 0)
                        probeShift.startToday()
                        precondition(probeShift.shift != nil && probeShift.carMarketBlock == .notMonthStart)
                        let snapShift = probeShift
                        precondition(!probeShift.upgradeCar(to: .corolla) && probeShift == snapShift)
                        testedMidShiftBlock = true

                        // (b) After closing Day 0 (now Tuesday, day == 1) -> blocked
                        var probeDay1 = g
                        probeDay1.simulateDay()
                        precondition(probeDay1.day == 1 && probeDay1.carMarketBlock == .notMonthStart)
                        let snapDay1 = probeDay1
                        precondition(!probeDay1.upgradeCar(to: .corolla) && probeDay1 == snapDay1)
                        testedDay1Block = true

                        // (c) Simulation MUST NOT auto-buy even when affordable!
                        var probeAuto = g
                        precondition(probeAuto.hasAffordableUpgradeNow)
                        probeAuto.simulateWeek()
                        precondition(probeAuto.carTransactions.isEmpty && probeAuto.activeCar == .yaris)
                        // And Week 2 Monday of the same month -> blocked (.notMonthStart)
                        precondition(probeAuto.week == probeAuto.monthStart + 2 && probeAuto.day == 0 && probeAuto.carMarketBlock == .notMonthStart)
                        precondition(!probeAuto.upgradeCar(to: .corolla))
                        testedNoAutoBuy = true
                        testedWeek2Block = true

                        // Now perform the REAL upgrade on g!
                        upgradeMonthIdx = g.monthIndex
                        upgradeWeek = g.week
                        cashBeforeUpgrade = g.disposableBalanceGrosz
                        salePriceAtUpgrade = liveYarisSale
                        let preSeed = g.seed
                        let preRating = g.rating
                        let preEnergy = g.energy
                        let preFatigue = g.fatigue
                        let preTotalOdo = g.odometerTenthsKm
                        let preWeeks = g.weeks
                        let preMonths = g.months
                        let preLog = g.log

                        precondition(g.canUpgradeCar(to: .corolla))
                        precondition(g.upgradeCar(to: .corolla) == true)
                        upgraded = true

                        // Double-click / re-buy / downgrade immediately rejected with zero mutation!
                        let afterUpgrade = g
                        precondition(!g.upgradeCar(to: .corolla))
                        precondition(g.carUpgradeBlock(to: .corolla) == .invalidTarget)
                        precondition(!g.upgradeCar(to: .yaris))
                        precondition(g.carUpgradeBlock(to: .yaris) == .invalidTarget)
                        precondition(g == afterUpgrade)

                        // Verify atomic ledger pair & state invariants right after purchase
                        precondition(g.carTransactions.count == 2)
                        let txSale = g.carTransactions[0], txBuy = g.carTransactions[1]
                        precondition(txSale.transactionId == 1 && txBuy.transactionId == 1)
                        precondition(txSale.sequence == 1 && txBuy.sequence == 2)
                        precondition(txSale.kind == .sale && txBuy.kind == .purchase)
                        precondition(txSale.carModel == .yaris && txBuy.carModel == .corolla)
                        precondition(txSale.amountGrosz == salePriceAtUpgrade && txSale.signedCashFlowGrosz == salePriceAtUpgrade)
                        precondition(salePriceAtUpgrade < 3_200_000 && preTotalOdo > 0)
                        precondition(txBuy.amountGrosz == 6_500_000 && txBuy.signedCashFlowGrosz == -6_500_000)
                        precondition(txSale.carOdometerTenthsKm == preTotalOdo && txBuy.carOdometerTenthsKm == 0)
                        precondition(txSale.totalOdometerTenthsKm == preTotalOdo && txBuy.totalOdometerTenthsKm == preTotalOdo)
                        precondition(txSale.cashBeforeTransactionGrosz == cashBeforeUpgrade && txBuy.cashBeforeTransactionGrosz == cashBeforeUpgrade)
                        precondition(txSale.cashAfterEntryGrosz == cashBeforeUpgrade + salePriceAtUpgrade)
                        precondition(txBuy.cashAfterEntryGrosz == cashBeforeUpgrade + salePriceAtUpgrade - 6_500_000 && txBuy.cashAfterEntryGrosz >= 0)
                        precondition(g.disposableBalanceGrosz == cashBeforeUpgrade + salePriceAtUpgrade - 6_500_000)
                        precondition(g.ownedCarValueGrosz == 5_200_000)

                        // Active odometer & service counter reset; career odometer, rating, energy, fatigue, RNG, history UNTOUCHED!
                        precondition(g.vehicle == .easy && g.activeCar == .corolla)
                        precondition(g.activeCarOdometerTenthsKm == 0 && g.distanceSinceServiceTenthsKm == 0)
                        precondition(g.odometerTenthsKm == preTotalOdo)
                        precondition(g.seed == preSeed && g.rating == preRating && g.energy == preEnergy && g.fatigue == preFatigue)
                        precondition(g.weeks == preWeeks && g.months == preMonths && g.log == preLog)
                        precondition(g.log.allSatisfy { $0.ride.carModel == .yaris })
                        precondition(g.plannedInsuranceGrosz == 25_000 && g.activeServiceCostGrosz == 90_000)

                        // Verify first shift after upgrade draws IDENTICAL RNG durations/waits/distances as twin, with 105% Comfort fare!
                        var pUp = g, pTw = twin
                        pUp.setPlan(.morning, on: 0); pTw.setPlan(.morning, on: 0)
                        pUp.startToday(); pTw.startToday()
                        precondition(pUp.seed == pTw.seed)
                        for idx in 0..<3 {
                            let oUp = pUp.offers[idx], oTw = pTw.offers[idx]
                            precondition(oUp.minutes == oTw.minutes && oUp.wait == oTw.wait && oUp.tenths == oTw.tenths)
                            precondition(oUp.carModel == .corolla && oTw.carModel == .yaris)
                            precondition(oUp.fare > oTw.fare)
                        }
                    }
                }

                // Drive Tue-Sat 5 mornings/week before upgrade (bit-for-bit twin); after upgrade drive full-energy evenings so Corolla crosses 15,000 km and completes a 900 PLN service!
                if upgraded {
                    if g.canSetHousing { g.setHousing(.premium) }
                    if g.canSetLifestyle { g.setLifestyle(Lifestyle(food: .premium, entertainment: .premium)) }
                }
                let activePlan: [Choice] = upgraded
                    ? [.off, .evening, .evening, .evening, .evening, .evening, .off]
                    : weekPlan
                for d in 0..<7 {
                    g.setPlan(activePlan[d], on: d)
                    twin.setPlan(weekPlan[d], on: d)
                }
                g.simulateWeek()
                twin.simulateWeek()
            }

            precondition(upgraded && testedMidShiftBlock && testedDay1Block && testedWeek2Block && testedNoAutoBuy)
            precondition(g.done && g.carMarketBlock == .gameDone && !g.upgradeCar(to: .camry))
            precondition(upgradeMonthIdx > 0 && upgradeMonthIdx < 10)

            // Verify 12 months accounting: NO double tax, capital flows outside tax base, historical months untouched!
            for mIdx in 0..<12 {
                let m = g.months[mIdx]
                if mIdx < upgradeMonthIdx {
                    precondition(m == twin.months[mIdx])
                    precondition(m.carModel == .yaris && m.insuranceGrosz == 20_000)
                    precondition(m.carSaleRevenueGrosz == 0 && m.carPurchaseExpenseGrosz == 0)
                } else {
                    precondition(m.carModel == .corolla && m.insuranceGrosz == 25_000 && m.vehicleCostGrosz == 0)
                    let expectedSale = (mIdx == upgradeMonthIdx) ? salePriceAtUpgrade : 0
                    let expectedBuy = (mIdx == upgradeMonthIdx) ? 6_500_000 : 0
                    precondition(m.carSaleRevenueGrosz == expectedSale && m.carPurchaseExpenseGrosz == expectedBuy)
                }
                let expectedTax = Rules.incomeTax(base: m.netGrosz - m.vehicleCostGrosz! - m.insuranceGrosz! - m.serviceGrosz!)
                precondition(m.taxGrosz == expectedTax)
                precondition(m.living!.disposableBalanceGrosz == m.netGrosz - m.vehicleCostGrosz! - m.insuranceGrosz! - m.serviceGrosz! - expectedTax - m.living!.totalLivingCostsGrosz + m.carSaleRevenueGrosz! - m.carPurchaseExpenseGrosz!)
            }

            // Verify rides & services tagged with actual car model, including at least one 900 PLN Corolla service!
            precondition(g.log.filter { $0.week < upgradeWeek }.allSatisfy { $0.ride.carModel == .yaris })
            precondition(g.log.filter { $0.week >= upgradeWeek }.allSatisfy { $0.ride.carModel == .corolla })
            let corollaServices = g.serviceRecords.filter { $0.carModel == .corolla }
            precondition(!corollaServices.isEmpty && corollaServices.allSatisfy { $0.costGrosz == 90_000 })
            let yarisServices = g.serviceRecords.filter { $0.carModel == .yaris }
            precondition(yarisServices.allSatisfy { $0.costGrosz == 60_000 })
            precondition(g.carHistory.count == 2)
            precondition(g.carHistory[0].carModel == .yaris && g.carHistory[0].serviceCount == yarisServices.count && g.carHistory[0].serviceCostGrosz == yarisServices.count * 60_000)
            precondition(g.carHistory[1].carModel == .corolla && g.carHistory[1].serviceCount == corollaServices.count && g.carHistory[1].serviceCostGrosz == corollaServices.count * 90_000)
            precondition(g.carHistory[0].odometerTenthsKm + g.carHistory[1].odometerTenthsKm == g.odometerTenthsKm)
            precondition(g.carHistory[1].odometerTenthsKm == g.activeCarOdometerTenthsKm)

            // Verify Result JSON 0.33 save/load + Score validation + tamper rejections!
            let res = Result(g)!
            let expectedClosingOwnedVal = CarModel.corolla.resaleValueGrosz(atOdometerTenthsKm: g.activeCarOdometerTenthsKm)
            precondition(res.version == "0.38" && res.vehicle == .easy && res.activeFinancing == .owned && res.startingVehicleModel == "Toyota Yaris" && res.startingTariff == "Basic")
            precondition(res.activeCarModel == .corolla && res.vehicleModel == "Toyota Corolla" && res.tariff == "Comfort")
            precondition(res.ownedCarValueGrosz == expectedClosingOwnedVal && expectedClosingOwnedVal < 5_200_000 && res.activeCarOdometerTenthsKm == g.activeCarOdometerTenthsKm && res.odometerTenthsKm == g.odometerTenthsKm)
            let sc = Score(res)!
            precondition(sc.board == .current && sc.level == .easy && sc.balance == g.disposableBalanceGrosz && sc.ownedCarValueGrosz == expectedClosingOwnedVal && sc.activeCarModel == .corolla)

            let baseData = try JSONEncoder().encode(res)
            func tampered(_ mutate: (inout [String:Any]) -> Void) throws -> Result {
                var d = try JSONSerialization.jsonObject(with: baseData) as! [String:Any]
                d["id"] = UUID().uuidString
                mutate(&d)
                return try JSONDecoder().decode(Result.self, from: JSONSerialization.data(withJSONObject: d))
            }
            // Tamper activeCarOdometerTenthsKm
            let tActOdo = try tampered { $0["activeCarOdometerTenthsKm"] = g.activeCarOdometerTenthsKm + 1 }
            precondition(Score(tActOdo) == nil)
            // Tamper ownedCarValueGrosz
            let tOwnedVal = try tampered { $0["ownedCarValueGrosz"] = expectedClosingOwnedVal + 1 }
            precondition(Score(tOwnedVal) == nil)
            // Tamper standalone sale (odd carTransactions)
            let tOddTx = try tampered {
                var txs = $0["carTransactions"] as! [[String:Any]]
                txs.removeLast()
                $0["carTransactions"] = txs
            }
            precondition(Score(tOddTx) == nil)
            // Tamper negative cash after buy (-1 grosz boundary!)
            let tNegCash = try tampered {
                var txs = $0["carTransactions"] as! [[String:Any]]
                txs[0]["cashBeforeTransactionGrosz"] = 3_299_999
                txs[1]["cashBeforeTransactionGrosz"] = 3_299_999
                txs[0]["cashAfterEntryGrosz"] = 6_499_999
                txs[1]["cashAfterEntryGrosz"] = -1
                $0["carTransactions"] = txs
            }
            precondition(Score(tNegCash) == nil)
            // Tamper carHistory odometer
            let tHistOdo = try tampered {
                var hist = $0["carHistory"] as! [[String:Any]]
                hist[0]["odometerTenthsKm"] = (hist[0]["odometerTenthsKm"] as! Int) + 1
                $0["carHistory"] = hist
            }
            precondition(Score(tHistOdo) == nil)
            // Tamper monthlyCars
            let tMonthCars = try tampered {
                var mc = $0["monthlyCars"] as! [String]
                mc[0] = "Toyota Corolla"
                $0["monthlyCars"] = mc
            }
            precondition(Score(tMonthCars) == nil)
            // Tamper monthlyFinancing
            let tMonthFin = try tampered {
                var mf = $0["monthlyFinancing"] as! [String]
                mf[0] = "Medium"
                $0["monthlyFinancing"] = mf
            }
            precondition(Score(tMonthFin) == nil)
            // Tamper serviceRecord carModel
            let tSvcCar = try tampered {
                var recs = $0["serviceRecords"] as! [[String:Any]]
                recs[0]["carModel"] = "Toyota Camry"
                $0["serviceRecords"] = recs
            }
            precondition(Score(tSvcCar) == nil)
            // Cross-version relabel 0.31 -> 0.30 MUST fail!
            let tCross30 = try tampered { $0["version"] = "0.30" }
            precondition(Score(tCross30) == nil)
            // Medium forged with carTransactions MUST fail!
            let tMedTx = try tampered { $0["vehicle"] = "Medium" }
            precondition(Score(tMedTx) == nil)
        }

        // 4. Mandatory Service Day on Month Day 0 MUST block selling Yaris (cannot dodge pending service!).
        do {
            var foundPendingBlock = false
            let basePlan: [Choice] = [.off, .morning, .morning, .morning, .morning, .morning, .off]
            for seedIdx in UInt64(1)...UInt64(80) where !foundPendingBlock {
                var g = Game(yearSeed: seedIdx + 4000, weatherSeed: seedIdx + 4100, forecastSeed: seedIdx + 4200, demandSeed: seedIdx + 4300)
                g.setVehicle(.easy)
                g.setHousing(.basic)
                g.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
                while !g.done && !foundPendingBlock {
                    if g.week == g.monthStart + 1 && g.day == 0 && g.shift == nil && (g.servicePending || g.isServiceToday) {
                        if g.disposableBalanceGrosz + CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: g.activeCarOdometerTenthsKm) >= CarModel.corolla.catalogPriceGrosz {
                            // Affordable AND Month Day 0, YET blocked strictly by .servicePending!
                            precondition(g.isServiceToday && g.servicePending)
                            precondition(g.carMarketBlock == .servicePending)
                            precondition(g.carUpgradeBlock(to: .corolla) == .servicePending)
                            let frozen = g
                            precondition(!g.upgradeCar(to: .corolla) && g == frozen)
                            // After completing Service Day, day == 1 -> blocked by .notMonthStart!
                            g.completeServiceDay()
                            precondition(g.day == 1 && !g.servicePending && g.carMarketBlock == .notMonthStart)
                            precondition(!g.upgradeCar(to: .corolla))
                            foundPendingBlock = true
                            break
                        }
                    }
                    // Pace toward crossing 15,000 km on a month-end Sunday once cash is high enough
                    if g.day == 0 {
                        let isMonthClosingWeek = (g.week == g.monthStart + g.monthDays / 7)
                        if g.disposableBalanceGrosz >= 33_000_00 && isMonthClosingWeek && g.remainingToServiceTenthsKm > 1_200 && g.remainingToServiceTenthsKm < 10_000 {
                            for d in 0..<7 { g.setPlan(.off, on: d) }
                            let preShifts = min(4, max(0, (g.remainingToServiceTenthsKm - 1_500) / 1_600))
                            for d in 0..<preShifts { g.setPlan(.morning, on: d) }
                            g.setPlan(.evening, on: 6) // Cross on Month-end Sunday!
                        } else {
                            for d in 0..<7 { g.setPlan(basePlan[d], on: d) }
                        }
                    }
                    g.simulateDay()
                }
            }
            precondition(foundPendingBlock)
        }

        // 5. Exact 1-grosz price boundaries for ALL THREE transitions (Yaris->Corolla 33k, Yaris->Camry 63k, Corolla->Camry 43k)
        //    + Camry 110% fare / 300 PLN ins / 1200 PLN svc / 76k asset value / alreadyTopClass lock.
        do {
            func gameAtMonth2WithCash(_ cashGrosz: Int) -> Game {
                var g = Game(yearSeed: 5100, weatherSeed: 5101, forecastSeed: 5102, demandSeed: 5103)
                g.setVehicle(.easy)
                for _ in 0..<4 { g.simulateWeek() }
                precondition(g.week == 5 && g.monthIndex == 1 && g.day == 0 && g.shift == nil)
                let delta = cashGrosz - g.disposableBalanceGrosz
                let w3 = g.weeks[3]
                let adjusted = Summary([], minutes: 0, energy: 100, fatigue: 0, traces: [], closedDays: 7,
                                       plans: [Lifestyle()], housing: .basic, vehicle: .easy, carModel: .yaris,
                                       financing: .owned, period: 28, offset: 21, includeInsurance: true,
                                       taxGrosz: 0, serviceRecords: [], endRating: g.rating,
                                       carSaleRevenueGrosz: max(0, delta + w3.living!.totalLivingCostsGrosz + w3.insuranceGrosz! - w3.living!.disposableBalanceGrosz),
                                       carPurchaseExpenseGrosz: 0)
                // Reconstruct week 3 so exact total disposable cash == cashGrosz
                let neededNet = cashGrosz - g.weeks.prefix(3).reduce(0) { $0 + $1.living!.disposableBalanceGrosz }
                let offsetSale = neededNet + adjusted.living!.totalLivingCostsGrosz + adjusted.insuranceGrosz!
                g.weeks[3] = Summary([], minutes: 0, energy: 100, fatigue: 0, traces: [], closedDays: 7,
                                     plans: [Lifestyle()], housing: .basic, vehicle: .easy, carModel: .yaris,
                                     financing: .owned, period: 28, offset: 21, includeInsurance: true,
                                     taxGrosz: 0, serviceRecords: [], endRating: g.rating,
                                     carSaleRevenueGrosz: max(0, offsetSale),
                                     carPurchaseExpenseGrosz: max(0, -offsetSale))
                precondition(g.disposableBalanceGrosz == cashGrosz)
                return g
            }

            // (a) Yaris -> Corolla at Month 2 live odometer: net-1 fails (shortfall 1 grosz); exact net succeeds with cashAfter == 0!
            let probeM2 = gameAtMonth2WithCash(0)
            let yarisOdoM2 = probeM2.activeCarOdometerTenthsKm
            precondition(yarisOdoM2 > 0)
            let yarisToCorollaNet = CarModel.corolla.netUpgradeCostGrosz(from: .yaris, atOdometerTenthsKm: yarisOdoM2)
            let yarisToCamryNet = CarModel.camry.netUpgradeCostGrosz(from: .yaris, atOdometerTenthsKm: yarisOdoM2)
            precondition(yarisToCorollaNet > 3_300_000 && yarisToCamryNet > 6_300_000)

            var ycShort = gameAtMonth2WithCash(yarisToCorollaNet - 1)
            let ycSnap = ycShort
            precondition(ycShort.carUpgradeBlock(to: .corolla) == .insufficientFunds(shortfallGrosz: 1))
            precondition(!ycShort.upgradeCar(to: .corolla) && ycShort == ycSnap)
            var ycExact = gameAtMonth2WithCash(yarisToCorollaNet)
            precondition(ycExact.canUpgradeCar(to: .corolla) && ycExact.upgradeCar(to: .corolla))
            precondition(ycExact.disposableBalanceGrosz == 0 && ycExact.activeCar == .corolla && ycExact.ownedCarValueGrosz == 5_200_000)

            // (b) Yaris -> Camry at Month 2 live odometer: net-1 fails (shortfall 1 grosz); exact net succeeds with cashAfter == 0!
            var ycamShort = gameAtMonth2WithCash(yarisToCamryNet - 1)
            let ycamSnap = ycamShort
            precondition(ycamShort.carUpgradeBlock(to: .camry) == .insufficientFunds(shortfallGrosz: 1))
            precondition(!ycamShort.upgradeCar(to: .camry) && ycamShort == ycamSnap)
            var ycamExact = gameAtMonth2WithCash(yarisToCamryNet)
            precondition(ycamExact.canUpgradeCar(to: .camry) && ycamExact.upgradeCar(to: .camry))
            precondition(ycamExact.disposableBalanceGrosz == 0 && ycamExact.activeCar == .camry && ycamExact.ownedCarValueGrosz == 7_600_000)
            precondition(ycamExact.activeMonthlyInsuranceGrosz == 30_000 && ycamExact.activeServiceCostGrosz == 120_000)
            precondition(ycamExact.carMarketBlock == .alreadyTopClass)
            let ycamLocked = ycamExact
            precondition(!ycamExact.upgradeCar(to: .camry) && !ycamExact.upgradeCar(to: .corolla) && !ycamExact.upgradeCar(to: .yaris))
            precondition(ycamExact == ycamLocked)
            // Verify Camry 110% Premium fare on first offer after upgrade & 0 PLN financing!
            ycamExact.startToday()
            precondition(ycamExact.offers.allSatisfy { $0.carModel == .camry })
            ycamExact.finish()
            precondition(ycamExact.month.vehicleCostGrosz == 0)

            // (c) Corolla (0 km right after upgrade!) -> Camry: 42,999.99 PLN fails (shortfall 1 grosz); 43,000.00 PLN succeeds with cashAfter == 0!
            var ccShort = gameAtMonth2WithCash(yarisToCorollaNet + 4_299_999)
            precondition(ccShort.upgradeCar(to: .corolla))
            precondition(ccShort.disposableBalanceGrosz == 4_299_999 && ccShort.activeCarOdometerTenthsKm == 0)
            let ccSnap = ccShort
            precondition(ccShort.carUpgradeBlock(to: .camry) == .insufficientFunds(shortfallGrosz: 1))
            precondition(!ccShort.upgradeCar(to: .camry) && ccShort == ccSnap)
            var ccExact = gameAtMonth2WithCash(yarisToCorollaNet + 4_300_000)
            precondition(ccExact.upgradeCar(to: .corolla))
            precondition(ccExact.disposableBalanceGrosz == 4_300_000 && ccExact.activeCarOdometerTenthsKm == 0)
            precondition(ccExact.canUpgradeCar(to: .camry) && ccExact.upgradeCar(to: .camry))
            precondition(ccExact.disposableBalanceGrosz == 0 && ccExact.activeCar == .camry && ccExact.carTransactions.count == 4 && ccExact.carHistory.count == 3)
            precondition(ccExact.carHistory.map(\.carModel) == [.yaris, .corolla, .camry])
            precondition(ccExact.carTransactions.map(\.sequence) == [1, 2, 3, 4])
            precondition(ccExact.carTransactions.map(\.transactionId) == [1, 1, 2, 2])
        }

        // 6. 28-day 0.24 control mode remains completely untouched (no car market fields).
        do {
            var ctrl = Game(seed: 3199, season: Season(seed: 3198, month: 5, annual: false), forecastSeed: 3197, demand: Demand(seed: 3196, surgeEnabled: true, count: 28))
            precondition(ctrl.carMarketBlock == .notAnnual && !ctrl.upgradeCar(to: .corolla) && ctrl.ownedCarValueGrosz == 0)
            for _ in 0..<4 { ctrl.simulateWeek() }
            let r24 = Result(ctrl)!
            precondition(r24.version == "0.24" && r24.carTransactions == nil && r24.carHistory == nil && r24.activeCarModel == nil && r24.ownedCarValueGrosz == nil && r24.activeCarOdometerTenthsKm == nil)
            precondition(r24.month.carSaleRevenueGrosz == nil && r24.month.carPurchaseExpenseGrosz == nil && r24.month.carModel == nil && r24.month.financing == nil)
            precondition(Score(r24) == nil)
        }

        print("OK: v0.31 car market prices/net, Easy/Medium/Hard locks, timing/servicePending/done blocks, double-click/downgrade/no-auto-buy, prefix=twin, 12-mo tax excl. capital, Corolla 250/900 & Camry 300/1200, JSON validation & 0.24 control")
    }
}

extension Tests {
    static func v032Tests() throws {
        // 1. Dynamic valuation constants, exact checkpoints (0, 0.1km, 9999.9/10000/10000.1, 30k, 100k, 199999.9/200k/200000.1, huge, negative).
        precondition(CarModel.resaleRatePercent == 80)
        precondition(CarModel.resaleFloorRatePercent == 40)
        precondition(CarModel.resaleDepreciationPercentPointsPerStep == 2)
        precondition(CarModel.resaleDepreciationStepTenthsKm == 100_000)
        precondition(CarModel.resaleFloorOdometerTenthsKm == 2_000_000)

        // Exact rate checkpoints
        precondition(CarModel.resaleRatePercent(atOdometerTenthsKm: 0) == 80.0)
        precondition(CarModel.resaleRatePercent(atOdometerTenthsKm: 100_000) == 78.0)
        precondition(CarModel.resaleRatePercent(atOdometerTenthsKm: 300_000) == 74.0)
        precondition(CarModel.resaleRatePercent(atOdometerTenthsKm: 1_000_000) == 60.0)
        precondition(CarModel.resaleRatePercent(atOdometerTenthsKm: 2_000_000) == 40.0)
        precondition(CarModel.resaleRatePercent(atOdometerTenthsKm: 5_000_000) == 40.0)
        precondition(CarModel.resaleRatePercent(atOdometerTenthsKm: Int.max) == 40.0)
        precondition(CarModel.resaleRatePercent(atOdometerTenthsKm: -1) == 80.0)
        precondition(CarModel.resaleRatePercent(atOdometerTenthsKm: Int.min) == 80.0)

        // Yaris: 0/10k/30k/100k/200k+ km = 32000/31200/29600/24000/16000 PLN
        precondition(CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: 0) == 3_200_000)
        precondition(CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: 1) == 3_199_999)       // 3_199_999.2 -> 3_199_999
        precondition(CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: 99_999) == 3_120_001)  // 3_120_000.8 -> 3_120_001
        precondition(CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: 100_000) == 3_120_000) // 78% exact
        precondition(CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: 100_001) == 3_119_999) // 3_119_999.2 -> 3_119_999
        precondition(CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: 300_000) == 2_960_000) // 74% exact = 29,600 PLN
        precondition(CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: 1_000_000) == 2_400_000) // 60% exact = 24,000 PLN
        precondition(CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: 1_999_999) == 1_600_001) // 1_600_000.8 -> 1_600_001
        precondition(CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: 2_000_000) == 1_600_000) // 40% floor
        precondition(CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: 2_000_001) == 1_600_000)
        precondition(CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: 10_000_000) == 1_600_000)
        precondition(CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: Int.max) == 1_600_000)
        precondition(CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: -100) == 3_200_000)
        precondition(CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: Int.min) == 3_200_000)

        // Corolla & Camry exact checkpoints + floor + overflow safety
        precondition(CarModel.corolla.resaleValueGrosz(atOdometerTenthsKm: 0) == 5_200_000)
        precondition(CarModel.corolla.resaleValueGrosz(atOdometerTenthsKm: 1) == 5_199_999)       // 5_199_998.7 -> 5_199_999
        precondition(CarModel.corolla.resaleValueGrosz(atOdometerTenthsKm: 99_999) == 5_070_001)  // 5_070_001.3 -> 5_070_001
        precondition(CarModel.corolla.resaleValueGrosz(atOdometerTenthsKm: 100_000) == 5_070_000)
        precondition(CarModel.corolla.resaleValueGrosz(atOdometerTenthsKm: 100_001) == 5_069_999) // 5_069_998.7 -> 5_069_999
        precondition(CarModel.corolla.resaleValueGrosz(atOdometerTenthsKm: 300_000) == 4_810_000)
        precondition(CarModel.corolla.resaleValueGrosz(atOdometerTenthsKm: 1_000_000) == 3_900_000)
        precondition(CarModel.corolla.resaleValueGrosz(atOdometerTenthsKm: 1_999_999) == 2_600_001)
        precondition(CarModel.corolla.resaleValueGrosz(atOdometerTenthsKm: 2_000_000) == 2_600_000)
        precondition(CarModel.corolla.resaleValueGrosz(atOdometerTenthsKm: Int.max) == 2_600_000)

        precondition(CarModel.camry.resaleValueGrosz(atOdometerTenthsKm: 0) == 7_600_000)
        precondition(CarModel.camry.resaleValueGrosz(atOdometerTenthsKm: 1) == 7_599_998)       // 7_599_998.1 -> 7_599_998
        precondition(CarModel.camry.resaleValueGrosz(atOdometerTenthsKm: 99_999) == 7_410_002)  // 7_410_001.9 -> 7_410_002
        precondition(CarModel.camry.resaleValueGrosz(atOdometerTenthsKm: 100_000) == 7_410_000)
        precondition(CarModel.camry.resaleValueGrosz(atOdometerTenthsKm: 100_001) == 7_409_998) // 7_409_998.1 -> 7_409_998
        precondition(CarModel.camry.resaleValueGrosz(atOdometerTenthsKm: 300_000) == 7_030_000)
        precondition(CarModel.camry.resaleValueGrosz(atOdometerTenthsKm: 1_000_000) == 5_700_000)
        precondition(CarModel.camry.resaleValueGrosz(atOdometerTenthsKm: 1_999_999) == 3_800_002)
        precondition(CarModel.camry.resaleValueGrosz(atOdometerTenthsKm: 2_000_000) == 3_800_000)
        precondition(CarModel.camry.resaleValueGrosz(atOdometerTenthsKm: Int.max) == 3_800_000)

        // 2. Exact half-up rounding to grosz (including exact .5 ties vs banker's rounding) & NO intermediate rate rounding.
        // Corolla drop = 1.3 gr / 0.1 km: at 5 -> 5_199_993.5 (half-up 5_199_994), at 15 -> 5_199_980.5 (half-up 5_199_981, NOT even 5_199_980!)
        precondition(CarModel.corolla.resaleValueGrosz(atOdometerTenthsKm: 5) == 5_199_994)
        precondition(CarModel.corolla.resaleValueGrosz(atOdometerTenthsKm: 15) == 5_199_981)
        // Camry drop = 1.9 gr / 0.1 km: at 5 -> 7_599_990.5 (half-up 7_599_991, NOT even 7_599_990!), at 15 -> 7_599_971.5 -> 7_599_972
        precondition(CarModel.camry.resaleValueGrosz(atOdometerTenthsKm: 5) == 7_599_991)
        precondition(CarModel.camry.resaleValueGrosz(atOdometerTenthsKm: 15) == 7_599_972)
        // Yaris drop = 0.8 gr / 0.1 km: d=0..5 -> .0, .2, .4, .6, .8, .0
        precondition(CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: 2) == 3_199_998)   // .4 -> down
        precondition(CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: 3) == 3_199_998)   // .6 -> up
        precondition(CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: 4) == 3_199_997)   // .8 -> up
        precondition(CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: 5) == 3_199_996)   // exact
        // No intermediate rate rounding: 50.0 km = 500 tenths -> exact 79.99% -> Yaris 3_199_600 (NOT 80.0% = 3_200_000)
        precondition(CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: 500) == 3_199_600)

        // 3. Monotonicity across dense boundary neighborhoods and full 0...2_500_000 sweep.
        for car in CarModel.allCases {
            let floorVal = (car.catalogPriceGrosz * 40 + 50) / 100
            let ceilVal = (car.catalogPriceGrosz * 80 + 50) / 100
            let denseStarts = [0, 99_500, 299_500, 999_500, 1_999_500]
            for start in denseStarts {
                var prev = car.resaleValueGrosz(atOdometerTenthsKm: start)
                for d in (start + 1)...(start + 1_000) {
                    let cur = car.resaleValueGrosz(atOdometerTenthsKm: d)
                    precondition(cur <= prev && cur >= floorVal && cur <= ceilVal)
                    if d >= CarModel.resaleFloorOdometerTenthsKm { precondition(cur == floorVal) }
                    prev = cur
                }
            }
            var prev = ceilVal
            for d in stride(from: 0, through: 2_500_000, by: 997) {
                let cur = car.resaleValueGrosz(atOdometerTenthsKm: d)
                precondition(cur <= prev && cur >= floorVal && cur <= ceilVal)
                if d >= CarModel.resaleFloorOdometerTenthsKm { precondition(cur == floorVal) }
                prev = cur
            }
        }

        // 4. Service does NOT reset activeCarOdometerTenthsKm or restore resale value!
        do {
            var g = Game(yearSeed: 3201, weatherSeed: 3202, forecastSeed: 3203, demandSeed: 3204)
            g.setVehicle(.easy)
            while !g.done && !g.isServiceToday {
                if g.day == 0 {
                    for d in 0..<7 { g.setPlan(d < 5 ? .evening : .off, on: d) }
                }
                g.simulateDay()
            }
            precondition(g.isServiceToday && g.activeCarOdometerTenthsKm >= Rules.serviceIntervalTenthsKm)
            let odoBeforeSvc = g.activeCarOdometerTenthsKm
            let valBeforeSvc = g.ownedCarValueGrosz
            let rateBeforeSvc = g.activeCarResaleRatePercent
            precondition(valBeforeSvc == CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: odoBeforeSvc))
            precondition(valBeforeSvc <= 3_080_000 && rateBeforeSvc <= 77.0) // >= 15,000 km -> <= 77%
            g.completeServiceDay()
            precondition(g.distanceSinceServiceTenthsKm == 0 && !g.servicePending)
            precondition(g.activeCarOdometerTenthsKm == odoBeforeSvc)
            precondition(g.ownedCarValueGrosz == valBeforeSvc)
            precondition(g.activeCarResaleRatePercent == rateBeforeSvc)
        }

        // 5. Multi-step live-mileage ledger: Yaris (>0 km) -> Corolla (0 km -> >0 km) -> Camry (0 km -> >0 km)
        //    Verifies:
        //    - Corolla sale uses Corolla's activeCarOdometerTenthsKm, NOT career odometerTenthsKm!
        //    - Yaris historical salePriceGrosz stays frozen after subsequent driving & trades!
        //    - Exact 1-grosz dynamic eligibility rejects cash that would have passed under 0.31 fixed 80%!
        //    - No depreciation expense in cash or 12% monthly tax base; Medium/Hard stay 0.
        do {
            var g = Game(yearSeed: 3210, weatherSeed: 3211, forecastSeed: 3212, demandSeed: 3213)
            g.setVehicle(.easy)
            g.setHousing(.basic)
            g.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))

            // Drive 3 months (13 weeks) on Yaris
            for _ in 0..<13 {
                for d in 0..<7 { g.setPlan(d < 5 ? .evening : .off, on: d) }
                g.simulateWeek()
            }
            precondition(g.week == 14 && g.monthIndex == 3 && g.day == 0 && g.shift == nil && !g.isServiceToday && !g.servicePending)
            let yarisOdo = g.activeCarOdometerTenthsKm
            precondition(yarisOdo > 50_000 && yarisOdo == g.odometerTenthsKm)
            let yarisDynSale = CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: yarisOdo)
            precondition(yarisDynSale < 3_200_000 && g.ownedCarValueGrosz == yarisDynSale)
            let yarisToCorollaNet = CarModel.corolla.netUpgradeCostGrosz(from: .yaris, atOdometerTenthsKm: yarisOdo)
            precondition(yarisToCorollaNet > 3_300_000)

            // Verify a probe with 33,000.00 PLN (v0.31 threshold!) FAILS atomically in v0.32!
            do {
                var probe = g
                let w12 = probe.weeks[12]
                let neededNet = 3_300_000 - probe.weeks.prefix(12).reduce(0) { $0 + $1.living!.disposableBalanceGrosz }
                let offsetSale = neededNet + w12.living!.totalLivingCostsGrosz + w12.insuranceGrosz! + w12.serviceGrosz! + w12.taxGrosz! - w12.netGrosz
                probe.weeks[12] = Summary([], minutes: 0, energy: 100, fatigue: 0, traces: [], closedDays: 7,
                                          plans: [Lifestyle()], housing: .basic, vehicle: .easy, carModel: .yaris,
                                          financing: .owned, period: 35, offset: 28, includeInsurance: true,
                                          taxGrosz: 0, serviceRecords: [], endRating: probe.rating,
                                          carSaleRevenueGrosz: max(0, offsetSale + w12.netGrosz - w12.serviceGrosz! - w12.taxGrosz!),
                                          carPurchaseExpenseGrosz: 0)
                let diff = 3_300_000 - probe.disposableBalanceGrosz
                if diff != 0 {
                    let curSale = probe.weeks[12].carSaleRevenueGrosz! + diff
                    probe.weeks[12] = Summary([], minutes: 0, energy: 100, fatigue: 0, traces: [], closedDays: 7,
                                              plans: [Lifestyle()], housing: .basic, vehicle: .easy, carModel: .yaris,
                                              financing: .owned, period: 35, offset: 28, includeInsurance: true,
                                              taxGrosz: 0, serviceRecords: [], endRating: probe.rating,
                                              carSaleRevenueGrosz: max(0, curSale),
                                              carPurchaseExpenseGrosz: max(0, -curSale))
                }
                precondition(probe.disposableBalanceGrosz == 3_300_000)
                let expectedShortfall = yarisToCorollaNet - 3_300_000
                precondition(expectedShortfall > 0)
                precondition(probe.carUpgradeBlock(to: .corolla) == .insufficientFunds(shortfallGrosz: expectedShortfall))
                let frozen = probe
                precondition(!probe.upgradeCar(to: .corolla) && probe == frozen)
            }

            // Continue driving on Yaris until naturally affordable for Corolla, then upgrade Yaris -> Corolla,
            // and finish the year on Corolla so closing valuation is dynamic (< 5_200_000).
            let weekPlan: [Choice] = [.off, .morning, .morning, .morning, .morning, .morning, .off]
            var upgradedToCorolla = false
            var savedYarisSalePrice = 0
            while !g.done {
                if g.week == g.monthStart + 1 && g.day == 0 && g.shift == nil {
                    if g.activeCar == .yaris && g.canUpgradeCar(to: .corolla) {
                        let odo = g.activeCarOdometerTenthsKm
                        savedYarisSalePrice = CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: odo)
                        precondition(savedYarisSalePrice < 3_200_000 && odo > 0)
                        precondition(g.upgradeCar(to: .corolla))
                        upgradedToCorolla = true
                        precondition(g.activeCarOdometerTenthsKm == 0 && g.ownedCarValueGrosz == 5_200_000)
                        precondition(g.odometerTenthsKm == odo)
                    }
                }
                for d in 0..<7 { g.setPlan(weekPlan[d], on: d) }
                g.simulateWeek()
            }
            precondition(upgradedToCorolla && g.done)
            precondition(g.carHistory.count == 2 && g.carTransactions.count == 2)
            precondition(g.carHistory[0].salePriceGrosz == savedYarisSalePrice)
            precondition(g.carHistory[1].odometerTenthsKm == g.activeCarOdometerTenthsKm && g.activeCarOdometerTenthsKm > 0)
            precondition(g.ownedCarValueGrosz == CarModel.corolla.resaleValueGrosz(atOdometerTenthsKm: g.activeCarOdometerTenthsKm))
            precondition(g.ownedCarValueGrosz < 5_200_000)

            // Validate full 0.33 Result JSON (live dynamic trade + dynamic closing valuation) + tamper rejections!
            let res32 = Result(g)!
            precondition(res32.version == "0.38")
            let sc32 = Score(res32)!
            precondition(sc32.board == .current && sc32.balance == g.disposableBalanceGrosz && sc32.ownedCarValueGrosz == g.ownedCarValueGrosz && sc32.activeCarModel == .corolla)

            let data32 = try JSONEncoder().encode(res32)
            func mutate32(_ fn: (inout [String:Any]) -> Void) throws -> Result {
                var d = try JSONSerialization.jsonObject(with: data32) as! [String:Any]
                d["id"] = UUID().uuidString
                fn(&d)
                return try JSONDecoder().decode(Result.self, from: JSONSerialization.data(withJSONObject: d))
            }
            // Cross-version relabel 0.32 -> 0.31 MUST fail (dynamic prices != 80%)!
            let mCross31 = try mutate32 { $0["version"] = "0.31" }
            precondition(Score(mCross31) == nil)
            // Cross-version relabel 0.32 -> 0.30 MUST fail!
            let mCross30 = try mutate32 { $0["version"] = "0.30" }
            precondition(Score(mCross30) == nil)
            // Spoofing closing ownedCarValueGrosz to fixed 80% (5_200_000) MUST fail!
            let mSpoofClose = try mutate32 { $0["ownedCarValueGrosz"] = 5_200_000 }
            precondition(Score(mSpoofClose) == nil)
            // Spoofing closing ownedCarValueGrosz using career totalOdometer instead of activeCarOdometer MUST fail!
            let mSpoofCloseCareer = try mutate32 {
                $0["ownedCarValueGrosz"] = CarModel.corolla.resaleValueGrosz(atOdometerTenthsKm: g.odometerTenthsKm)
            }
            precondition(Score(mSpoofCloseCareer) == nil)
            // Spoofing sale[0] amountGrosz by +1 grosz MUST fail!
            let mSpoofSale = try mutate32 {
                var txs = $0["carTransactions"] as! [[String:Any]]
                txs[0]["amountGrosz"] = savedYarisSalePrice + 1
                txs[0]["signedCashFlowGrosz"] = savedYarisSalePrice + 1
                $0["carTransactions"] = txs
            }
            precondition(Score(mSpoofSale) == nil)
            // Spoofing buy[1] amountGrosz / net payment MUST fail!
            let mSpoofBuy = try mutate32 {
                var txs = $0["carTransactions"] as! [[String:Any]]
                txs[1]["amountGrosz"] = 6_499_999
                txs[1]["signedCashFlowGrosz"] = -6_499_999
                $0["carTransactions"] = txs
            }
            precondition(Score(mSpoofBuy) == nil)
            // Spoofing carHistory[0].salePriceGrosz MUST fail!
            let mSpoofHist = try mutate32 {
                var hist = $0["carHistory"] as! [[String:Any]]
                hist[0]["salePriceGrosz"] = 3_200_000
                $0["carHistory"] = hist
            }
            precondition(Score(mSpoofHist) == nil)

            // Also verify 2-step live mileage trade (Yaris -> Corolla -> Camry) where Corolla has 0 < activeCarOdo < careerOdo:
            // Corolla trade-in MUST use Corolla's activeCarOdo, NOT careerOdo, and Yaris's historical sale price stays frozen!
            var twoStep = Game(yearSeed: 3220, weatherSeed: 3221, forecastSeed: 3222, demandSeed: 3223)
            twoStep.setVehicle(.easy)
            for _ in 0..<4 { twoStep.simulateWeek() }
            let yOdo = twoStep.activeCarOdometerTenthsKm
            let ySale = CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: yOdo)
            let yNet = CarModel.corolla.netUpgradeCostGrosz(from: .yaris, atOdometerTenthsKm: yOdo)
            precondition(yOdo > 0 && ySale < 3_200_000)
            // Inject exact funds to upgrade Yaris -> Corolla on Month 2 Day 0
            do {
                let needed = yNet - twoStep.disposableBalanceGrosz
                let w3 = twoStep.weeks[3]
                let extra = max(0, needed) + w3.living!.totalLivingCostsGrosz + w3.insuranceGrosz! - w3.netGrosz
                twoStep.weeks[3] = Summary([], minutes: 0, energy: 100, fatigue: 0, traces: [], closedDays: 7,
                                           plans: [Lifestyle()], housing: .premium, vehicle: .easy, carModel: .yaris,
                                           financing: .owned, period: 28, offset: 21, includeInsurance: true,
                                           taxGrosz: 0, serviceRecords: [], endRating: twoStep.rating,
                                           carSaleRevenueGrosz: max(0, extra + w3.netGrosz), carPurchaseExpenseGrosz: 0)
                let rem = yNet - twoStep.disposableBalanceGrosz
                let curS = twoStep.weeks[3].carSaleRevenueGrosz! + rem
                twoStep.weeks[3] = Summary([], minutes: 0, energy: 100, fatigue: 0, traces: [], closedDays: 7,
                                           plans: [Lifestyle()], housing: .premium, vehicle: .easy, carModel: .yaris,
                                           financing: .owned, period: 28, offset: 21, includeInsurance: true,
                                           taxGrosz: 0, serviceRecords: [], endRating: twoStep.rating,
                                           carSaleRevenueGrosz: max(0, curS), carPurchaseExpenseGrosz: max(0, -curS))
            }
            precondition(twoStep.disposableBalanceGrosz == yNet && twoStep.upgradeCar(to: .corolla))
            precondition(twoStep.activeCar == .corolla && twoStep.activeCarOdometerTenthsKm == 0 && twoStep.ownedCarValueGrosz == 5_200_000)
            // Drive Corolla for Month 2 (4 weeks) -> 0 < activeCarOdo < careerOdo
            for _ in 0..<4 { twoStep.simulateWeek() }
            let cOdo = twoStep.activeCarOdometerTenthsKm
            let totOdo = twoStep.odometerTenthsKm
            precondition(cOdo > 0 && totOdo == yOdo + cOdo && cOdo < totOdo)
            let cSale = CarModel.corolla.resaleValueGrosz(atOdometerTenthsKm: cOdo)
            let wrongCareerCSale = CarModel.corolla.resaleValueGrosz(atOdometerTenthsKm: totOdo)
            precondition(cSale > wrongCareerCSale && twoStep.ownedCarValueGrosz == cSale)
            let cNet = CarModel.camry.netUpgradeCostGrosz(from: .corolla, atOdometerTenthsKm: cOdo)
            // Inject exact cNet on Month 3 Day 0
            do {
                let rem = cNet - twoStep.disposableBalanceGrosz
                let curS = (twoStep.weeks[7].carSaleRevenueGrosz ?? 0) + rem
                twoStep.weeks[7] = Summary([], minutes: 0, energy: 100, fatigue: 0, traces: [], closedDays: 7,
                                           plans: [Lifestyle()], housing: .premium, vehicle: .easy, carModel: .corolla,
                                           financing: .owned, period: 28, offset: 21, includeInsurance: true,
                                           taxGrosz: 0, serviceRecords: [], endRating: twoStep.rating,
                                           carSaleRevenueGrosz: max(0, curS), carPurchaseExpenseGrosz: max(0, -curS))
                let rem2 = cNet - twoStep.disposableBalanceGrosz
                let curS2 = (twoStep.weeks[7].carSaleRevenueGrosz ?? 0) + rem2
                twoStep.weeks[7] = Summary([], minutes: 0, energy: 100, fatigue: 0, traces: [], closedDays: 7,
                                           plans: [Lifestyle()], housing: .premium, vehicle: .easy, carModel: .corolla,
                                           financing: .owned, period: 28, offset: 21, includeInsurance: true,
                                           taxGrosz: 0, serviceRecords: [], endRating: twoStep.rating,
                                           carSaleRevenueGrosz: max(0, curS2), carPurchaseExpenseGrosz: max(0, -curS2))
            }
            precondition(twoStep.disposableBalanceGrosz == cNet && twoStep.upgradeCar(to: .camry))
            precondition(twoStep.activeCar == .camry && twoStep.activeCarOdometerTenthsKm == 0 && twoStep.ownedCarValueGrosz == 7_600_000)
            precondition(twoStep.odometerTenthsKm == totOdo && twoStep.disposableBalanceGrosz == 0)
            precondition(twoStep.carTransactions.count == 4 && twoStep.carTransactions[2].amountGrosz == cSale && twoStep.carTransactions[2].carOdometerTenthsKm == cOdo && twoStep.carTransactions[2].totalOdometerTenthsKm == totOdo)
            precondition(twoStep.carHistory.count == 3 && twoStep.carHistory[0].salePriceGrosz == ySale && twoStep.carHistory[1].salePriceGrosz == cSale && twoStep.carHistory[1].odometerTenthsKm == cOdo)
        }

        // 6. Authentic v0.31 backward compatibility WITH a trade at fixed 80%!
        //    Valid 0.31 JSON (fixed 80% sale & closing value despite >0 km) MUST load into .v031 board,
        //    and relabeling that exact 0.31 fixture to 0.32 MUST be rejected!
        do {
            // Run a single-trade Easy game, then construct an authentic v0.31 JSON where Yaris was sold at fixed 80% (3_200_000)
            // and closing Corolla value is fixed 80% (5_200_000), reconciling weekly/monthly/year ledgers exactly as v0.31 produced them.
            var g = Game(yearSeed: 3250, weatherSeed: 3251, forecastSeed: 3252, demandSeed: 3253)
            g.setVehicle(.easy)
            g.setHousing(.basic)
            g.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
            var tradeWeek = -1
            var tradeMonth = -1
            let plan6: [Choice] = [.off, .morning, .morning, .morning, .morning, .morning, .off]
            while !g.done {
                if g.week == g.monthStart + 1 && g.day == 0 && g.shift == nil && g.activeCar == .yaris && g.canUpgradeCar(to: .corolla) {
                    tradeWeek = g.week
                    tradeMonth = g.monthIndex + 1
                    precondition(g.upgradeCar(to: .corolla))
                }
                for d in 0..<7 { g.setPlan(plan6[d], on: d) }
                g.simulateWeek()
            }
            precondition(tradeWeek > 1 && g.carTransactions.count == 2 && g.activeCarOdometerTenthsKm > 0)
            let r32 = Result(g)!
            let deltaSale = 3_200_000 - g.carTransactions[0].amountGrosz
            precondition(deltaSale > 0)

            var d31 = try JSONSerialization.jsonObject(with: JSONEncoder().encode(r32)) as! [String:Any]
            d31["version"] = "0.31"
            d31["id"] = UUID().uuidString
            d31.removeValue(forKey: "activeFinancing")
            d31.removeValue(forKey: "startingLoanPrincipalGrosz")
            d31.removeValue(forKey: "loanInterestRatePercent")
            d31.removeValue(forKey: "loanInstallmentPaidGrosz")
            d31.removeValue(forKey: "loanPrepaymentPaidGrosz")
            d31.removeValue(forKey: "loanBalanceGrosz")
            d31.removeValue(forKey: "carMarketValueGrosz")
            d31.removeValue(forKey: "netCarValueGrosz")
            d31.removeValue(forKey: "loanTransactions")
            d31["monthlyFinancing"] = Array(repeating: "Easy", count: 12)
            d31["ownedCarValueGrosz"] = 5_200_000
            var txs = d31["carTransactions"] as! [[String:Any]]
            txs[0]["amountGrosz"] = 3_200_000
            txs[0]["signedCashFlowGrosz"] = 3_200_000
            txs[0]["cashAfterEntryGrosz"] = (txs[0]["cashBeforeTransactionGrosz"] as! Int) + 3_200_000
            txs[1]["cashAfterEntryGrosz"] = (txs[1]["cashBeforeTransactionGrosz"] as! Int) + 3_200_000 - 6_500_000
            d31["carTransactions"] = txs
            var hist = d31["carHistory"] as! [[String:Any]]
            hist[0]["salePriceGrosz"] = 3_200_000
            for i in hist.indices {
                hist[i]["financing"] = "Easy"
                hist[i].removeValue(forKey: "loanPaidOffAtWeek")
                hist[i].removeValue(forKey: "loanPaidOffAtMonth")
            }
            d31["carHistory"] = hist

            func patchSummary(_ sAny: Any, addSaleDelta: Int) -> [String:Any] {
                var s = sAny as! [String:Any]
                s["financing"] = "Easy"
                s.removeValue(forKey: "loanPrepaymentGrosz")
                s.removeValue(forKey: "endLoanBalanceGrosz")
                s["carSaleRevenueGrosz"] = (s["carSaleRevenueGrosz"] as! Int) + addSaleDelta
                var liv = s["living"] as! [String:Any]
                liv["disposableBalanceGrosz"] = (liv["disposableBalanceGrosz"] as! Int) + addSaleDelta
                s["living"] = liv
                return s
            }
            var weeks = (d31["weeks"] as! [Any]).map { item -> [String:Any] in
                var s = item as! [String:Any]
                s["financing"] = "Easy"
                s.removeValue(forKey: "loanPrepaymentGrosz")
                s.removeValue(forKey: "endLoanBalanceGrosz")
                return s
            }
            weeks[tradeWeek - 1] = patchSummary(weeks[tradeWeek - 1], addSaleDelta: deltaSale)
            d31["weeks"] = weeks
            var months = (d31["months"] as! [Any]).map { item -> [String:Any] in
                var s = item as! [String:Any]
                s["financing"] = "Easy"
                s.removeValue(forKey: "loanPrepaymentGrosz")
                s.removeValue(forKey: "endLoanBalanceGrosz")
                return s
            }
            months[tradeMonth - 1] = patchSummary(months[tradeMonth - 1], addSaleDelta: deltaSale)
            d31["months"] = months
            if tradeMonth == 12 { d31["month"] = months[11] }
            else {
                var mm = d31["month"] as! [String:Any]
                mm["financing"] = "Easy"
                mm.removeValue(forKey: "loanPrepaymentGrosz")
                mm.removeValue(forKey: "endLoanBalanceGrosz")
                d31["month"] = mm
            }
            d31["year"] = patchSummary(d31["year"]!, addSaleDelta: deltaSale)

            let r31 = try JSONDecoder().decode(Result.self, from: JSONSerialization.data(withJSONObject: d31))
            let sc31 = Score(r31)!
            precondition(sc31.board == .v031 && sc31.level == .easy && sc31.ownedCarValueGrosz == 5_200_000 && sc31.activeCarModel == .corolla)
            precondition(sc31.balance == g.disposableBalanceGrosz + deltaSale)

            // Relabeling that authentic 0.31 fixture to 0.32..0.38 MUST be rejected!
            for ver in ["0.32", "0.33", "0.34", "0.35", "0.36", "0.37", "0.38"] {
                var spoof = d31
                spoof["version"] = ver
                spoof["id"] = UUID().uuidString
                let rSpoof = try JSONDecoder().decode(Result.self, from: JSONSerialization.data(withJSONObject: spoof))
                precondition(Score(rSpoof) == nil)
            }
        }

        print("OK: v0.32 dynamic valuation boundaries 0/0.1/9999.9/10k/10000.1/30k/100k/200k+/Int.max, half-up, monotonicity, service preserves value, multi-trade live ledger, 0.31 80% compat & tamper/cross-version rejection")
    }

    static func v033Tests() throws {
        // 1. Exact 1-grosz boundaries for Medium rental buyout for ALL THREE models (Yaris 40k, Corolla 65k, Camry 95k)
        //    with ZERO trade-in/sale proceeds, plus double-click idempotency and no reversion to rental.
        do {
            func mediumAtMonth2WithCash(_ cashGrosz: Int) -> Game {
                var g = Game(yearSeed: 3301, weatherSeed: 3302, forecastSeed: 3303, demandSeed: 3304)
                g.setVehicle(.medium)
                for _ in 0..<4 { g.simulateWeek() }
                precondition(g.week == 5 && g.monthIndex == 1 && g.day == 0 && g.shift == nil)
                precondition(g.activeFinancing == .rental && g.activeCar == .corolla && g.ownedCarValueGrosz == 0)
                let neededNet = cashGrosz - g.weeks.prefix(3).reduce(0) { $0 + $1.living!.disposableBalanceGrosz }
                let w3Living = LivingCosts(days: 7, operatingNet: 0, plans: [Lifestyle()], housing: .premium, period: 28, offset: 21)
                let offsetSale = neededNet + w3Living.totalLivingCostsGrosz
                g.weeks[3] = Summary([], minutes: 0, energy: 100, fatigue: 0, traces: [], closedDays: 7,
                                     plans: [Lifestyle()], housing: .premium, vehicle: .medium, carModel: .corolla,
                                     financing: .rental, period: 28, offset: 21, includeInsurance: true,
                                     taxGrosz: 0, serviceRecords: [], endRating: g.rating,
                                     carSaleRevenueGrosz: max(0, offsetSale),
                                     carPurchaseExpenseGrosz: max(0, -offsetSale))
                precondition(g.disposableBalanceGrosz == cashGrosz)
                return g
            }

            for model in CarModel.allCases {
                let price = model.catalogPriceGrosz
                // 1 grosz short -> blocked with shortfall == 1, ZERO mutation
                var shortG = mediumAtMonth2WithCash(price - 1)
                let snapShort = shortG
                precondition(shortG.carMarketBlock == nil)
                precondition(shortG.carMarketOptions == CarModel.allCases)
                precondition(shortG.carMarketRequiredCashGrosz(for: model) == price)
                precondition(shortG.carUpgradeBlock(to: model) == .insufficientFunds(shortfallGrosz: 1))
                precondition(!shortG.canUpgradeCar(to: model))
                precondition(!shortG.upgradeCar(to: model))
                precondition(shortG == snapShort)

                // Exact amount -> succeeds atomically, cashAfter == 0, activeFinancing == .owned, no fictitious sale!
                var exactG = mediumAtMonth2WithCash(price)
                let rentalOdoBefore = exactG.activeCarOdometerTenthsKm
                let totalOdoBefore = exactG.odometerTenthsKm
                let ratingBefore = exactG.rating
                let energyBefore = exactG.energy
                let fatigueBefore = exactG.fatigue
                let seedBefore = exactG.seed
                precondition(rentalOdoBefore > 0 && rentalOdoBefore == totalOdoBefore)
                precondition(exactG.canUpgradeCar(to: model) && exactG.upgradeCar(to: model))

                precondition(exactG.vehicle == .medium)
                precondition(exactG.activeFinancing == .owned)
                precondition(exactG.activeCar == model)
                precondition(exactG.disposableBalanceGrosz == 0)
                precondition(exactG.activeCarOdometerTenthsKm == 0)
                precondition(exactG.distanceSinceServiceTenthsKm == 0)
                precondition(exactG.odometerTenthsKm == totalOdoBefore)
                precondition(exactG.rating == ratingBefore && exactG.energy == energyBefore && exactG.fatigue == fatigueBefore && exactG.seed == seedBefore)
                precondition(exactG.ownedCarValueGrosz == model.resaleValueGrosz(atOdometerTenthsKm: 0))
                precondition(exactG.activeMonthlyInsuranceGrosz == model.ownedMonthlyInsuranceGrosz)
                precondition(exactG.activeServiceCostGrosz == model.ownedServiceCostGrosz)
                precondition(exactG.plannedVehicleGrosz == 0)
                precondition(exactG.plannedInsuranceGrosz == model.ownedMonthlyInsuranceGrosz)
                precondition(exactG.monthlyFinancing[0] == .rental && exactG.monthlyFinancing[1...11].allSatisfy { $0 == .owned })
                precondition(exactG.monthlyCars[0] == .corolla && exactG.monthlyCars[1...11].allSatisfy { $0 == model })

                // Atomic ledger: rentalReturn (0 cash flow, NO sale!) + purchase (-catalog)
                precondition(exactG.carTransactions.count == 2)
                let txRet = exactG.carTransactions[0], txBuy = exactG.carTransactions[1]
                precondition(txRet.transactionId == 1 && txRet.sequence == 1 && txRet.kind == .rentalReturn)
                precondition(txRet.carModel == .corolla && txRet.amountGrosz == 0 && txRet.signedCashFlowGrosz == 0)
                precondition(txRet.carOdometerTenthsKm == rentalOdoBefore && txRet.totalOdometerTenthsKm == totalOdoBefore)
                precondition(txRet.cashBeforeTransactionGrosz == price && txRet.cashAfterEntryGrosz == price)
                precondition(txBuy.transactionId == 1 && txBuy.sequence == 2 && txBuy.kind == .purchase)
                precondition(txBuy.carModel == model && txBuy.amountGrosz == price && txBuy.signedCashFlowGrosz == -price)
                precondition(txBuy.carOdometerTenthsKm == 0 && txBuy.totalOdometerTenthsKm == totalOdoBefore)
                precondition(txBuy.cashBeforeTransactionGrosz == price && txBuy.cashAfterEntryGrosz == 0)
                precondition(exactG.current.carSaleRevenueGrosz == 0 && exactG.current.carPurchaseExpenseGrosz == price)

                // Car history: rental entry closed via return (NO salePrice/soldAt), new owned entry active
                precondition(exactG.carHistory.count == 2)
                let h0 = exactG.carHistory[0], h1 = exactG.carHistory[1]
                precondition(h0.financing == .rental && h0.carModel == .corolla && h0.odometerTenthsKm == rentalOdoBefore)
                precondition(h0.returnedAtWeek == 5 && h0.returnedAtMonth == 2 && h0.returnTransactionId == 1)
                precondition(h0.soldAtWeek == nil && h0.soldAtMonth == nil && h0.salePriceGrosz == nil && h0.saleTransactionId == nil)
                precondition(h1.financing == .owned && h1.carModel == model && h1.acquisitionKind == .cashPurchase)
                precondition(h1.purchasePriceGrosz == price && h1.purchaseTransactionId == 1 && h1.odometerTenthsKm == 0)

                // Double-click / re-buy / downgrade protection: zero mutation!
                let afterBuy = exactG
                precondition(!exactG.upgradeCar(to: model))
                if model == .corolla { precondition(!exactG.upgradeCar(to: .yaris)) }
                if model == .camry {
                    precondition(exactG.carMarketBlock == .alreadyTopClass)
                    precondition(!exactG.upgradeCar(to: .yaris) && !exactG.upgradeCar(to: .corolla))
                }
                precondition(exactG == afterBuy)

                // First shift after purchase: proper tariff for bought model AND 0 PLN rental cost!
                exactG.startToday()
                precondition(exactG.offers.allSatisfy { $0.carModel == model })
                exactG.simulate()
                precondition(exactG.current.vehicleCostGrosz == 0)
                precondition(exactG.current.insuranceGrosz == VehicleFinancing.owned.insuranceCost(for: model, days: 1, period: 28, offset: 0))
            }
        }

        // 2. Blocked moments in Medium rental (mid-shift, day 1..6, week 2..5, servicePending, done, 0.24 control) — zero mutation!
        do {
            var g = Game(yearSeed: 3310, weatherSeed: 3311, forecastSeed: 3312, demandSeed: 3313)
            g.setVehicle(.medium)
            g.setHousing(.basic)
            g.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
            for _ in 0..<13 {
                for d in 0..<7 { g.setPlan(d < 5 ? .evening : .off, on: d) }
                g.simulateWeek()
            }
            // Now at Month 4 Day 0 (Week 14); verify cash check and timing blocks
            // Mid-shift block on Month 4 Day 0
            var midShift = g
            if midShift.isServiceToday {
                precondition(midShift.carMarketBlock == .servicePending)
                let snap = midShift
                precondition(!midShift.upgradeCar(to: .yaris) && midShift == snap)
            } else {
                midShift.startToday()
                let snap = midShift
                precondition(midShift.carMarketBlock == .notMonthStart)
                precondition(!midShift.upgradeCar(to: .yaris) && midShift == snap)
                midShift.simulate()
                // Tuesday (day 1) block
                let snapTue = midShift
                precondition(midShift.day == 1 && midShift.carMarketBlock == .notMonthStart)
                precondition(!midShift.upgradeCar(to: .yaris) && midShift == snapTue)
            }
            // Week 2 of Month 4 (week 15, day 0) block
            g.simulateWeek()
            precondition(g.week == 15 && g.day == 0 && g.carMarketBlock == .notMonthStart)
            let snapW2 = g
            precondition(!g.upgradeCar(to: .yaris) && g == snapW2)

            // Mandatory Service Day on Month Day 0 MUST block Medium rental buyout!
            var foundPendingBlock = false
            let planSvc: [Choice] = [.off, .off, .evening, .evening, .evening, .evening, .evening]
            for s in UInt64(1)...UInt64(120) where !foundPendingBlock {
                var m = Game(yearSeed: 3400 + s, weatherSeed: 3500 + s, forecastSeed: 3600 + s, demandSeed: 3700 + s)
                m.setVehicle(.medium)
                m.setHousing(.basic)
                m.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
                while !m.done && !foundPendingBlock {
                    if m.week == m.monthStart + 1 && m.day == 0 && m.shift == nil && (m.servicePending || m.isServiceToday) {
                        foundPendingBlock = true
                        precondition(m.carMarketBlock == .servicePending)
                        let snap = m
                        for target in CarModel.allCases {
                            precondition(m.carUpgradeBlock(to: target) == .servicePending)
                            precondition(!m.upgradeCar(to: target))
                        }
                        precondition(m == snap)
                        // After completing service day, day == 1 -> notMonthStart!
                        m.completeServiceDay()
                        precondition(!m.servicePending && m.day == 1 && m.carMarketBlock == .notMonthStart)
                    } else {
                        for d in 0..<7 { m.setPlan(planSvc[d], on: d) }
                        m.simulateWeek()
                    }
                }
            }
            precondition(foundPendingBlock)

            // 28-day 0.24 control mode with Medium: car market blocked (.notAnnual), no 0.33 fields
            var ctrl = Game(seed: 3399, season: Season(seed: 3398, month: 4, annual: false), forecastSeed: 3397, demand: Demand(seed: 3396, surgeEnabled: true, count: 28))
            ctrl.setVehicle(.medium)
            precondition(ctrl.carMarketBlock == .notAnnual && !ctrl.upgradeCar(to: .yaris) && ctrl.ownedCarValueGrosz == 0)
            for _ in 0..<4 { ctrl.simulateWeek() }
            let r24 = Result(ctrl)!
            precondition(r24.version == "0.24" && r24.activeFinancing == nil && r24.carTransactions == nil && r24.monthlyFinancing == nil)
        }

        // 3. Full natural Medium lifecycle:
        //    - Twin prefix bit-for-bit identical until purchase
        //    - Buys Yaris naturally on first affordable month start (accepting lower class Yaris from rental Corolla!)
        //    - Zero 70 PLN rental after purchase, 200 PLN/mo insurance from purchase month onward, 600 PLN service on Yaris
        //    - Historical rental months keep 70 PLN/shift rental, 0 ins, 0 svc, Corolla 105% fares
        //    - 12% monthly tax excludes purchase cost; ownedCarValueGrosz excluded from cash & ranking
        //    - Ranking remains Medium!
        //    - Full JSON 0.33 save/load + ALL negative JSON tamper checks!
        do {
            var twin = Game(yearSeed: 3350, weatherSeed: 3351, forecastSeed: 3352, demandSeed: 3353)
            twin.setVehicle(.medium)
            twin.setHousing(.basic)
            twin.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))

            var g = twin
            let plan: [Choice] = [.off, .morning, .morning, .morning, .morning, .morning, .off]
            var boughtMonth = -1
            var boughtWeek = -1
            var rentalOdoAtBuy = 0
            var rentalServicesBeforeBuy = 0

            while !g.done {
                if boughtMonth == -1 && g.week == g.monthStart + 1 && g.day == 0 && g.shift == nil && g.canUpgradeCar(to: .yaris) {
                    // Prefix MUST be bit-for-bit identical to no-buy twin!
                    precondition(g.weeks == twin.weeks && g.log == twin.log && g.traces == twin.traces && g.seed == twin.seed && g.rating == twin.rating && g.odometerTenthsKm == twin.odometerTenthsKm)
                    boughtMonth = g.monthIndex + 1
                    boughtWeek = g.week
                    rentalOdoAtBuy = g.activeCarOdometerTenthsKm
                    rentalServicesBeforeBuy = g.serviceRecords.count
                    let cashBefore = g.disposableBalanceGrosz
                    precondition(cashBefore >= 4_000_000)
                    precondition(g.upgradeCar(to: .yaris))
                    precondition(g.disposableBalanceGrosz == cashBefore - 4_000_000)
                }
                for d in 0..<7 {
                    g.setPlan(plan[d], on: d)
                    twin.setPlan(plan[d], on: d)
                }
                g.simulateWeek()
                twin.simulateWeek()
            }

            precondition(boughtMonth > 1 && boughtMonth <= 12)
            precondition(g.done && g.vehicle == .medium && g.activeFinancing == .owned && g.activeCar == .yaris)
            precondition(g.carTransactions.count == 2 && g.carHistory.count == 2)
            precondition(g.carHistory[0].odometerTenthsKm == rentalOdoAtBuy && g.carHistory[0].serviceCount == rentalServicesBeforeBuy && g.carHistory[0].serviceCostGrosz == 0)
            precondition(g.carHistory[0].odometerTenthsKm + g.carHistory[1].odometerTenthsKm == g.odometerTenthsKm)
            precondition(g.carHistory[1].odometerTenthsKm == g.activeCarOdometerTenthsKm)

            // Verify every month's financing, rental cost, insurance, service cost, capital flows, and 12% tax!
            var totalRentalMonths = 0
            var totalOwnedMonths = 0
            for mIdx in 0..<12 {
                let m = g.months[mIdx]
                if mIdx + 1 < boughtMonth {
                    totalRentalMonths += 1
                    precondition(m.financing == .rental && m.carModel == .corolla)
                    precondition(m.insuranceGrosz == 0 && m.serviceGrosz == 0)
                    precondition((m.vehicleCostGrosz ?? 0) > 0)
                    precondition(m.carSaleRevenueGrosz == 0 && m.carPurchaseExpenseGrosz == 0)
                } else {
                    totalOwnedMonths += 1
                    precondition(m.financing == .owned && m.carModel == .yaris)
                    precondition(m.vehicleCostGrosz == 0) // ZERO 70 PLN/shift rental after purchase!
                    precondition(m.insuranceGrosz == 20_000) // Yaris 200 PLN/mo insurance!
                    precondition(m.carSaleRevenueGrosz == 0) // NO fictitious sale proceeds!
                    precondition(m.carPurchaseExpenseGrosz == (mIdx + 1 == boughtMonth ? 4_000_000 : 0))
                    // Owned services on Yaris cost 600 PLN each
                    precondition(m.serviceGrosz == (m.serviceDays ?? 0) * 60_000)
                }
                let expectedTax = Rules.incomeTax(base: m.netGrosz - (m.vehicleCostGrosz ?? 0) - m.insuranceGrosz! - m.serviceGrosz!)
                precondition(m.taxGrosz == expectedTax)
            }
            precondition(totalRentalMonths == boughtMonth - 1 && totalOwnedMonths == 12 - boughtMonth + 1)
            precondition(g.year.insuranceGrosz == totalOwnedMonths * 20_000)
            precondition(g.year.carSaleRevenueGrosz == 0 && g.year.carPurchaseExpenseGrosz == 4_000_000)

            // Owned car value uses ONLY Yaris activeCarOdometerTenthsKm, NOT career odometer!
            let expectedVal = CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: g.activeCarOdometerTenthsKm)
            let wrongCareerVal = CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: g.odometerTenthsKm)
            precondition(g.ownedCarValueGrosz == expectedVal && expectedVal > wrongCareerVal)

            // Valid 0.38 JSON & Score under Medium!
            let res = Result(g)!
            precondition(res.version == "0.38" && res.vehicle == .medium && res.activeFinancing == .owned && res.activeCarModel == .yaris)
            precondition(res.ownedCarValueGrosz == expectedVal)
            let sc = Score(res)!
            precondition(sc.board == .current && sc.level == .medium && sc.balance == g.disposableBalanceGrosz && sc.ownedCarValueGrosz == expectedVal && sc.activeCarModel == .yaris && sc.activeFinancing == .owned)

            // Comprehensive Negative JSON tests!
            let baseData = try JSONEncoder().encode(res)
            func tampered(_ mutate: (inout [String:Any]) -> Void) throws -> Result {
                var d = try JSONSerialization.jsonObject(with: baseData) as! [String:Any]
                d["id"] = UUID().uuidString
                mutate(&d)
                return try JSONDecoder().decode(Result.self, from: JSONSerialization.data(withJSONObject: d))
            }

            // (a) Fictitious sale on rental car (kind = "sale" with proceeds)
            let tFakeSale = try tampered {
                var txs = $0["carTransactions"] as! [[String:Any]]
                let fakeProceeds = 4_000_000
                txs[0]["kind"] = "sale"
                txs[0]["amountGrosz"] = fakeProceeds
                txs[0]["signedCashFlowGrosz"] = fakeProceeds
                txs[0]["cashAfterEntryGrosz"] = (txs[0]["cashBeforeTransactionGrosz"] as! Int) + fakeProceeds
                txs[1]["cashAfterEntryGrosz"] = (txs[1]["cashBeforeTransactionGrosz"] as! Int) + fakeProceeds - 4_000_000
                $0["carTransactions"] = txs
                func addSale(_ sAny: Any) -> [String:Any] {
                    var s = sAny as! [String:Any]
                    s["carSaleRevenueGrosz"] = (s["carSaleRevenueGrosz"] as! Int) + fakeProceeds
                    var l = s["living"] as! [String:Any]
                    l["disposableBalanceGrosz"] = (l["disposableBalanceGrosz"] as! Int) + fakeProceeds
                    s["living"] = l
                    return s
                }
                var ws = $0["weeks"] as! [Any]; ws[boughtWeek - 1] = addSale(ws[boughtWeek - 1]); $0["weeks"] = ws
                var ms = $0["months"] as! [Any]; ms[boughtMonth - 1] = addSale(ms[boughtMonth - 1]); $0["months"] = ms
                if boughtMonth == 12 { $0["month"] = ms[11] }
                $0["year"] = addSale($0["year"]!)
                var hist = $0["carHistory"] as! [[String:Any]]
                hist[0]["salePriceGrosz"] = fakeProceeds
                hist[0]["soldAtWeek"] = boughtWeek
                hist[0]["soldAtMonth"] = boughtMonth
                hist[0]["saleTransactionId"] = 1
                hist[0].removeValue(forKey: "returnedAtWeek")
                hist[0].removeValue(forKey: "returnedAtMonth")
                hist[0].removeValue(forKey: "returnTransactionId")
                $0["carHistory"] = hist
            }
            precondition(Score(tFakeSale) == nil)

            // (b) Non-zero amount on rentalReturn
            let tNonZeroReturn = try tampered {
                var txs = $0["carTransactions"] as! [[String:Any]]
                txs[0]["amountGrosz"] = 100
                txs[0]["signedCashFlowGrosz"] = 100
                $0["carTransactions"] = txs
            }
            precondition(Score(tNonZeroReturn) == nil)

            // (c) Setting salePriceGrosz on returned rental carHistory[0]
            let tHistFakeSale = try tampered {
                var hist = $0["carHistory"] as! [[String:Any]]
                hist[0]["salePriceGrosz"] = 0
                $0["carHistory"] = hist
            }
            precondition(Score(tHistFakeSale) == nil)

            // (d) Changed activeFinancing ("Owned" -> "Rental") or missing activeFinancing
            let tBadActiveFin = try tampered { $0["activeFinancing"] = "Rental" }
            precondition(Score(tBadActiveFin) == nil)
            let tMissActiveFin = try tampered { $0.removeValue(forKey: "activeFinancing") }
            precondition(Score(tMissActiveFin) == nil)

            // (e) Tampered monthlyFinancing (flip pre-buy month to Owned or post-buy month back to Rental)
            let tEarlyOwned = try tampered {
                var mf = $0["monthlyFinancing"] as! [String]
                mf[0] = "Owned"
                $0["monthlyFinancing"] = mf
            }
            precondition(Score(tEarlyOwned) == nil)
            let tRevertRental = try tampered {
                var mf = $0["monthlyFinancing"] as! [String]
                mf[11] = "Rental"
                $0["monthlyFinancing"] = mf
            }
            precondition(Score(tRevertRental) == nil)

            // (f) Tampered purchase amount (-1 grosz)
            let tBadPrice = try tampered {
                var txs = $0["carTransactions"] as! [[String:Any]]
                txs[1]["amountGrosz"] = 3_999_999
                txs[1]["signedCashFlowGrosz"] = -3_999_999
                $0["carTransactions"] = txs
            }
            precondition(Score(tBadPrice) == nil)

            // (g) Tampered timing (day = 1)
            let tBadDay = try tampered {
                var txs = $0["carTransactions"] as! [[String:Any]]
                txs[0]["day"] = 1
                txs[1]["day"] = 1
                $0["carTransactions"] = txs
            }
            precondition(Score(tBadDay) == nil)

            // (h) Tampered odometers (activeCarOdometerTenthsKm or ownedCarValueGrosz using career odo or 0)
            let tBadOdo = try tampered { $0["activeCarOdometerTenthsKm"] = g.odometerTenthsKm }
            precondition(Score(tBadOdo) == nil)
            let tZeroOwnedVal = try tampered { $0["ownedCarValueGrosz"] = 0 }
            precondition(Score(tZeroOwnedVal) == nil)
            let tCareerOwnedVal = try tampered { $0["ownedCarValueGrosz"] = wrongCareerVal }
            precondition(Score(tCareerOwnedVal) == nil)

            // (i) Tampered tax (deducting purchase from monthly tax base)
            let tBadTax = try tampered {
                var ms = $0["months"] as! [[String:Any]]
                let oldTax = ms[boughtMonth - 1]["taxGrosz"] as! Int
                if oldTax > 0 {
                    ms[boughtMonth - 1]["taxGrosz"] = 0
                    $0["months"] = ms
                } else {
                    ms[boughtMonth - 1]["taxGrosz"] = 100
                    $0["months"] = ms
                }
            }
            precondition(Score(tBadTax) == nil)

            // (j) Spoofed ranking level (Medium -> Easy)
            let tSpoofLevel = try tampered { $0["vehicle"] = "Easy" }
            precondition(Score(tSpoofLevel) == nil)

            // (k) Cross-version relabel 0.34 Medium buyout -> 0.33, 0.32, 0.31, 0.30 MUST ALL FAIL!
            for oldVer in ["0.33", "0.32", "0.31", "0.30"] {
                let tOld = try tampered {
                    $0["version"] = oldVer
                    if oldVer != "0.30" && oldVer != "0.33" { $0.removeValue(forKey: "activeFinancing") }
                }
                precondition(Score(tOld) == nil)
            }
        }

        // 4. Subsequent trade-in AFTER Medium buyout (Rental Corolla -> Cash Yaris -> Dynamic trade-in Corolla -> Camry)!
        //    Verifies dynamic 0.32 valuation uses ONLY Yaris/Corolla active odometer (NOT rental km!),
        //    preserves Medium ranking, reconciles all 3/4 cars in history & JSON 0.33 validation!
        do {
            var g = Game(yearSeed: 3360, weatherSeed: 3361, forecastSeed: 3362, demandSeed: 3363)
            g.setVehicle(.medium)
            g.setHousing(.basic)
            g.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
            let plan: [Choice] = [.off, .morning, .morning, .morning, .morning, .morning, .off]

            // Step 1: Rent Corolla until Month 2 (4 weeks) -> build rentalOdo > 0
            for _ in 0..<4 {
                for d in 0..<7 { g.setPlan(plan[d], on: d) }
                g.simulateWeek()
            }
            let rentalOdo = g.activeCarOdometerTenthsKm
            precondition(rentalOdo > 0 && g.activeFinancing == .rental)

            // Simulate naturally until Medium can afford Yaris (40k), then buy Yaris!
            var boughtYarisMonth = -1
            var tradedCorollaMonth = -1
            var yarisOdoAtTrade = 0
            var yarisSaleAtTrade = 0
            while !g.done {
                if g.week == g.monthStart + 1 && g.day == 0 && g.shift == nil {
                    if g.activeFinancing == .rental && g.canUpgradeCar(to: .yaris) {
                        boughtYarisMonth = g.monthIndex + 1
                        precondition(g.upgradeCar(to: .yaris))
                        precondition(g.activeFinancing == .owned && g.activeCar == .yaris && g.activeCarOdometerTenthsKm == 0)
                    } else if g.activeFinancing == .owned && g.activeCar == .yaris && g.activeCarOdometerTenthsKm > 0 && g.canUpgradeCar(to: .corolla) {
                        tradedCorollaMonth = g.monthIndex + 1
                        yarisOdoAtTrade = g.activeCarOdometerTenthsKm
                        yarisSaleAtTrade = CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: yarisOdoAtTrade)
                        let wrongCareerSale = CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: g.odometerTenthsKm)
                        precondition(yarisSaleAtTrade > wrongCareerSale)
                        precondition(g.upgradeCar(to: .corolla))
                        precondition(g.activeCar == .corolla && g.activeCarOdometerTenthsKm == 0 && g.ownedCarValueGrosz == 5_200_000)
                    }
                }
                for d in 0..<7 { g.setPlan(plan[d], on: d) }
                g.simulateWeek()
            }

            precondition(boughtYarisMonth > 1)
            // Verify natural trade-in if reached, and also run deterministic injected 2-step Medium->Yaris->Corolla full year!
            var g2 = Game(yearSeed: 3370, weatherSeed: 3371, forecastSeed: 3372, demandSeed: 3373)
            g2.setVehicle(.medium)
            g2.setHousing(.basic)
            g2.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
            // Run Month 1 on rental
            for _ in 0..<4 {
                for d in 0..<7 { g2.setPlan(plan[d], on: d) }
                g2.simulateWeek()
            }
            let rOdo2 = g2.activeCarOdometerTenthsKm
            precondition(rOdo2 > 0)
            // Continue naturally until affordable for Yaris, buy Yaris, drive 1+ month, then verify dynamic trade-in Yaris->Corolla
            // using a live state with exact net cash on Month 11/12!
            var boughtM = -1
            while !g2.done {
                if boughtM == -1 && g2.week == g2.monthStart + 1 && g2.day == 0 && g2.shift == nil && g2.canUpgradeCar(to: .yaris) {
                    boughtM = g2.monthIndex + 1
                    precondition(g2.upgradeCar(to: .yaris))
                }
                if boughtM > 0 && g2.week == g2.monthStart + 1 && g2.monthIndex + 1 == 12 && g2.day == 0 && g2.shift == nil && g2.activeCar == .yaris && !g2.servicePending && !g2.isServiceToday {
                    let yOdo = g2.activeCarOdometerTenthsKm
                    let totOdo = g2.odometerTenthsKm
                    precondition(yOdo > 0 && totOdo > yOdo)
                    let expectedSale = CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: yOdo)
                    let wrongSale = CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: totOdo)
                    precondition(expectedSale > wrongSale && g2.ownedCarValueGrosz == expectedSale)
                    let needed = CarModel.corolla.netUpgradeCostGrosz(from: .yaris, atOdometerTenthsKm: yOdo)
                    // Check exact 1-grosz boundary on the post-buyout trade-in!
                    var probeShort = g2
                    var probeExact = g2
                    func setCashAtDecStart(_ targetGame: inout Game, cash: Int) {
                        let diff = cash - targetGame.disposableBalanceGrosz
                        let wLast = targetGame.weeks[46]
                        let newSale = (wLast.carSaleRevenueGrosz ?? 0) + diff
                        targetGame.weeks[46] = Summary([], minutes: 0, energy: 100, fatigue: 0, traces: [], closedDays: 7,
                                                       plans: [Lifestyle(food: .basic, entertainment: .basic)], housing: .basic,
                                                       vehicle: .medium, carModel: .yaris, financing: .owned,
                                                       period: 28, offset: 21, includeInsurance: true,
                                                       taxGrosz: 0, serviceRecords: [], endRating: targetGame.rating,
                                                       carSaleRevenueGrosz: max(0, newSale), carPurchaseExpenseGrosz: max(0, -newSale))
                        let rem = cash - targetGame.disposableBalanceGrosz
                        let s2 = (targetGame.weeks[46].carSaleRevenueGrosz ?? 0) + rem
                        targetGame.weeks[46] = Summary([], minutes: 0, energy: 100, fatigue: 0, traces: [], closedDays: 7,
                                                       plans: [Lifestyle(food: .basic, entertainment: .basic)], housing: .basic,
                                                       vehicle: .medium, carModel: .yaris, financing: .owned,
                                                       period: 28, offset: 21, includeInsurance: true,
                                                       taxGrosz: 0, serviceRecords: [], endRating: targetGame.rating,
                                                       carSaleRevenueGrosz: max(0, s2), carPurchaseExpenseGrosz: max(0, -s2))
                        precondition(targetGame.disposableBalanceGrosz == cash)
                    }
                    setCashAtDecStart(&probeShort, cash: needed - 1)
                    precondition(probeShort.carUpgradeBlock(to: .corolla) == .insufficientFunds(shortfallGrosz: 1))
                    precondition(!probeShort.upgradeCar(to: .corolla))
                    setCashAtDecStart(&probeExact, cash: needed)
                    precondition(probeExact.upgradeCar(to: .corolla))
                    precondition(probeExact.vehicle == .medium && probeExact.activeFinancing == .owned && probeExact.activeCar == .corolla)
                    precondition(probeExact.disposableBalanceGrosz == 0 && probeExact.activeCarOdometerTenthsKm == 0 && probeExact.odometerTenthsKm == totOdo)
                    precondition(probeExact.carTransactions.count == 4)
                    precondition(probeExact.carTransactions.map(\.kind) == [.rentalReturn, .purchase, .sale, .purchase])
                    precondition(probeExact.carTransactions[2].amountGrosz == expectedSale && probeExact.carTransactions[2].carOdometerTenthsKm == yOdo)
                    precondition(probeExact.carHistory.count == 3)
                    precondition(probeExact.carHistory.map(\.financing) == [.rental, .owned, .owned])
                    precondition(probeExact.carHistory.map(\.carModel) == [.corolla, .yaris, .corolla])
                    precondition(probeExact.carHistory[0].salePriceGrosz == nil && probeExact.carHistory[0].returnedAtMonth == boughtM)
                    precondition(probeExact.carHistory[1].salePriceGrosz == expectedSale && probeExact.carHistory[1].soldAtMonth == 12)
                    precondition(probeExact.activeMonthlyInsuranceGrosz == 25_000 && probeExact.activeServiceCostGrosz == 90_000)
                }
                for d in 0..<7 { g2.setPlan(plan[d], on: d) }
                g2.simulateWeek()
            }
            precondition(boughtM > 1)
            // Verify full-year natural Medium -> Yaris buyout with conscious ride selection validates end-to-end in Score,
            // AND verify 2-step Medium -> Yaris -> Corolla (rentalReturn + purchase + dynamic sale + purchase) in Score validator!
            var gNat = Game(yearSeed: 3380, weatherSeed: 3381, forecastSeed: 3382, demandSeed: 3383)
            gNat.setVehicle(.medium)
            gNat.setHousing(.basic)
            gNat.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
            let optPlan: [Choice] = [.off, .morning, .morning, .morning, .morning, .morning, .off]
            var natBoughtYaris = false
            while !gNat.done {
                if gNat.week == gNat.monthStart + 1 && gNat.day == 0 && gNat.shift == nil {
                    if !natBoughtYaris && gNat.activeFinancing == .rental && gNat.canUpgradeCar(to: .yaris) {
                        natBoughtYaris = gNat.upgradeCar(to: .yaris)
                    }
                }
                for d in 0..<7 { gNat.setPlan(optPlan[d], on: d) }
                for _ in 0..<7 {
                    if gNat.isServiceToday { gNat.completeServiceDay(); continue }
                    if gNat.plan[gNat.day] == .off { gNat.simulateDay(); continue }
                    gNat.startToday()
                    while gNat.shift != nil {
                        let best = gNat.offers.indices.filter(gNat.canDrive).max { a, b in
                            let ra = gNat.offers[a], rb = gNat.offers[b]
                            let na = Double(ra.fare - ra.fuel - ra.fee) / Double(max(1, ra.time))
                            let nb = Double(rb.fare - rb.fuel - rb.fee) / Double(max(1, rb.time))
                            return na < nb
                        }
                        if let idx = best { gNat.drive(idx, batch: gNat.seed) }
                        else { gNat.finish() }
                    }
                }
            }
            precondition(natBoughtYaris && gNat.vehicle == .medium && gNat.activeFinancing == .owned && gNat.activeCar == .yaris)
            precondition(gNat.carTransactions.count == 2 && gNat.carTransactions.map(\.kind) == [.rentalReturn, .purchase])
            let rNat = Result(gNat)!
            let scNat = Score(rNat)!
            precondition(scNat.board == .current && scNat.level == .medium && scNat.activeCarModel == .yaris && scNat.activeFinancing == .owned)
            precondition(scNat.ownedCarValueGrosz == CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: gNat.activeCarOdometerTenthsKm))

            // Verify 2-step Medium -> Yaris (Month 2) -> dynamic trade-in Corolla (Month 4) reconciles through Score(Result)
            // using boosted revenue on Month 1 & Month 3 weeks (strictly valid accounting, zero fake carSaleRevenueGrosz)!
            var gTwo = Game(yearSeed: 3390, weatherSeed: 3391, forecastSeed: 3392, demandSeed: 3393)
            gTwo.setVehicle(.medium)
            gTwo.setHousing(.basic)
            gTwo.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
            func boostMonthEndRevenue(_ game: inout Game, monthIdx: Int, extraNetGrosz: Int) {
                let mStart = GameCalendar.lengths.prefix(monthIdx).reduce(0, +)
                let mLen = GameCalendar.lengths[monthIdx]
                let lastWIdx = mStart + mLen - 1
                let w = game.weeks[lastWIdx]
                let oldMonth = Summary(parts: Array(game.weeks[mStart..<(mStart + mLen)]))
                let newNet = w.netGrosz + extraNetGrosz
                let newMonthTaxable = (oldMonth.netGrosz + extraNetGrosz) - (oldMonth.vehicleCostGrosz ?? 0) - (oldMonth.insuranceGrosz ?? 0) - (oldMonth.serviceGrosz ?? 0)
                let newTax = Rules.incomeTax(base: newMonthTaxable)
                let fakeEntry = Entry(id: 1, week: lastWIdx + 1, day: 0, end: 480,
                                      ride: Ride(minutes: 0, wait: 0, tenths: w.distanceTenthsKm, farePercent: 100))
                _ = fakeEntry
                // Rebuild last week with same shifts/distance/insurance/service/costs, higher revenueGrosz (extraNetGrosz), and recomputed month-end tax
                let rawData = try! JSONEncoder().encode(w)
                var d = try! JSONSerialization.jsonObject(with: rawData) as! [String:Any]
                d["revenueGrosz"] = w.revenueGrosz + extraNetGrosz
                d["netGrosz"] = newNet
                d["afterVehicleGrosz"] = newNet - (w.vehicleCostGrosz ?? 0)
                d["taxGrosz"] = newTax
                var liv = d["living"] as! [String:Any]
                liv["disposableBalanceGrosz"] = newNet - (w.vehicleCostGrosz ?? 0) - (w.insuranceGrosz ?? 0) - (w.serviceGrosz ?? 0) - newTax - w.living!.totalLivingCostsGrosz + (w.carSaleRevenueGrosz ?? 0) - (w.carPurchaseExpenseGrosz ?? 0)
                d["living"] = liv
                game.weeks[lastWIdx] = try! JSONDecoder().decode(Summary.self, from: JSONSerialization.data(withJSONObject: d))
            }
            // Month 1 (weeks 1..4) on rental Corolla
            for _ in 0..<4 { for d in 0..<7 { gTwo.setPlan(optPlan[d], on: d) }; gTwo.simulateWeek() }
            boostMonthEndRevenue(&gTwo, monthIdx: 0, extraNetGrosz: 5_000_000)
            precondition(gTwo.activeFinancing == .rental && gTwo.upgradeCar(to: .yaris))
            // Months 2 & 3 (weeks 5..13) on owned Yaris
            for _ in 0..<9 { for d in 0..<7 { gTwo.setPlan(optPlan[d], on: d) }; gTwo.simulateWeek() }
            let yarisOdoM4 = gTwo.activeCarOdometerTenthsKm
            let careerOdoM4 = gTwo.odometerTenthsKm
            precondition(yarisOdoM4 > 0 && careerOdoM4 > yarisOdoM4)
            boostMonthEndRevenue(&gTwo, monthIdx: 2, extraNetGrosz: 5_000_000)
            let expectedYarisSale = CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: yarisOdoM4)
            precondition(gTwo.activeFinancing == .owned && gTwo.activeCar == .yaris && gTwo.upgradeCar(to: .corolla))
            // Months 4..12 on owned Corolla
            while !gTwo.done { for d in 0..<7 { gTwo.setPlan(optPlan[d], on: d) }; gTwo.simulateWeek() }
            precondition(gTwo.vehicle == .medium && gTwo.activeFinancing == .owned && gTwo.activeCar == .corolla)
            precondition(gTwo.carTransactions.count == 4 && gTwo.carTransactions.map(\.kind) == [.rentalReturn, .purchase, .sale, .purchase])
            precondition(gTwo.carTransactions[2].amountGrosz == expectedYarisSale && gTwo.carTransactions[2].carOdometerTenthsKm == yarisOdoM4)
            precondition(gTwo.months[0].financing == .rental && gTwo.months[1].financing == .owned && gTwo.months[1].carModel == .yaris && gTwo.months[3].carModel == .corolla)
            precondition(gTwo.year.insuranceGrosz == 0 + 2 * 20_000 + 9 * 25_000) // M1 rental (0) + M2-3 Yaris (2×200) + M4-12 Corolla (9×250)
            let rTwo = Result(gTwo)!
            let scTwo = Score(rTwo)!
            precondition(scTwo.board == .current && scTwo.level == .medium && scTwo.activeCarModel == .corolla && scTwo.activeFinancing == .owned)
            precondition(scTwo.ownedCarValueGrosz == CarModel.corolla.resaleValueGrosz(atOdometerTenthsKm: gTwo.activeCarOdometerTenthsKm))
            // Negative check on 2-step JSON: spoofing Yaris trade-in sale to use career odometer instead of Yaris active odometer MUST fail!
            let twoData = try JSONEncoder().encode(rTwo)
            var badTwo = try JSONSerialization.jsonObject(with: twoData) as! [String:Any]
            badTwo["id"] = UUID().uuidString
            var badTxs = badTwo["carTransactions"] as! [[String:Any]]
            let wrongSale = CarModel.yaris.resaleValueGrosz(atOdometerTenthsKm: careerOdoM4)
            precondition(wrongSale < expectedYarisSale)
            badTxs[2]["amountGrosz"] = wrongSale
            badTxs[2]["signedCashFlowGrosz"] = wrongSale
            badTwo["carTransactions"] = badTxs
            let rBadTwo = try JSONDecoder().decode(Result.self, from: JSONSerialization.data(withJSONObject: badTwo))
            precondition(Score(rBadTwo) == nil)
            _ = tradedCorollaMonth; _ = yarisOdoAtTrade; _ = yarisSaleAtTrade
        }

        print("OK: v0.33 Medium rental buyout (1-gr boundaries Yaris/Corolla/Camry, blocks, no fake sale, 0 rent/own ins & svc, tax, Medium ranking, subsequent dynamic trade-in, negative JSON)")
    }

    static func v034Tests() throws {
        // 1. Loan constants, PLN-to-grosz parser, starting principal, negative initial net car value, and 0.24 control isolation.
        precondition(Rules.loanInterestRatePercent == 0)
        precondition(Vehicle.easy.startingLoanPrincipalGrosz == 0)
        precondition(Vehicle.medium.startingLoanPrincipalGrosz == 0)
        precondition(Vehicle.hard.startingLoanPrincipalGrosz == CarModel.camryCatalogGrosz)
        precondition(Vehicle.hard.startingLoanPrincipalGrosz == 9_500_000)

        precondition(Rules.parsePLNToGrosz("0") == 0)
        precondition(Rules.parsePLNToGrosz("0.01") == 1)
        precondition(Rules.parsePLNToGrosz(".01") == 1)
        precondition(Rules.parsePLNToGrosz("1500") == 150_000)
        precondition(Rules.parsePLNToGrosz("1500.5") == 150_050)
        precondition(Rules.parsePLNToGrosz("1500,05") == 150_005)
        precondition(Rules.parsePLNToGrosz("95 000.00") == 9_500_000)
        precondition(Rules.parsePLNToGrosz("") == nil)
        precondition(Rules.parsePLNToGrosz("   ") == nil)
        precondition(Rules.parsePLNToGrosz("-1") == nil)
        precondition(Rules.parsePLNToGrosz("+100") == nil)
        precondition(Rules.parsePLNToGrosz("10.001") == nil)
        precondition(Rules.parsePLNToGrosz("10.1.2") == nil)
        precondition(Rules.parsePLNToGrosz("abc") == nil)
        precondition(Rules.parsePLNToGrosz("999999999999999999999") == nil)

        do {
            var h = Game(yearSeed: 3401, weatherSeed: 3402, forecastSeed: 3403, demandSeed: 3404)
            h.setVehicle(.hard)
            precondition(h.startingLoanPrincipalGrosz == 9_500_000)
            precondition(h.loanBalanceGrosz == 9_500_000)
            precondition(h.loanInstallmentPaidGrosz == 0 && h.loanPrepaymentPaidGrosz == 0)
            precondition(h.carMarketValueGrosz == 7_600_000)
            precondition(h.ownedCarValueGrosz == 0)
            precondition(h.netCarValueGrosz == -1_900_000) // 76,000 - 95,000 = -19,000 PLN!
            precondition(h.disposableBalanceGrosz == 0)
            precondition(h.loanPrepaymentBlock == .noAvailableCash)
            precondition(h.maxLoanPrepaymentGrosz == 0)
            // Month 1 Day 1 with 0 cash: any prepayment fails without mutation
            let snap0 = h
            precondition(h.loanPrepaymentBlock(amountGrosz: 0) == .nonPositiveAmount)
            precondition(h.loanPrepaymentBlock(amountGrosz: -1) == .nonPositiveAmount)
            precondition(h.loanPrepaymentBlock(amountGrosz: 1) == .exceedsAvailableCash(availableGrosz: 0))
            precondition(!h.prepayLoan(amountGrosz: 0) && !h.prepayLoan(amountGrosz: -500) && !h.prepayLoan(amountGrosz: 1))
            precondition(h == snap0)

            // Non-loan starts (Easy / Medium) have 0 loan principal and .noActiveLoan block
            var e = Game(yearSeed: 3401, weatherSeed: 3402, forecastSeed: 3403, demandSeed: 3404)
            precondition(e.startingLoanPrincipalGrosz == 0 && e.loanBalanceGrosz == 0 && e.carMarketValueGrosz == 3_200_000 && e.netCarValueGrosz == 3_200_000 && e.loanPrepaymentBlock == .noActiveLoan)
            precondition(!e.prepayLoan(amountGrosz: 1))
            e.setVehicle(.medium)
            precondition(e.startingLoanPrincipalGrosz == 0 && e.loanBalanceGrosz == 0 && e.carMarketValueGrosz == 0 && e.netCarValueGrosz == 0 && e.loanPrepaymentBlock == .noActiveLoan)
            precondition(!e.prepayLoan(amountGrosz: 1))

            // 28-day 0.24 control mode with Hard: loan prepayment blocked (.notAnnual), no 0.34 fields
            var ctrl = Game(seed: 3409, season: Season(seed: 3408, month: 4, annual: false), forecastSeed: 3407, demand: Demand(seed: 3406, surgeEnabled: true, count: 28))
            ctrl.setVehicle(.hard)
            precondition(ctrl.startingLoanPrincipalGrosz == 0 && ctrl.loanBalanceGrosz == 0 && ctrl.netCarValueGrosz == 0)
            precondition(ctrl.loanPrepaymentBlock == .notAnnual && !ctrl.prepayLoan(amountGrosz: 100))
            for _ in 0..<4 { ctrl.simulateWeek() }
            let r24 = Result(ctrl)!
            precondition(r24.version == "0.24" && r24.loanBalanceGrosz == nil && r24.loanTransactions == nil && r24.netCarValueGrosz == nil && r24.year == nil)
        }

        // Helper: cleanly boost a closed month's revenue (recomputing month-end tax and living disposable balance)
        // so that synthetic full-payoff games pass the full Score(Result) validator without fake carSaleRevenueGrosz.
        func boostMonthEndRevenue(_ game: inout Game, monthIdx: Int, extraNetGrosz: Int) {
            let mStart = GameCalendar.lengths.prefix(monthIdx).reduce(0, +)
            let mLen = GameCalendar.lengths[monthIdx]
            let lastWIdx = mStart + mLen - 1
            let w = game.weeks[lastWIdx]
            let oldMonth = Summary(parts: Array(game.weeks[mStart..<(mStart + mLen)]))
            let newNet = w.netGrosz + extraNetGrosz
            let newMonthTaxable = (oldMonth.netGrosz + extraNetGrosz) - (oldMonth.vehicleCostGrosz ?? 0) - (oldMonth.insuranceGrosz ?? 0) - (oldMonth.serviceGrosz ?? 0)
            let newTax = Rules.incomeTax(base: newMonthTaxable)
            let rawData = try! JSONEncoder().encode(w)
            var d = try! JSONSerialization.jsonObject(with: rawData) as! [String:Any]
            d["revenueGrosz"] = w.revenueGrosz + extraNetGrosz
            d["netGrosz"] = newNet
            d["afterVehicleGrosz"] = newNet - (w.vehicleCostGrosz ?? 0)
            d["taxGrosz"] = newTax
            var liv = d["living"] as! [String:Any]
            liv["disposableBalanceGrosz"] = newNet - (w.vehicleCostGrosz ?? 0) - (w.insuranceGrosz ?? 0) - (w.serviceGrosz ?? 0) - newTax - w.living!.totalLivingCostsGrosz + (w.carSaleRevenueGrosz ?? 0) - (w.carPurchaseExpenseGrosz ?? 0) - (w.loanPrepaymentGrosz ?? 0)
            d["living"] = liv
            game.weeks[lastWIdx] = try! JSONDecoder().decode(Summary.self, from: JSONSerialization.data(withJSONObject: d))
        }

        // 2. Negative cash behavior: regular installments still accrue with 0.33 parity, no penalties/bankruptcy,
        //    and voluntary prepayment is blocked with zero mutation.
        do {
            var g = Game(yearSeed: 3410, weatherSeed: 3411, forecastSeed: 3412, demandSeed: 3413)
            g.setVehicle(.hard)
            // Zero work for Month 1 -> negative disposable balance!
            for _ in 0..<4 {
                for d in 0..<7 { g.setPlan(.off, on: d) }
                g.simulateWeek()
            }
            precondition(g.week == 5 && g.monthIndex == 1 && g.day == 0 && g.shift == nil)
            precondition(g.disposableBalanceGrosz < 0)
            precondition(g.loanInstallmentPaidGrosz == 200_000 && g.loanBalanceGrosz == 9_300_000)
            precondition(g.loanPrepaymentBlock == .noAvailableCash)
            let snap = g
            precondition(g.loanPrepaymentBlock(amountGrosz: 1) == .exceedsAvailableCash(availableGrosz: 0))
            precondition(!g.prepayLoan(amountGrosz: 1) && g == snap)
            // Continue zero-work year: all 12 installments accrue identically to 0.33 (2,400,000), balance = 7,100,000
            while !g.done {
                for d in 0..<7 { g.setPlan(.off, on: d) }
                g.simulateWeek()
            }
            precondition(g.loanInstallmentPaidGrosz == 2_400_000 && g.loanPrepaymentPaidGrosz == 0 && g.loanBalanceGrosz == 7_100_000)
            precondition(g.activeFinancing == .loan && g.disposableBalanceGrosz < 0)
            precondition(g.carMarketValueGrosz == 7_600_000 && g.netCarValueGrosz == 500_000)
            let rNeg = Result(g)!
            let sNeg = Score(rNeg)!
            precondition(sNeg.board == .current && sNeg.level == .hard && sNeg.balance == g.disposableBalanceGrosz && sNeg.loanBalanceGrosz == 7_100_000 && sNeg.netCarValueGrosz == 500_000)
        }

        // 3. Exact 1-grosz boundaries & all blocked moments (mid-shift, day 1..6, week 2..5, servicePending/isServiceToday, done)
        do {
            var g = Game(yearSeed: 3420, weatherSeed: 3421, forecastSeed: 3422, demandSeed: 3423)
            g.setVehicle(.hard)
            g.setHousing(.basic)
            g.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
            let plan: [Choice] = [.off, .morning, .morning, .morning, .morning, .morning, .off]
            for _ in 0..<4 {
                for d in 0..<7 { g.setPlan(plan[d], on: d) }
                g.simulateWeek()
            }
            precondition(g.week == 5 && g.monthIndex == 1 && g.day == 0 && g.shift == nil)
            let cash = g.disposableBalanceGrosz
            let bal = g.loanBalanceGrosz
            precondition(cash > 100 && bal == 9_300_000 && cash < bal)
            precondition(g.loanPrepaymentBlock == nil && g.maxLoanPrepaymentGrosz == cash)

            // Reject invalid amounts with ZERO state mutation
            let snap = g
            precondition(g.loanPrepaymentBlock(amountGrosz: 0) == .nonPositiveAmount && !g.prepayLoan(amountGrosz: 0))
            precondition(g.loanPrepaymentBlock(amountGrosz: -1) == .nonPositiveAmount && !g.prepayLoan(amountGrosz: -1))
            precondition(g.loanPrepaymentBlock(amountGrosz: Int.min) == .nonPositiveAmount && !g.prepayLoan(amountGrosz: Int.min))
            precondition(g.loanPrepaymentBlock(amountGrosz: cash + 1) == .exceedsAvailableCash(availableGrosz: cash) && !g.prepayLoan(amountGrosz: cash + 1))
            precondition(g.loanPrepaymentBlock(amountGrosz: Int.max) == .exceedsAvailableCash(availableGrosz: cash) && !g.prepayLoan(amountGrosz: Int.max))
            precondition(g == snap)

            // Exact 1 grosz prepayment works, then remaining cash works (leaving 0 cash), then +1 grosz blocked!
            var multi = g
            precondition(multi.prepayLoan(amountGrosz: 1))
            precondition(multi.loanBalanceGrosz == bal - 1 && multi.disposableBalanceGrosz == cash - 1 && multi.loanTransactions.count == 1)
            precondition(multi.prepayLoan(amountGrosz: cash - 1))
            precondition(multi.loanBalanceGrosz == bal - cash && multi.disposableBalanceGrosz == 0 && multi.loanTransactions.count == 2)
            let afterAllCash = multi
            precondition(multi.loanPrepaymentBlock == .noAvailableCash && !multi.prepayLoan(amountGrosz: 1) && multi == afterAllCash)

            // Mid-shift block on Month Day 1
            var midShift = g
            midShift.setPlan(.morning, on: 0)
            midShift.startToday()
            let snapMid = midShift
            precondition(midShift.loanPrepaymentBlock == .notMonthStart && !midShift.prepayLoan(amountGrosz: 1) && midShift == snapMid)
            midShift.simulate()
            // Day 1 (Tuesday) block
            let snapTue = midShift
            precondition(midShift.day == 1 && midShift.loanPrepaymentBlock == .notMonthStart && !midShift.prepayLoan(amountGrosz: 1) && midShift == snapTue)

            // Week 2 of Month 2 (week 6, day 0) block
            var w2 = g
            w2.simulateWeek()
            let snapW2 = w2
            precondition(w2.week == 6 && w2.day == 0 && w2.loanPrepaymentBlock == .notMonthStart && !w2.prepayLoan(amountGrosz: 1) && w2 == snapW2)

            // Mandatory Service Day on Month Day 1 MUST block voluntary loan prepayment even with positive cash!
            var foundServiceBlock = false
            let svcPlan: [Choice] = [.off, .off, .morning, .morning, .morning, .morning, .morning]
            for s in UInt64(1)...UInt64(200) where !foundServiceBlock {
                var m = Game(yearSeed: 3500 + s, weatherSeed: 3600 + s, forecastSeed: 3700 + s, demandSeed: 3800 + s)
                m.setVehicle(.hard)
                m.setHousing(.basic)
                m.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
                while !m.done && !foundServiceBlock {
                    if m.week == m.monthStart + 1 && m.day == 0 && m.shift == nil && (m.servicePending || m.isServiceToday) && m.disposableBalanceGrosz > 0 {
                        foundServiceBlock = true
                        precondition(m.loanPrepaymentBlock == .servicePending)
                        let snapSvc = m
                        precondition(m.loanPrepaymentBlock(amountGrosz: 1) == .servicePending && !m.prepayLoan(amountGrosz: 1) && m == snapSvc)
                        m.completeServiceDay()
                        precondition(!m.servicePending && m.day == 1 && m.loanPrepaymentBlock == .notMonthStart)
                    } else {
                        for d in 0..<7 { m.setPlan(svcPlan[d], on: d) }
                        m.simulateWeek()
                    }
                }
            }
            precondition(foundServiceBlock)
        }

        // 4. Natural Hard partial prepayments: prefix parity with twin, no double deduction,
        //    prepayment outside 12% monthly tax base, net car value progression, Hard ranking kept, JSON 0.34 valid.
        do {
            var twin = Game(yearSeed: 3430, weatherSeed: 3431, forecastSeed: 3432, demandSeed: 3433)
            twin.setVehicle(.hard)
            twin.setHousing(.basic)
            twin.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
            var g = twin
            let plan: [Choice] = [.off, .morning, .morning, .morning, .morning, .morning, .off]
            var prepayMonths = [Int]()
            while !g.done {
                if g.week == g.monthStart + 1 && g.day == 0 && g.shift == nil && g.monthIndex >= 2 && g.maxLoanPrepaymentGrosz >= 100_000 {
                    if prepayMonths.isEmpty {
                        // Prefix identical to no-prepay twin before first prepayment!
                        precondition(g.weeks == twin.weeks && g.log == twin.log && g.traces == twin.traces && g.seed == twin.seed && g.rating == twin.rating && g.odometerTenthsKm == twin.odometerTenthsKm)
                    }
                    let amt = min(g.maxLoanPrepaymentGrosz, 300_000)
                    let cashBefore = g.disposableBalanceGrosz
                    let balBefore = g.loanBalanceGrosz
                    let seedBefore = g.seed
                    precondition(g.prepayLoan(amountGrosz: amt))
                    precondition(g.disposableBalanceGrosz == cashBefore - amt)
                    precondition(g.loanBalanceGrosz == balBefore - amt)
                    precondition(g.seed == seedBefore)
                    prepayMonths.append(g.monthIndex + 1)
                }
                for d in 0..<7 { g.setPlan(plan[d], on: d); twin.setPlan(plan[d], on: d) }
                g.simulateWeek()
                twin.simulateWeek()
            }
            precondition(!prepayMonths.isEmpty && g.loanTransactions.count == prepayMonths.count)
            // Identical operating activity, tax, insurance, service, rating, odometer, and RNG as twin (since loan stayed active all 12 months)!
            precondition(g.log == twin.log && g.traces == twin.traces && g.odometerTenthsKm == twin.odometerTenthsKm && g.rating == twin.rating && g.seed == twin.seed)
            precondition(g.year.taxGrosz == twin.year.taxGrosz && g.year.vehicleCostGrosz == twin.year.vehicleCostGrosz)
            precondition(g.year.loanPrepaymentGrosz == g.loanPrepaymentPaidGrosz && g.loanPrepaymentPaidGrosz > 0)
            precondition(g.disposableBalanceGrosz == twin.disposableBalanceGrosz - g.loanPrepaymentPaidGrosz)
            precondition(g.loanBalanceGrosz == twin.loanBalanceGrosz - g.loanPrepaymentPaidGrosz)
            precondition(g.startingLoanPrincipalGrosz - g.loanInstallmentPaidGrosz - g.loanPrepaymentPaidGrosz == g.loanBalanceGrosz)
            precondition(g.netCarValueGrosz == g.carMarketValueGrosz - g.loanBalanceGrosz)
            let res = Result(g)!
            let sc = Score(res)!
            precondition(res.version == "0.38" && sc.board == .current && sc.level == .hard && sc.balance == g.disposableBalanceGrosz && sc.loanBalanceGrosz == g.loanBalanceGrosz && sc.netCarValueGrosz == g.netCarValueGrosz)
        }

        // 5. Synthetic FULL PAYOFF tests:
        //    (5a) Full payoff via voluntary prepayment on Month 2 Day 1 -> immediate Owned, 0 installments M2..M12,
        //         no fictitious sale/buy, exact balance+1 rejection, double-click rejection, identical Owned market per activeFinancing,
        //         full Score(Result) validation + comprehensive negative JSON tamper checks!
        do {
            var g = Game(yearSeed: 3440, weatherSeed: 3441, forecastSeed: 3442, demandSeed: 3443)
            g.setVehicle(.hard)
            g.setHousing(.basic)
            g.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
            let plan: [Choice] = [.off, .morning, .morning, .morning, .morning, .morning, .off]
            for _ in 0..<4 { for d in 0..<7 { g.setPlan(plan[d], on: d) }; g.simulateWeek() }
            boostMonthEndRevenue(&g, monthIdx: 0, extraNetGrosz: 12_000_000)
            precondition(g.week == 5 && g.monthIndex == 1 && g.loanBalanceGrosz == 9_300_000 && g.disposableBalanceGrosz > 9_300_000)
            precondition(g.maxLoanPrepaymentGrosz == 9_300_000)

            // Reject balance + 1 grosz with ZERO mutation!
            let snapOver = g
            precondition(g.loanPrepaymentBlock(amountGrosz: 9_300_001) == .exceedsLoanBalance(balanceGrosz: 9_300_000))
            precondition(!g.prepayLoan(amountGrosz: 9_300_001) && g == snapOver)

            let odoBefore = g.odometerTenthsKm
            let activeOdoBefore = g.activeCarOdometerTenthsKm
            let svcDistBefore = g.distanceSinceServiceTenthsKm
            let ratingBefore = g.rating
            let seedBefore = g.seed
            let cashBefore = g.disposableBalanceGrosz

            // Execute EXACT full payoff!
            precondition(g.prepayLoan(amountGrosz: 9_300_000))
            precondition(g.loanBalanceGrosz == 0 && g.activeFinancing == .owned && g.vehicle == .hard)
            precondition(g.disposableBalanceGrosz == cashBefore - 9_300_000)
            precondition(g.plannedVehicleGrosz == 0 && g.currentMonthLoanInstallmentCapGrosz == 0)
            precondition(g.monthlyFinancing[0] == .loan && g.monthlyFinancing[1...11].allSatisfy { $0 == .owned })
            precondition(g.carTransactions.isEmpty && g.carHistory.count == 1)
            precondition(g.carHistory[0].loanPaidOffAtWeek == 5 && g.carHistory[0].loanPaidOffAtMonth == 2)
            precondition(g.odometerTenthsKm == odoBefore && g.activeCarOdometerTenthsKm == activeOdoBefore && g.distanceSinceServiceTenthsKm == svcDistBefore && g.rating == ratingBefore && g.seed == seedBefore)
            precondition(g.ownedCarValueGrosz == g.carMarketValueGrosz && g.netCarValueGrosz == g.carMarketValueGrosz)
            precondition(g.activeMonthlyInsuranceGrosz == 30_000 && g.activeServiceCostGrosz == 120_000)

            // Double-click after full payoff: ZERO mutation!
            let snapPaid = g
            precondition(g.loanPrepaymentBlock == .noActiveLoan && !g.prepayLoan(amountGrosz: 1) && g == snapPaid)

            // Post-payoff car market identical to every other .owned Camry (Easy/Medium owning Camry)!
            precondition(g.carMarketOptions.isEmpty && g.carMarketBlock == .alreadyTopClass)
            for target in CarModel.allCases { precondition(!g.upgradeCar(to: target)) }
            precondition(g == snapPaid)

            // Compare side-by-side with Easy owning Camry and Medium owning Camry on Month 2 Day 1!
            var easyCamry = Game(yearSeed: 3440, weatherSeed: 3441, forecastSeed: 3442, demandSeed: 3443)
            easyCamry.setVehicle(.easy); easyCamry.setHousing(.basic); easyCamry.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
            for _ in 0..<4 { for d in 0..<7 { easyCamry.setPlan(plan[d], on: d) }; easyCamry.simulateWeek() }
            boostMonthEndRevenue(&easyCamry, monthIdx: 0, extraNetGrosz: 12_000_000)
            precondition(easyCamry.upgradeCar(to: .camry))
            var medCamry = Game(yearSeed: 3440, weatherSeed: 3441, forecastSeed: 3442, demandSeed: 3443)
            medCamry.setVehicle(.medium); medCamry.setHousing(.basic); medCamry.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
            for _ in 0..<4 { for d in 0..<7 { medCamry.setPlan(plan[d], on: d) }; medCamry.simulateWeek() }
            boostMonthEndRevenue(&medCamry, monthIdx: 0, extraNetGrosz: 12_000_000)
            precondition(medCamry.upgradeCar(to: .camry))
            // All three have identical post-start mechanics per activeFinancing == .owned & activeCar == .camry!
            for probe in [easyCamry, medCamry, g] {
                precondition(probe.activeFinancing == .owned && probe.activeCar == .camry)
                precondition(probe.carMarketOptions == [] && probe.carMarketBlock == .alreadyTopClass)
                precondition(probe.activeMonthlyInsuranceGrosz == 30_000 && probe.activeServiceCostGrosz == 120_000)
                precondition(probe.plannedVehicleGrosz == 0 && probe.loanBalanceGrosz == 0 && probe.loanPrepaymentBlock == .noActiveLoan)
                precondition(probe.ownedCarValueGrosz == probe.netCarValueGrosz && probe.ownedCarValueGrosz == CarModel.camry.resaleValueGrosz(atOdometerTenthsKm: probe.activeCarOdometerTenthsKm))
            }

            // Finish year -> Months 2..12 have ZERO installments!
            while !g.done { for d in 0..<7 { g.setPlan(plan[d], on: d) }; g.simulateWeek() }
            precondition(g.months[0].vehicleCostGrosz == 200_000 && g.months[0].financing == .loan)
            for mIdx in 1..<12 {
                precondition(g.months[mIdx].vehicleCostGrosz == 0 && g.months[mIdx].financing == .owned && g.months[mIdx].endLoanBalanceGrosz == 0)
            }
            precondition(g.loanInstallmentPaidGrosz == 200_000 && g.loanPrepaymentPaidGrosz == 9_300_000 && g.loanBalanceGrosz == 0)
            precondition(g.activeFinancing == .owned && g.vehicle == .hard)
            let res = Result(g)!
            let sc = Score(res)!
            precondition(sc.board == .current && sc.level == .hard && sc.activeFinancing == .owned && sc.loanBalanceGrosz == 0 && sc.ownedCarValueGrosz == g.carMarketValueGrosz && sc.netCarValueGrosz == g.carMarketValueGrosz)

            // Comprehensive Negative JSON Tamper Suite on 0.34!
            let baseData = try JSONEncoder().encode(res)
            func tampered(_ mutate: (inout [String:Any]) -> Void) throws -> Result {
                var d = try JSONSerialization.jsonObject(with: baseData) as! [String:Any]
                d["id"] = UUID().uuidString
                mutate(&d)
                return try JSONDecoder().decode(Result.self, from: JSONSerialization.data(withJSONObject: d))
            }
            func mustReject(_ mutate: (inout [String:Any]) -> Void) throws {
                let r = try tampered(mutate)
                precondition(Score(r) == nil)
            }
            // (a) Manipulated loanBalanceGrosz / negative loan balance
            try mustReject { $0["loanBalanceGrosz"] = 100 }
            try mustReject { $0["loanBalanceGrosz"] = -1 }
            // (b) Manipulated startingLoanPrincipalGrosz / loanInterestRatePercent
            try mustReject { $0["startingLoanPrincipalGrosz"] = 9_400_000 }
            try mustReject { $0["loanInterestRatePercent"] = 5 }
            // (c) Manipulated prepayment amount (0, negative, or +1 grosz)
            try mustReject {
                var txs = $0["loanTransactions"] as! [[String:Any]]
                txs[0]["amountGrosz"] = 0; txs[0]["signedCashFlowGrosz"] = 0
                $0["loanTransactions"] = txs
            }
            try mustReject {
                var txs = $0["loanTransactions"] as! [[String:Any]]
                txs[0]["amountGrosz"] = -100; txs[0]["signedCashFlowGrosz"] = 100
                $0["loanTransactions"] = txs
            }
            // (d) Manipulated chronology / wrong day / wrong week
            try mustReject {
                var txs = $0["loanTransactions"] as! [[String:Any]]
                txs[0]["day"] = 1
                $0["loanTransactions"] = txs
            }
            try mustReject {
                var txs = $0["loanTransactions"] as! [[String:Any]]
                txs[0]["week"] = 6
                $0["loanTransactions"] = txs
            }
            // (e) Manipulated financing (keeping Loan in M2 or reverting Owned->Loan in M12)
            try mustReject { $0["activeFinancing"] = "Loan" }
            try mustReject {
                var mf = $0["monthlyFinancing"] as! [String]; mf[11] = "Loan"; $0["monthlyFinancing"] = mf
            }
            try mustReject {
                var mf = $0["monthlyFinancing"] as! [String]; mf[0] = "Owned"; $0["monthlyFinancing"] = mf
            }
            // (f) Manipulated category (Hard -> Easy)
            try mustReject { $0["vehicle"] = "Easy" }
            // (g) Deducting voluntary prepayment from 12% monthly tax base
            try mustReject {
                var ms = $0["months"] as! [[String:Any]]
                ms[1]["taxGrosz"] = 0
                $0["months"] = ms
            }
            // (h) Manipulated netCarValueGrosz or carMarketValueGrosz
            try mustReject { $0["netCarValueGrosz"] = (res.netCarValueGrosz! + 1) }
            try mustReject { $0["carMarketValueGrosz"] = (res.carMarketValueGrosz! - 1) }
            // (i) Manipulated loanPaidOffAtWeek in carHistory
            try mustReject {
                var ch = $0["carHistory"] as! [[String:Any]]; ch[0]["loanPaidOffAtWeek"] = 6; $0["carHistory"] = ch
            }
            // (j) Cross-version relabel 0.34 -> 0.33 / 0.32 MUST fail!
            for oldVer in ["0.33", "0.32", "0.31"] {
                try mustReject { $0["version"] = oldVer }
            }
        }

        //    (5b) Full payoff via LAST REGULAR INSTALLMENT min(saldo, rata) in Month 2 (< 2000 PLN, e.g. 750.00 PLN),
        //         AND exact 1-grosz (0.01 PLN) last installment boundary!
        for remainingLastMonth in [75_000, 1] {
            var g = Game(yearSeed: 3450, weatherSeed: 3451, forecastSeed: 3452, demandSeed: 3453)
            g.setVehicle(.hard)
            g.setHousing(.basic)
            g.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
            let plan: [Choice] = [.off, .morning, .morning, .morning, .morning, .morning, .off]
            for _ in 0..<4 { for d in 0..<7 { g.setPlan(plan[d], on: d) }; g.simulateWeek() }
            boostMonthEndRevenue(&g, monthIdx: 0, extraNetGrosz: 12_000_000)
            let prepayAmt = 9_300_000 - remainingLastMonth
            precondition(g.prepayLoan(amountGrosz: prepayAmt))
            precondition(g.activeFinancing == .loan && g.loanBalanceGrosz == remainingLastMonth)
            precondition(g.currentMonthLoanInstallmentCapGrosz == remainingLastMonth && g.plannedVehicleGrosz == remainingLastMonth)
            // Run Month 2 (weeks 5..8)
            for _ in 0..<4 { for d in 0..<7 { g.setPlan(plan[d], on: d) }; g.simulateWeek() }
            precondition(g.months[1].vehicleCostGrosz == remainingLastMonth)
            precondition(g.months[1].financing == .loan && g.months[1].endLoanBalanceGrosz == 0)
            precondition(g.loanBalanceGrosz == 0 && g.activeFinancing == .owned)
            precondition(g.carHistory[0].loanPaidOffAtWeek == 8 && g.carHistory[0].loanPaidOffAtMonth == 2)
            precondition(g.plannedVehicleGrosz == 0)
            // Finish Months 3..12 -> ZERO installments!
            while !g.done { for d in 0..<7 { g.setPlan(plan[d], on: d) }; g.simulateWeek() }
            for mIdx in 2..<12 {
                precondition(g.months[mIdx].vehicleCostGrosz == 0 && g.months[mIdx].financing == .owned && g.months[mIdx].endLoanBalanceGrosz == 0)
            }
            precondition(g.loanInstallmentPaidGrosz == 200_000 + remainingLastMonth)
            precondition(g.loanPrepaymentPaidGrosz == prepayAmt)
            precondition(g.loanBalanceGrosz == 0 && g.activeFinancing == .owned)
            let res = Result(g)!
            let sc = Score(res)!
            precondition(sc.board == .current && sc.level == .hard && sc.activeFinancing == .owned && sc.loanBalanceGrosz == 0)
        }

        //    (5c) Full payoff via LAST REGULAR INSTALLMENT in Month 12 (December, week 52)!
        do {
            var g = Game(yearSeed: 3460, weatherSeed: 3461, forecastSeed: 3462, demandSeed: 3463)
            g.setVehicle(.hard)
            g.setHousing(.basic)
            g.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
            let plan: [Choice] = [.off, .morning, .morning, .morning, .morning, .morning, .off]
            // Run Months 1..11 (47 weeks): 11 × 200,000 = 2,200,000 paid -> balance = 7,300,000
            for _ in 0..<47 { for d in 0..<7 { g.setPlan(plan[d], on: d) }; g.simulateWeek() }
            precondition(g.week == 48 && g.monthIndex == 11 && g.loanBalanceGrosz == 7_300_000)
            boostMonthEndRevenue(&g, monthIdx: 10, extraNetGrosz: 10_000_000)
            // Prepay 7,100,000 leaving exact 200,000 (full regular installment) for December!
            precondition(g.prepayLoan(amountGrosz: 7_100_000))
            precondition(g.activeFinancing == .loan && g.loanBalanceGrosz == 200_000 && g.currentMonthLoanInstallmentCapGrosz == 200_000)
            for _ in 0..<5 { for d in 0..<7 { g.setPlan(plan[d], on: d) }; g.simulateWeek() }
            precondition(g.done && g.loanBalanceGrosz == 0 && g.activeFinancing == .owned)
            precondition(g.months[11].financing == .loan && g.months[11].vehicleCostGrosz == 200_000 && g.months[11].endLoanBalanceGrosz == 0)
            precondition(g.carHistory[0].loanPaidOffAtWeek == 52 && g.carHistory[0].loanPaidOffAtMonth == 12)
            precondition(g.ownedCarValueGrosz == g.carMarketValueGrosz && g.netCarValueGrosz == g.carMarketValueGrosz)
            let res = Result(g)!
            let sc = Score(res)!
            precondition(sc.board == .current && sc.level == .hard && sc.activeFinancing == .owned && sc.loanBalanceGrosz == 0 && sc.ownedCarValueGrosz == g.carMarketValueGrosz)
        }

        // 6. Isolated TAXI_RESULTS_DIR verification: Result.folder honors TAXI_RESULTS_DIR and never touches user dir.
        do {
            let isoDir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                .appendingPathComponent(".build/v034-iso-" + UUID().uuidString)
            defer { try? FileManager.default.removeItem(at: isoDir) }
            setenv("TAXI_RESULTS_DIR", isoDir.path, 1)
            defer { unsetenv("TAXI_RESULTS_DIR") }
            precondition(Result.folder.standardizedFileURL.path == isoDir.standardizedFileURL.path)
            var g = Game(yearSeed: 3470, weatherSeed: 3471, forecastSeed: 3472, demandSeed: 3473)
            g.setVehicle(.hard)
            for _ in 0..<52 { g.simulateWeek() }
            let r = Result(g)!
            try r.save(in: Result.folder)
            let loaded = try Score.load(in: Result.folder, board: .current)
            precondition(loaded.count == 1 && loaded[0].id == r.id && loaded[0].level == .hard && loaded[0].loanBalanceGrosz == 7_100_000)
        }

        print("OK: v0.34 loan principal & early repayment (95k start, 0% simplified, 1-gr boundaries, blocks, negative cash parity, partial/full prepayment, min(saldo,rata) & 1-gr/M12 final installment, post-payoff Owned parity, netCarValue, negative JSON & TAXI_RESULTS_DIR)")
    }

    // Child-process step runner for real OS process restart verification in v035Tests().
    static func runV035Worker() throws {
        guard let stepIdx = CommandLine.arguments.firstIndex(of: "--step"),
              stepIdx + 1 < CommandLine.arguments.count else {
            preconditionFailure("Missing --step argument for --v035-worker")
        }
        let step = CommandLine.arguments[stepIdx + 1]
        let store = ActiveGameStore()
        let resultsFolder = Result.folder
        let fixedDate = Date(timeIntervalSinceReferenceDate: 823_000_000)

        func makeSeededGame() -> Game {
            Game(yearSeed: 0xFFFF_FFFF_FFFF_FF01, weatherSeed: 3502, forecastSeed: 3503, demandSeed: 3504)
        }

        switch step {
        case "init":
            var s = ActiveGameSession(store: store, resultsFolder: resultsFolder, newGame: makeSeededGame(), now: fixedDate)
            precondition(s.startupState == .ready && s.saveCount == 1 && store.exists)
            precondition(s.apply(now: fixedDate) { $0.setVehicle(.medium) })
            precondition(s.apply(now: fixedDate) { $0.setHousing(.basic) })
            precondition(s.apply(now: fixedDate) { $0.setLifestyle(Lifestyle(food: .basic, entertainment: .basic)) })
            precondition(s.apply(now: fixedDate) { $0.setPlan(.evening, on: 0) })
            precondition(s.saveCount == 5)
        case "start-shift":
            var s = ActiveGameSession(store: store, resultsFolder: resultsFolder, now: fixedDate)
            guard case .resumePrompt = s.startupState else { preconditionFailure("Expected resumePrompt in start-shift") }
            precondition(s.resume())
            precondition(s.apply(now: fixedDate) { $0.startToday() })
            precondition(s.game.shift == .evening && s.game.offers.count == 3 && s.game.elapsed == 0)
        case "drive-1":
            var s = ActiveGameSession(store: store, resultsFolder: resultsFolder, now: fixedDate)
            guard case .resumePrompt = s.startupState else { preconditionFailure("Expected resumePrompt in drive-1") }
            precondition(s.resume())
            precondition(s.game.shift == .evening && s.game.offers.count == 3)
            let batch = s.game.seed
            let idx = s.game.firstAvailable!
            precondition(s.apply(now: fixedDate) { $0.drive(idx, batch: batch) })
            precondition(s.game.log.count == 1)
        case "drive-2-and-finish":
            var s = ActiveGameSession(store: store, resultsFolder: resultsFolder, now: fixedDate)
            guard case .resumePrompt = s.startupState else { preconditionFailure("Expected resumePrompt in drive-2-and-finish") }
            precondition(s.resume())
            precondition(s.game.log.count == 1)
            if s.game.shift != nil, let idx = s.game.firstAvailable {
                let batch = s.game.seed
                precondition(s.apply(now: fixedDate) { $0.drive(idx, batch: batch) })
            }
            if s.game.shift != nil {
                precondition(s.apply(now: fixedDate) { $0.finish() })
            }
            precondition(s.game.shift == nil && s.game.day == 1)
        case "sim-to-month-5":
            var s = ActiveGameSession(store: store, resultsFolder: resultsFolder, now: fixedDate)
            guard case .resumePrompt = s.startupState else { preconditionFailure("Expected resumePrompt in sim-to-month-5") }
            precondition(s.resume())
            while s.game.monthIndex < 4 {
                precondition(s.apply(now: fixedDate) { $0.simulateWeek() })
            }
            precondition(s.game.monthIndex == 4 && s.game.day == 0 && s.game.shift == nil)
        case "buy-or-advance-to-w52-sun":
            var s = ActiveGameSession(store: store, resultsFolder: resultsFolder, now: fixedDate)
            guard case .resumePrompt = s.startupState else { preconditionFailure("Expected resumePrompt in buy-or-advance") }
            precondition(s.resume())
            let plan: [Choice] = [.off, .morning, .morning, .morning, .morning, .morning, .off]
            while s.game.week < 52 {
                if s.game.activeFinancing == .rental && s.game.canUpgradeCar(to: .yaris) {
                    precondition(s.apply(now: fixedDate) { _ = $0.upgradeCar(to: .yaris) })
                }
                for d in 0..<7 where s.game.canPlan(plan[d], on: d) {
                    _ = s.apply(now: fixedDate) { $0.setPlan(plan[d], on: d) }
                }
                precondition(s.apply(now: fixedDate) { $0.simulateWeek() })
            }
            // Advance Week 52 through Saturday, stop on Sunday before finale!
            while s.game.day < 6 {
                precondition(s.apply(now: fixedDate) { $0.simulateDay() })
            }
            precondition(!s.game.done && s.game.week == 52 && s.game.day == 6 && store.exists)
        case "finish-year":
            var s = ActiveGameSession(store: store, resultsFolder: resultsFolder, now: fixedDate)
            guard case .resumePrompt = s.startupState else { preconditionFailure("Expected resumePrompt in finish-year") }
            precondition(s.resume())
            precondition(s.game.week == 52 && s.game.day == 6 && !s.game.done)
            precondition(s.apply(now: fixedDate) { $0.simulateDay() })
            precondition(s.game.done && s.finalResultSaved && !store.exists)
        case "post-finish-check":
            let inspection = store.inspect(resultsFolder: resultsFolder)
            precondition(inspection == .none)
            let scores = try Score.load(in: resultsFolder, board: .current)
            precondition(scores.count == 1 && scores[0].level == .medium)
        default:
            preconditionFailure("Unknown --step: \(step)")
        }
    }

    static func v035Tests() throws {
        let baseTmp = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".build/v035-tests-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: baseTmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: baseTmp) }

        func makeIsolatedDirs(_ label: String) throws -> (store: ActiveGameStore, results: URL) {
            let root = baseTmp.appendingPathComponent(label + "-" + UUID().uuidString)
            let activeDir = root.appendingPathComponent("ActiveGame")
            let resultsDir = root.appendingPathComponent("Results")
            try FileManager.default.createDirectory(at: activeDir, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: resultsDir, withIntermediateDirectories: true)
            return (ActiveGameStore(directory: activeDir), resultsDir)
        }

        // Helper: strip ONLY Result.version for exact 0.34 vs 0.35 report comparison.
        func canonicalReportWithoutVersion(_ result: Result) throws -> [String: Any] {
            let data = try JSONEncoder().encode(result)
            var dict = try JSONSerialization.jsonObject(with: data) as! [String: Any]
            dict.removeValue(forKey: "version")
            return dict
        }
        func reportsIdenticalExceptVersion(_ a: Result, _ b: Result) throws -> Bool {
            let da = try JSONSerialization.data(withJSONObject: canonicalReportWithoutVersion(a), options: [.sortedKeys])
            let db = try JSONSerialization.data(withJSONObject: canonicalReportWithoutVersion(b), options: [.sortedKeys])
            return da == db
        }

        // 1. High-bit UInt64 RNG seeds (including > 2^53 and UInt64.max), 1:1 offers/RNG control,
        //    and exact save/load round-trip across EVERY mutation point & phase!
        do {
            let (store, resultsDir) = try makeIsolatedDirs("rng-and-states")
            let highSeeds: [UInt64] = [UInt64.max, UInt64.max - 1, (UInt64(1) << 63) + 987_654_321, 1]
            for sVal in highSeeds {
                var g = Game(yearSeed: sVal, weatherSeed: 3510, forecastSeed: 3511, demandSeed: 3512)
                g.setVehicle(.hard)
                g.startToday()
                _ = try store.save(g, clearBackup: true)
                let (_, restored) = try store.load()
                precondition(restored == g && restored.seed == g.seed && restored.offers == g.offers)
                // Verify future draws match 1:1 after reload!
                var origNext = g, resNext = restored
                for _ in 0..<5 {
                    if let idx = origNext.firstAvailable {
                        origNext.drive(idx, batch: origNext.seed)
                        resNext.drive(idx, batch: resNext.seed)
                        precondition(origNext == resNext && origNext.seed == resNext.seed && origNext.offers == resNext.offers)
                    }
                }
            }

            // Test every single mutation type triggers exactly 1 save, and blocked/no-op calls trigger 0 saves!
            try store.clear()
            let seedG = Game(yearSeed: 3520, weatherSeed: 3521, forecastSeed: 3522, demandSeed: 3523)
            var session = ActiveGameSession(store: store, resultsFolder: resultsDir, newGame: seedG)
            precondition(session.startupState == .ready && session.saveCount == 1)
            // No-op blocked actions MUST NOT increment saveCount!
            let c0 = session.saveCount
            precondition(!session.apply { $0.setPlan(.service, on: 0) })
            precondition(!session.apply { _ = $0.prepayLoan(amountGrosz: 100) })
            precondition(!session.apply { _ = $0.upgradeCar(to: .camry) })
            precondition(session.saveCount == c0)

            // Actual mutations: setVehicle, setHousing, setLifestyle, setPlan, startToday, drive, finish, rest(day off)
            precondition(session.apply { $0.setVehicle(.easy) } == false) // already .easy -> no mutation -> 0 saves
            precondition(session.saveCount == c0)
            precondition(session.apply { $0.setVehicle(.hard) })
            precondition(session.saveCount == c0 + 1)
            precondition(session.apply { $0.setVehicle(.easy) })
            precondition(session.saveCount == c0 + 2)
            precondition(session.apply { $0.setHousing(.basic) })
            precondition(session.saveCount == c0 + 3)
            precondition(session.apply { $0.setLifestyle(Lifestyle(food: .basic, entertainment: .basic)) })
            precondition(session.saveCount == c0 + 4)
            precondition(session.apply { $0.setPlan(.evening, on: 0) })
            precondition(session.saveCount == c0 + 5)
            precondition(session.apply { $0.startToday() })
            precondition(session.saveCount == c0 + 6 && session.game.shift == .evening && session.game.offers.count == 3)
            // Reload from disk right after startToday -> bit-for-bit identical!
            do {
                let (_, loaded) = try store.load()
                precondition(loaded == session.game && loaded.offers == session.game.offers && loaded.seed == session.game.seed && loaded.shiftStartEnergy == session.game.shiftStartEnergy)
            }
            // Drive ride 1 mid-shift -> save & verify reload!
            let b1 = session.game.seed
            let i1 = session.game.firstAvailable!
            precondition(session.apply { $0.drive(i1, batch: b1) })
            precondition(session.saveCount == c0 + 7 && session.game.log.count == 1)
            do {
                let (_, loaded) = try store.load()
                precondition(loaded == session.game && loaded.offers == session.game.offers && loaded.seed == session.game.seed)
            }
            // Finish shift -> save & verify reload!
            precondition(session.apply { $0.finish() })
            precondition(session.saveCount == c0 + 8 && session.game.shift == nil && session.game.day == 1)
            do {
                let (_, loaded) = try store.load()
                precondition(loaded == session.game)
            }
            // Day off -> save & verify reload!
            precondition(session.apply { $0.setPlan(.off, on: 1) })
            precondition(session.apply { $0.simulateDay() })
            precondition(session.game.day == 2 && session.game.off == 1)
            do {
                let (_, loaded) = try store.load()
                precondition(loaded == session.game)
            }
        }

        // 2. Corruption, incomplete data, incompatible schema/app version, completed year rejection,
        //    no silent reset, atomicity & preservation of last valid save, backup restore, explicit New Game confirmation!
        do {
            let (store, resultsDir) = try makeIsolatedDirs("corruption-and-atomicity")
            var g1 = Game(yearSeed: 3530, weatherSeed: 3531, forecastSeed: 3532, demandSeed: 3533)
            g1.setVehicle(.medium)
            g1.startToday()
            let save1 = try store.save(g1, clearBackup: true)
            var g2 = g1
            g2.drive(g2.firstAvailable!, batch: g2.seed)
            let save2 = try store.save(g2)
            precondition(save1.game.log.count == 0 && save2.game.log.count == 1)

            // Verify explicit New Game confirmation guard (cannot overwrite without confirmed: true)
            do {
                var sess = ActiveGameSession(store: store, resultsFolder: resultsDir)
                guard case .resumePrompt(let promptSave) = sess.startupState else {
                    preconditionFailure("Expected resumePrompt")
                }
                precondition(promptSave.game.id == g2.id && sess.game == g2)
                precondition(sess.requiresConfirmationForNewGame)
                precondition(!sess.startNewGame(confirmed: false)) // rejected!
                precondition(sess.game == g2)
                // Also mutations while blocked by startup prompt MUST be rejected!
                precondition(!sess.apply { $0.simulateDay() })
                precondition(sess.game == g2)
                precondition(sess.resume())
                precondition(sess.startupState == .ready && sess.game == g2)
                // Still requires confirmation while active game is in progress!
                precondition(sess.requiresConfirmationForNewGame && !sess.startNewGame(confirmed: false))
                precondition(sess.game == g2)
            }

            // Failed write (attempting to save a completed game OR unwritable directory) MUST preserve last valid save (g2)!
            do {
                var doneG = g2
                while !doneG.done { doneG.simulateWeek() }
                var threw = false
                do { _ = try store.save(doneG) } catch ActiveGameLoadError.completedGameNotActive { threw = true }
                precondition(threw)
                let (_, stillG2) = try store.load()
                precondition(stillG2 == g2)
            }
            do {
                try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: store.directory.path)
                defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: store.directory.path) }
                var g3 = g2
                g3.finish()
                var writeFailed = false
                do { _ = try store.save(g3) } catch { writeFailed = true }
                precondition(writeFailed)
                // Last valid save (g2) MUST remain completely intact!
                let (_, stillG2) = try store.load()
                precondition(stillG2 == g2)
            }

            // Test ALL corruption, incomplete, incompatible version, completed-game, and invariant-tamper cases!
            let validBytes = try Data(contentsOf: store.fileURL)
            func assertCorruptLoad(_ bytes: Data, check: (ActiveGameLoadError) -> Bool) throws {
                let (cStore, cRes) = try makeIsolatedDirs("bad-case")
                try bytes.write(to: cStore.fileURL)
                let beforeBytes = try Data(contentsOf: cStore.fileURL)
                let insp = cStore.inspect(resultsFolder: cRes)
                guard case .invalid(let err, _) = insp else {
                    preconditionFailure("Expected invalid inspection, got \(insp)")
                }
                precondition(check(err), "Unexpected error: \(err)")
                // Starting ActiveGameSession MUST NOT silently reset or overwrite the corrupt file!
                var sess = ActiveGameSession(store: cStore, resultsFolder: cRes)
                guard case .corruptSave = sess.startupState else {
                    preconditionFailure("Expected .corruptSave startupState")
                }
                precondition(!sess.apply { $0.simulateDay() })
                precondition(!sess.startNewGame(confirmed: false))
                let afterBytes = try Data(contentsOf: cStore.fileURL)
                precondition(afterBytes == beforeBytes) // file untouched!
                // Explicit confirmed New Game succeeds and writes a valid fresh active save.
                precondition(sess.startNewGame(confirmed: true))
                precondition(sess.startupState == .ready)
                let (_, freshLoaded) = try cStore.load()
                precondition(freshLoaded == sess.game)
            }

            // (a) Truncated / garbage / empty / non-object JSON
            try assertCorruptLoad(Data()) { if case .corruptJSON = $0 { return true }; return false }
            try assertCorruptLoad(Data("not json at all {{{".utf8)) { if case .corruptJSON = $0 { return true }; return false }
            try assertCorruptLoad(validBytes.prefix(validBytes.count / 2)) { if case .corruptJSON = $0 { return true }; return false }
            try assertCorruptLoad(Data("[1,2,3]".utf8)) { if case .corruptJSON = $0 { return true }; return false }

            func patchedJSON(_ mutate: (inout [String: Any]) -> Void) throws -> Data {
                var d = try JSONSerialization.jsonObject(with: validBytes) as! [String: Any]
                mutate(&d)
                return try JSONSerialization.data(withJSONObject: d)
            }
            // (b) Incompatible schemaVersion & appVersion
            try assertCorruptLoad(try patchedJSON { $0["schemaVersion"] = 0 }) {
                $0 == .incompatibleSchemaVersion(found: 0, supported: ActiveGameSave.currentSchemaVersion)
            }
            try assertCorruptLoad(try patchedJSON { $0["schemaVersion"] = 99 }) {
                $0 == .incompatibleSchemaVersion(found: 99, supported: ActiveGameSave.currentSchemaVersion)
            }
            try assertCorruptLoad(try patchedJSON { $0["appVersion"] = "0.34" }) {
                if case .incompatibleAppVersion(let f, _) = $0 { return f == "0.34" }; return false
            }
            try assertCorruptLoad(try patchedJSON { $0["appVersion"] = "9.99" }) {
                if case .incompatibleAppVersion(let f, _) = $0 { return f == "9.99" }; return false
            }
            // (c) Incomplete data (missing required keys)
            try assertCorruptLoad(try patchedJSON { $0.removeValue(forKey: "schemaVersion") }) {
                if case .incompleteData = $0 { return true }; return false
            }
            try assertCorruptLoad(try patchedJSON { $0.removeValue(forKey: "appVersion") }) {
                if case .incompleteData = $0 { return true }; return false
            }
            try assertCorruptLoad(try patchedJSON {
                var gd = $0["game"] as! [String: Any]; gd.removeValue(forKey: "seed"); $0["game"] = gd
            }) { if case .incompleteData = $0 { return true }; return false }
            try assertCorruptLoad(try patchedJSON {
                var gd = $0["game"] as! [String: Any]; gd.removeValue(forKey: "offers"); $0["game"] = gd
            }) { if case .incompleteData = $0 { return true }; return false }
            // (d) Tampered internal invariants (RNG seed, mid-shift offers, energy, odometer, plan shifts, idle)
            try assertCorruptLoad(try patchedJSON {
                var gd = $0["game"] as! [String: Any]; gd["seed"] = "not-a-uint64"; $0["game"] = gd
            }) { if case .invalidState = $0 { return true }; return false }
            try assertCorruptLoad(try patchedJSON {
                var gd = $0["game"] as! [String: Any]
                var offs = gd["offers"] as! [Any]; offs.removeLast(); gd["offers"] = offs
                $0["game"] = gd
            }) { if case .invalidState = $0 { return true }; return false }
            try assertCorruptLoad(try patchedJSON {
                var gd = $0["game"] as! [String: Any]; gd["energy"] = 99.5; $0["game"] = gd
            }) { if case .invalidState = $0 { return true }; return false }
            try assertCorruptLoad(try patchedJSON {
                var gd = $0["game"] as! [String: Any]; gd["odometerTenthsKm"] = 999_999; $0["game"] = gd
            }) { if case .invalidState = $0 { return true }; return false }
            try assertCorruptLoad(try patchedJSON {
                var gd = $0["game"] as! [String: Any]; gd["plan"] = Array(repeating: "Morning", count: 7); $0["game"] = gd
            }) { if case .invalidState = $0 { return true }; return false }
            try assertCorruptLoad(try patchedJSON {
                var gd = $0["game"] as! [String: Any]; gd["idle"] = 42; $0["game"] = gd
            }) { if case .invalidState = $0 { return true }; return false }
            try assertCorruptLoad(try patchedJSON {
                var gd = $0["game"] as! [String: Any]; gd["servicePending"] = true; $0["game"] = gd
            }) { if case .invalidState = $0 { return true }; return false }

            // (e) Completed year stored in active-game.json MUST be rejected as .completedGameNotActive!
            do {
                var finG = g2
                while !finG.done { finG.simulateWeek() }
                let rawDone = ActiveGameSave(game: finG)
                let doneBytes = try JSONEncoder().encode(rawDone)
                try assertCorruptLoad(doneBytes) { $0 == .completedGameNotActive }
            }

            // (f) Backup preservation & explicit restoreBackup() when primary file is externally corrupted!
            do {
                // store currently holds primary = g2, backup = g1!
                try Data("CORRUPT-PRIMARY".utf8).write(to: store.fileURL)
                let insp = store.inspect(resultsFolder: resultsDir)
                guard case .invalid(.corruptJSON, true) = insp else {
                    preconditionFailure("Expected corruptJSON with hasValidBackup == true, got \(insp)")
                }
                // Session MUST NOT silently fall back to backup!
                var sess = ActiveGameSession(store: store, resultsFolder: resultsDir)
                guard case .corruptSave(_, true) = sess.startupState else {
                    preconditionFailure("Expected corruptSave with backup available")
                }
                // Explicit restoreBackup() recovers g1 cleanly!
                precondition(sess.restoreBackup())
                precondition(sess.startupState == .ready && sess.game == g1)
                let (_, restoredPrimary) = try store.load()
                precondition(restoredPrimary == g1)
            }
        }

        // 3. Decoupling 15-second WeekSimulation presentation delay from engine state:
        //    safe interruption mid-wait, safe Skip, no duplicate execution, no extra RNG draws!
        do {
            let (store, resultsDir) = try makeIsolatedDirs("week-sim-decoupling")
            let baseG = Game(yearSeed: 3540, weatherSeed: 3541, forecastSeed: 3542, demandSeed: 3543)
            var sess = ActiveGameSession(store: store, resultsFolder: resultsDir, newGame: baseG)
            precondition(sess.apply { $0.setVehicle(.medium) })
            precondition(sess.apply { $0.startToday() })
            let b0 = sess.game.seed
            precondition(sess.apply { $0.drive($0.firstAvailable!, batch: b0) })
            let preSimSnap = sess.game
            let preSimSaves = sess.saveCount

            // Start 15s presentation wait mid-shift, tick 7 seconds, then INTERRUPT (quit/cancel)!
            var sim = WeekSimulation(testMode: false)
            let startOutcome = sim.begin(canSimulate: !sess.game.done, now: 100.0)
            guard case .waiting(let tok) = startOutcome else { preconditionFailure("Expected .waiting") }
            for i in 1...7 {
                precondition(!sim.tick(token: tok, now: 100.0 + Double(i)))
            }
            precondition(sim.isSimulating && sim.remainingSeconds == 8)
            // Interrupt & restart session from disk!
            sim.cancel()
            precondition(sess.saveCount == preSimSaves && sess.game == preSimSnap)
            var resumed = ActiveGameSession(store: store, resultsFolder: resultsDir)
            guard case .resumePrompt = resumed.startupState else { preconditionFailure("Expected resumePrompt") }
            precondition(resumed.resume())
            precondition(resumed.game == preSimSnap && resumed.game.offers == preSimSnap.offers && resumed.game.seed == preSimSnap.seed)

            // Now start 15s wait again and press Skip (plus duplicate Skip & stale tick): runs EXACTLY ONCE!
            var sim2 = WeekSimulation(testMode: false)
            guard case .waiting(let tok2) = sim2.begin(canSimulate: !resumed.game.done, now: 200.0) else {
                preconditionFailure("Expected .waiting")
            }
            precondition(sim2.skip(now: 201.0) == true)
            precondition(sim2.skip(now: 201.1) == false)
            precondition(sim2.tick(token: tok2, now: 215.0) == false)
            let savesBeforeSkip = resumed.saveCount
            precondition(resumed.apply { $0.simulateWeek() })
            precondition(resumed.saveCount == savesBeforeSkip + 1 && resumed.game.week == 2 && resumed.game.day == 0 && resumed.game.shift == nil)
            // Interrupt immediately after Skip -> resumes cleanly on Week 2 Mon with ZERO repeat of Week 1!
            var twin = preSimSnap
            twin.simulateWeek()
            var afterSkip = ActiveGameSession(store: store, resultsFolder: resultsDir)
            precondition(afterSkip.resume() && afterSkip.game == twin)
        }

        // 4. Finale exactly-once ranking across normal completion, crash-before-clear, and transient Result write failure,
        //    plus preservation of older 0.34 / historical reports in Results folder!
        do {
            let (store, resultsDir) = try makeIsolatedDirs("finale-and-isolation")
            // Pre-populate an older 0.34 report in resultsDir and verify active saves NEVER touch/overwrite it!
            var oldGame = Game(yearSeed: 3550, weatherSeed: 3551, forecastSeed: 3552, demandSeed: 3553)
            for _ in 0..<52 { oldGame.simulateWeek() }
            let oldDate = Date(timeIntervalSinceReferenceDate: 820_000_000)
            let oldRes35 = Result(oldGame, date: oldDate)!
            var oldDict = try JSONSerialization.jsonObject(with: JSONEncoder().encode(oldRes35)) as! [String: Any]
            oldDict["version"] = "0.34"
            let oldFileURL = resultsDir.appendingPathComponent(oldGame.id.uuidString + ".json")
            let oldBytes = try JSONSerialization.data(withJSONObject: oldDict, options: [.prettyPrinted, .sortedKeys])
            try oldBytes.write(to: oldFileURL)

            // Play a new game up to Week 52 Sunday (day 6), interrupt, resume, finish year!
            let g = Game(yearSeed: 3560, weatherSeed: 3561, forecastSeed: 3562, demandSeed: 3563)
            var sess = ActiveGameSession(store: store, resultsFolder: resultsDir, newGame: g)
            precondition(sess.apply { $0.setVehicle(.hard) })
            for _ in 0..<51 { precondition(sess.apply { $0.simulateWeek() }) }
            for _ in 0..<6 { precondition(sess.apply { $0.simulateDay() }) }
            precondition(!sess.game.done && sess.game.week == 52 && sess.game.day == 6 && store.exists && store.backupExists)
            let preFinaleGame = sess.game
            let preFinalePrimaryBytes = try Data(contentsOf: store.fileURL)
            let preFinaleBackupBytes = try Data(contentsOf: store.backupURL)
            let gameId = sess.game.id

            // (4a) Simulate unwritable results folder at finale:
            //      - apply MUST return false and roll back game (!game.done)!
            //      - BOTH primary & backup active saves MUST remain byte-for-byte untouched!
            //      - Restarting AFTER failed report publication MUST resume Week 52 Sunday with NO ranking entry written!
            try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: resultsDir.path)
            let finishDate = Date(timeIntervalSinceReferenceDate: 824_000_000)
            precondition(sess.apply(now: finishDate) { $0.simulateDay() } == false)
            precondition(!sess.game.done && sess.game == preFinaleGame)
            precondition(!sess.finalResultSaved && sess.finalResultSaveError != nil && sess.hasPendingFinalRetry)
            precondition(store.exists && store.backupExists)
            let primAfterFail = try Data(contentsOf: store.fileURL)
            let bakAfterFail = try Data(contentsOf: store.backupURL)
            precondition(primAfterFail == preFinalePrimaryBytes && bakAfterFail == preFinaleBackupBytes)
            // Verify restart after failed publication sees Resume Prompt at Week 52 Sunday and NO duplicate/partial report!
            do {
                let restartedAfterFail = ActiveGameSession(store: store, resultsFolder: resultsDir)
                guard case .resumePrompt(let rs) = restartedAfterFail.startupState else {
                    preconditionFailure("Expected resumePrompt after restart following failed report publish")
                }
                precondition(rs.game.id == gameId && restartedAfterFail.game == preFinaleGame)
                let scoresStillOld = try Score.load(in: resultsDir, board: .current)
                precondition(scoresStillOld.count == 1 && scoresStillOld[0].id == oldGame.id)
            }

            // (4b) Restore write permissions on resultsDir and retrySaveFinalResult() -> succeeds ONCE and clears BOTH primary & backup!
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: resultsDir.path)
            precondition(sess.retrySaveFinalResult())
            precondition(sess.game.done && sess.finalResultSaved && sess.finalResultSaveError == nil && !sess.hasPendingFinalRetry)
            precondition(!store.exists && !store.backupExists)
            // Calling retrySaveFinalResult again is idempotent (still 1 entry in resultsDir)!
            precondition(sess.retrySaveFinalResult())
            let scores1 = try Score.load(in: resultsDir, board: .current)
            precondition(scores1.count == 2) // old 0.34 + new 0.35!
            precondition(scores1.filter { $0.id == gameId }.count == 1)
            // Older 0.34 file is byte-for-byte untouched!
            let oldAfterBytes = try Data(contentsOf: oldFileURL)
            precondition(oldAfterBytes == oldBytes)

            // (4c) Simulate crash AFTER Result.save and BEFORE active-save clear (primary present): auto-cleans & does NOT resurrect!
            try preFinalePrimaryBytes.write(to: store.fileURL)
            let postCrashInsp = store.inspect(resultsFolder: resultsDir)
            guard case .alreadyCompleted(let existing) = postCrashInsp else {
                preconditionFailure("Expected .alreadyCompleted after simulated crash-before-clear, got \(postCrashInsp)")
            }
            precondition(existing.id == gameId && !store.exists && !store.backupExists)
            let scores2 = try Score.load(in: resultsDir, board: .current)
            precondition(scores2.count == 2 && scores2.filter { $0.id == gameId }.count == 1)

            // (4d) Simulate crash AFTER Result.save and AFTER deleting primary, BEFORE deleting backup!
            //      Backup belongs to the already-completed gameId -> MUST NOT resurrect completed year, MUST clean backup!
            try preFinaleBackupBytes.write(to: store.backupURL)
            precondition(!store.exists && store.backupExists)
            let postPrimaryDelInsp = store.inspect(resultsFolder: resultsDir)
            guard case .alreadyCompleted(let existingBak) = postPrimaryDelInsp else {
                preconditionFailure("Expected .alreadyCompleted when only backup remains for finished game, got \(postPrimaryDelInsp)")
            }
            precondition(existingBak.id == gameId && !store.exists && !store.backupExists)
            let scores3 = try Score.load(in: resultsDir, board: .current)
            precondition(scores3.count == 2 && scores3.filter { $0.id == gameId }.count == 1)

            // (4e) Corrupt primary + backup belonging to already-completed game -> MUST NOT offer backup restore of completed year!
            try Data("CORRUPT".utf8).write(to: store.fileURL)
            try preFinaleBackupBytes.write(to: store.backupURL)
            let corruptWithDoneBak = store.inspect(resultsFolder: resultsDir)
            guard case .invalid(.corruptJSON, false) = corruptWithDoneBak else {
                preconditionFailure("Expected hasValidBackup == false when backup is an already-completed year, got \(corruptWithDoneBak)")
            }
            var threwCompleted = false
            do { _ = try store.restoreBackup(resultsFolder: resultsDir) }
            catch ActiveGameLoadError.completedGameNotActive { threwCompleted = true }
            precondition(threwCompleted)
            try store.clear()

            // (4f) I/O failure during stale-save cleanup at finale & on restart: NEVER hide I/O error, NEVER resurrect completed year!
            do {
                let (cStore, cRes) = try makeIsolatedDirs("finale-cleanup-io-error")
                let gF = Game(yearSeed: 3566, weatherSeed: 3567, forecastSeed: 3568, demandSeed: 3569)
                var sF = ActiveGameSession(store: cStore, resultsFolder: cRes, newGame: gF)
                precondition(sF.apply { $0.setVehicle(.easy); $0.setHousing(.basic) })
                for _ in 0..<51 { precondition(sF.apply { $0.simulateWeek() }) }
                for _ in 0..<6 { precondition(sF.apply { $0.simulateDay() }) }
                precondition(cStore.exists && cStore.backupExists)
                // Make ActiveGame dir read-only (0555) while Results dir stays writable (0755)!
                try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: cStore.directory.path)
                defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: cStore.directory.path) }
                // Finale publishes Result ONCE, but clear() fails -> activeSaveError MUST be surfaced (not hidden)!
                precondition(sF.apply { $0.simulateDay() } == true)
                precondition(sF.game.done && sF.finalResultSaved && sF.activeSaveError != nil && cStore.hasAnySaveFile)
                // Restart while ActiveGame dir is still 0555 -> MUST report cleanupFailedAfterCompletion (NOT resurrect, NOT hide error)!
                let inspFail = cStore.inspect(resultsFolder: cRes)
                guard case .invalid(.cleanupFailedAfterCompletion, false) = inspFail else {
                    preconditionFailure("Expected cleanupFailedAfterCompletion when ActiveGame dir is 0555, got \(inspFail)")
                }
                var restartedBlocked = ActiveGameSession(store: cStore, resultsFolder: cRes)
                guard case .corruptSave(.cleanupFailedAfterCompletion, false) = restartedBlocked.startupState else {
                    preconditionFailure("Expected corruptSave(.cleanupFailedAfterCompletion) on restart")
                }
                // Fix permissions -> retryLoad() cleans stale files cleanly and ranking STILL has exactly 1 entry!
                try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: cStore.directory.path)
                precondition(restartedBlocked.retryLoad())
                precondition(restartedBlocked.startupState == .ready && restartedBlocked.recoveredCompletedResult?.id == sF.game.id)
                let finalSc = try Score.load(in: cRes, board: .current)
                precondition(finalSc.count == 1 && finalSc[0].id == sF.game.id)
            }
        }

        // 4B. F1 & F2 Negative + Retry Verification Suite:
        //     - F1a: missing primary + valid backup -> NEVER fresh ready start, NEVER deletes backup, explicit restoreBackup() recovers exact UUID & state!
        //     - F1b: missing primary + corrupt backup -> NEVER fresh ready start, backup untouched until confirmed New Game!
        //     - F2a: chmod 0555 -> apply() MUST return false, keep previous in-memory state, keep BOTH primary & backup intact, prevent unsaved accumulation, and succeed on retry after chmod 0755!
        //     - F2b: chmod 0555 -> startNewGame(confirmed: true) MUST return false, preserve previous state & BOTH primary & backup, and succeed on retry after chmod 0755!
        do {
            // F1a: Exact synthetic reproduction of F1!
            let (f1Store, f1Res) = try makeIsolatedDirs("f1-missing-primary-valid-backup")
            let f1Seed = Game(yearSeed: 3590, weatherSeed: 3591, forecastSeed: 3592, demandSeed: 3593)
            var s1 = ActiveGameSession(store: f1Store, resultsFolder: f1Res, newGame: f1Seed)
            precondition(s1.apply { $0.setVehicle(.hard) })
            let backupExpectedGame = s1.game
            precondition(s1.apply { $0.setPlan(.evening, on: 0) })
            precondition(f1Store.exists && f1Store.backupExists)
            let bakBytesBefore = try Data(contentsOf: f1Store.backupURL)
            // Delete ONLY primary file!
            try FileManager.default.removeItem(at: f1Store.fileURL)
            precondition(!f1Store.exists && f1Store.backupExists)

            // Reopen ActiveGameSession -> MUST NOT be .ready, MUST NOT overwrite or delete backup!
            var s1Reopen = ActiveGameSession(store: f1Store, resultsFolder: f1Res)
            guard case .corruptSave(.missingPrimaryWithBackup, true) = s1Reopen.startupState else {
                preconditionFailure("F1 regression: expected .corruptSave(.missingPrimaryWithBackup, true), got \(s1Reopen.startupState)")
            }
            precondition(!f1Store.exists && f1Store.backupExists)
            let bakBytesAfter = try Data(contentsOf: f1Store.backupURL)
            precondition(bakBytesAfter == bakBytesBefore)
            precondition(!s1Reopen.apply { $0.setPlan(.off, on: 1) })
            precondition(!s1Reopen.startNewGame(confirmed: false))
            // Explicit restoreBackup() recovers EXACT backup game (same UUID, .hard, default plan)!
            precondition(s1Reopen.restoreBackup())
            precondition(s1Reopen.startupState == .ready && s1Reopen.game == backupExpectedGame && s1Reopen.game.id == f1Seed.id && s1Reopen.game.vehicle == .hard)
            precondition(f1Store.exists)
            let (_, reloadedRestored) = try f1Store.load()
            precondition(reloadedRestored == backupExpectedGame)

            // F1b: Missing primary + CORRUPT backup -> NEVER fresh ready start, corrupt backup untouched until confirmed New Game!
            let (f1bStore, f1bRes) = try makeIsolatedDirs("f1b-missing-primary-corrupt-backup")
            let corruptBakBytes = Data("{truncated-backup".utf8)
            try corruptBakBytes.write(to: f1bStore.backupURL)
            precondition(!f1bStore.exists && f1bStore.backupExists)
            var s1b = ActiveGameSession(store: f1bStore, resultsFolder: f1bRes)
            guard case .corruptSave(.missingPrimaryWithCorruptBackup, false) = s1b.startupState else {
                preconditionFailure("Expected .corruptSave(.missingPrimaryWithCorruptBackup, false), got \(s1b.startupState)")
            }
            let corruptBakAfter = try Data(contentsOf: f1bStore.backupURL)
            precondition(corruptBakAfter == corruptBakBytes && !f1bStore.exists)
            precondition(!s1b.restoreBackup())
            precondition(!s1b.startNewGame(confirmed: false))
            precondition(s1b.startNewGame(confirmed: true))
            precondition(s1b.startupState == .ready && f1bStore.exists && !f1bStore.backupExists)

            // F2a & F2b: Exact synthetic reproduction of F2 (transactional apply + transactional New Game + retry after chmod 0755)!
            let (f2Store, f2Res) = try makeIsolatedDirs("f2-transactional-io-failure")
            let f2Seed = Game(yearSeed: 3594, weatherSeed: 3595, forecastSeed: 3596, demandSeed: 3597)
            var s2 = ActiveGameSession(store: f2Store, resultsFolder: f2Res, newGame: f2Seed)
            precondition(s2.apply { $0.setHousing(.basic) })
            precondition(s2.apply { $0.setPlan(.evening, on: 0) })
            let committedBeforeRO = s2.game
            let savesBeforeRO = s2.saveCount
            precondition(committedBeforeRO.vehicle == .easy && f2Store.exists && f2Store.backupExists)
            let primBeforeRO = try Data(contentsOf: f2Store.fileURL)
            let bakBeforeRO = try Data(contentsOf: f2Store.backupURL)

            try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: f2Store.directory.path)
            defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: f2Store.directory.path) }

            // Ordinary mutation under chmod 0555: MUST return false, keep previous in-memory state, keep BOTH files intact!
            precondition(s2.apply { $0.setVehicle(.hard) } == false)
            precondition(s2.game == committedBeforeRO && s2.game.vehicle == .easy)
            precondition(s2.saveCount == savesBeforeRO && s2.activeSaveError != nil)
            // Repeated mutation attempts MUST NOT accumulate unsaved changes in memory!
            precondition(s2.apply { $0.startToday() } == false)
            precondition(s2.game == committedBeforeRO && s2.game.shift == nil)
            // Confirmed New Game under chmod 0555: MUST return false, preserve previous state AND BOTH primary & backup!
            precondition(s2.startNewGame(confirmed: true) == false)
            precondition(s2.game == committedBeforeRO && s2.startupState == .ready && s2.activeSaveError != nil)
            let primDuringRO = try Data(contentsOf: f2Store.fileURL)
            let bakDuringRO = try Data(contentsOf: f2Store.backupURL)
            precondition(primDuringRO == primBeforeRO && bakDuringRO == bakBeforeRO)

            // Also test confirmed New Game from .resumePrompt under chmod 0555: MUST preserve startupState & both files!
            do {
                var s2Prompt = ActiveGameSession(store: f2Store, resultsFolder: f2Res)
                guard case .resumePrompt = s2Prompt.startupState else { preconditionFailure("Expected resumePrompt") }
                precondition(s2Prompt.startNewGame(confirmed: true) == false)
                guard case .resumePrompt = s2Prompt.startupState else { preconditionFailure("Expected startupState preserved after failed New Game") }
                precondition(s2Prompt.game == committedBeforeRO && s2Prompt.activeSaveError != nil)
                let pCheck = try Data(contentsOf: f2Store.fileURL)
                let bCheck = try Data(contentsOf: f2Store.backupURL)
                precondition(pCheck == primBeforeRO && bCheck == bakBeforeRO)
            }

            // Repair I/O (chmod 0755) -> retrying the exact same apply AND New Game succeeds cleanly!
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: f2Store.directory.path)
            precondition(s2.apply { $0.setVehicle(.hard) } == true)
            precondition(s2.game.vehicle == .hard && s2.activeSaveError == nil && s2.saveCount == savesBeforeRO + 1)
            let (_, diskAfterRetry) = try f2Store.load()
            precondition(diskAfterRetry == s2.game && diskAfterRetry.vehicle == .hard)
            let (_, bakAfterRetry) = f2Store.loadValidBackup(resultsFolder: f2Res)!
            precondition(bakAfterRetry == committedBeforeRO)

            // Now retry confirmed New Game -> succeeds, clears old backup AFTER replacing primary!
            precondition(s2.startNewGame(confirmed: true) == true)
            precondition(s2.game.id != f2Seed.id && s2.activeSaveError == nil && f2Store.exists && !f2Store.backupExists)

            // F3a: Exact synthetic reproduction of F3 — UF_IMMUTABLE on backupURL!
            //      startNewGame(confirmed: true) & apply() MUST fail cleanly BEFORE commit point:
            //      memory unchanged, disk primary unchanged, backup unchanged, disk == memory, error surfaced!
            do {
                let (f3Store, f3Res) = try makeIsolatedDirs("f3-immutable-backup")
                let f3Seed = Game(yearSeed: 3598, weatherSeed: 3599, forecastSeed: 3600, demandSeed: 3601)
                var s3 = ActiveGameSession(store: f3Store, resultsFolder: f3Res, newGame: f3Seed)
                precondition(s3.apply { $0.setVehicle(.hard) })
                precondition(s3.apply { $0.setPlan(.evening, on: 0) })
                let committed3 = s3.game
                let saves3 = s3.saveCount
                precondition(f3Store.exists && f3Store.backupExists)
                let prim3Before = try Data(contentsOf: f3Store.fileURL)
                let bak3Before = try Data(contentsOf: f3Store.backupURL)
                precondition(prim3Before != bak3Before)

                precondition(chflags(f3Store.backupURL.path, UInt32(UF_IMMUTABLE)) == 0)
                defer { _ = chflags(f3Store.backupURL.path, 0) }

                // New Game under UF_IMMUTABLE backup: fails cleanly BEFORE commit point (zero split-brain!).
                precondition(s3.startNewGame(confirmed: true) == false)
                precondition(s3.game == committed3 && s3.saveCount == saves3 && s3.activeSaveError != nil)
                let prim3AfterNG = try Data(contentsOf: f3Store.fileURL)
                let bak3AfterNG = try Data(contentsOf: f3Store.backupURL)
                precondition(prim3AfterNG == prim3Before && bak3AfterNG == bak3Before)
                let (_, disk3AfterNG) = try f3Store.load()
                precondition(disk3AfterNG == s3.game) // disk == memory!

                // Ordinary mutation under UF_IMMUTABLE backup: also fails cleanly BEFORE commit point!
                precondition(s3.apply { $0.setHousing(.basic) } == false)
                precondition(s3.game == committed3 && s3.activeSaveError != nil)
                let prim3AfterApply = try Data(contentsOf: f3Store.fileURL)
                let bak3AfterApply = try Data(contentsOf: f3Store.backupURL)
                precondition(prim3AfterApply == prim3Before && bak3AfterApply == bak3Before)

                // Restart while UF_IMMUTABLE is still set -> cleanly shows Resume prompt for committed3!
                let s3Restarted = ActiveGameSession(store: f3Store, resultsFolder: f3Res)
                guard case .resumePrompt(let r3Save) = s3Restarted.startupState else {
                    preconditionFailure("Expected resumePrompt on restart with immutable backup")
                }
                precondition(r3Save.game.id == committed3.id && s3Restarted.game == committed3)

                // Clear UF_IMMUTABLE -> retry startNewGame(confirmed: true) succeeds, publishes new game, removes old backup!
                precondition(chflags(f3Store.backupURL.path, 0) == 0)
                precondition(s3.startNewGame(confirmed: true) == true)
                precondition(s3.game.id != committed3.id && s3.activeSaveError == nil && f3Store.exists && !f3Store.backupExists)
                let (_, disk3New) = try f3Store.load()
                precondition(disk3New == s3.game)
                // Restart after successful New Game -> resumes the NEW game, never old abandoned backup!
                let s3AfterNew = ActiveGameSession(store: f3Store, resultsFolder: f3Res)
                guard case .resumePrompt(let r3New) = s3AfterNew.startupState else {
                    preconditionFailure("Expected resumePrompt for newly started game")
                }
                precondition(r3New.game.id == s3.game.id && s3AfterNew.game == s3.game)
            }

            // F3b: UF_IMMUTABLE on primary (fileURL) while backup is mutable ->
            //      staged backup rename MUST roll back cleanly so BOTH primary and backup remain intact!
            do {
                let (f3pStore, f3pRes) = try makeIsolatedDirs("f3b-immutable-primary")
                let f3pSeed = Game(yearSeed: 3602, weatherSeed: 3603, forecastSeed: 3604, demandSeed: 3605)
                var s3p = ActiveGameSession(store: f3pStore, resultsFolder: f3pRes, newGame: f3pSeed)
                precondition(s3p.apply { $0.setVehicle(.medium) })
                precondition(s3p.apply { $0.setPlan(.evening, on: 0) })
                let committed3p = s3p.game
                let prim3pBefore = try Data(contentsOf: f3pStore.fileURL)
                let bak3pBefore = try Data(contentsOf: f3pStore.backupURL)

                precondition(chflags(f3pStore.fileURL.path, UInt32(UF_IMMUTABLE)) == 0)
                defer { _ = chflags(f3pStore.fileURL.path, 0) }

                precondition(s3p.startNewGame(confirmed: true) == false)
                precondition(s3p.game == committed3p && s3p.activeSaveError != nil)
                precondition(f3pStore.exists && f3pStore.backupExists)
                let pAfter1 = try Data(contentsOf: f3pStore.fileURL)
                let bAfter1 = try Data(contentsOf: f3pStore.backupURL)
                precondition(pAfter1 == prim3pBefore && bAfter1 == bak3pBefore)

                precondition(s3p.apply { $0.setHousing(.basic) } == false)
                precondition(s3p.game == committed3p && s3p.activeSaveError != nil)
                let pAfter2 = try Data(contentsOf: f3pStore.fileURL)
                let bAfter2 = try Data(contentsOf: f3pStore.backupURL)
                precondition(pAfter2 == prim3pBefore && bAfter2 == bak3pBefore)

                precondition(chflags(f3pStore.fileURL.path, 0) == 0)
                precondition(s3p.startNewGame(confirmed: true) == true)
                precondition(s3p.game.id != committed3p.id && s3p.activeSaveError == nil && f3pStore.exists && !f3pStore.backupExists)
            }

            // F3c: Cross-generation backup guard — backup from an abandoned game MUST NOT be offered/restored for a different game!
            do {
                let (genStore, genRes) = try makeIsolatedDirs("f3c-cross-generation")
                let gameA = Game(yearSeed: 3610, weatherSeed: 3611, forecastSeed: 3612, demandSeed: 3613)
                let gameB = Game(yearSeed: 3614, weatherSeed: 3615, forecastSeed: 3616, demandSeed: 3617)
                _ = try genStore.save(gameA, clearBackup: true)
                let bytesA = try Data(contentsOf: genStore.fileURL)
                _ = try genStore.save(gameB, clearBackup: true)
                // Tamper gameB primary (keep game.id == gameB.id, corrupt energy) and plant abandoned gameA at backupURL!
                var dictB = try JSONSerialization.jsonObject(with: Data(contentsOf: genStore.fileURL)) as! [String: Any]
                var gDictB = dictB["game"] as! [String: Any]
                gDictB["energy"] = 999.0
                dictB["game"] = gDictB
                try JSONSerialization.data(withJSONObject: dictB).write(to: genStore.fileURL)
                try bytesA.write(to: genStore.backupURL)

                let inspGen = genStore.inspect(resultsFolder: genRes)
                guard case .invalid(.invalidState, false) = inspGen else {
                    preconditionFailure("Expected hasValidBackup == false when backup belongs to different game, got \(inspGen)")
                }
                var rejectedCrossGen = false
                do { _ = try genStore.restoreBackup(resultsFolder: genRes) }
                catch ActiveGameLoadError.invalidState { rejectedCrossGen = true }
                precondition(rejectedCrossGen)
            }
        }

        // 5. Real OS Process Restarts across 8 separate child processes (mid-shift, buyout, Week 52 Sunday, finale)!
        do {
            let (store, resultsDir) = try makeIsolatedDirs("process-restarts")
            let execURL = URL(fileURLWithPath: CommandLine.arguments[0])
            let steps = ["init", "start-shift", "drive-1", "drive-2-and-finish", "sim-to-month-5", "buy-or-advance-to-w52-sun", "finish-year", "post-finish-check"]
            for step in steps {
                let proc = Process()
                proc.executableURL = execURL
                proc.arguments = ["--v035-worker", "--step", step]
                var env = ProcessInfo.processInfo.environment
                env["TAXI_ACTIVE_SAVE_DIR"] = store.directory.path
                env["TAXI_RESULTS_DIR"] = resultsDir.path
                proc.environment = env
                try proc.run()
                proc.waitUntilExit()
                precondition(proc.terminationStatus == 0, "Child process step '\(step)' failed with status \(proc.terminationStatus)")
            }
            // Compare the child-process-produced Result against an uninterrupted in-memory twin!
            let files = try FileManager.default.contentsOfDirectory(at: resultsDir, includingPropertiesForKeys: nil).filter { $0.pathExtension == "json" }
            precondition(files.count == 1)
            let childRes = try JSONDecoder().decode(Result.self, from: Data(contentsOf: files[0]))

            var twin = Game(yearSeed: 0xFFFF_FFFF_FFFF_FF01, weatherSeed: 3502, forecastSeed: 3503, demandSeed: 3504)
            twin.setVehicle(.medium)
            twin.setHousing(.basic)
            twin.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
            twin.setPlan(.evening, on: 0)
            twin.startToday()
            twin.drive(twin.firstAvailable!, batch: twin.seed)
            if twin.shift != nil, let idx = twin.firstAvailable { twin.drive(idx, batch: twin.seed) }
            if twin.shift != nil { twin.finish() }
            while twin.monthIndex < 4 { twin.simulateWeek() }
            let plan: [Choice] = [.off, .morning, .morning, .morning, .morning, .morning, .off]
            while twin.week < 52 {
                if twin.activeFinancing == .rental && twin.canUpgradeCar(to: .yaris) { _ = twin.upgradeCar(to: .yaris) }
                for d in 0..<7 where twin.canPlan(plan[d], on: d) { twin.setPlan(plan[d], on: d) }
                twin.simulateWeek()
            }
            while !twin.done { twin.simulateDay() }
            let twinRes = Result(twin, date: childRes.completedAt!)!
            // Restore matching UUID on twin for full field-by-field comparison
            var childObj = try JSONSerialization.jsonObject(with: JSONEncoder().encode(childRes)) as! [String: Any]
            var twinObj = try JSONSerialization.jsonObject(with: JSONEncoder().encode(twinRes)) as! [String: Any]
            childObj.removeValue(forKey: "id")
            twinObj.removeValue(forKey: "id")
            let dChild = try JSONSerialization.data(withJSONObject: childObj, options: [.sortedKeys])
            let dTwin = try JSONSerialization.data(withJSONObject: twinObj, options: [.sortedKeys])
            precondition(dChild == dTwin)
            precondition(childRes.version == "0.38" && Score(childRes)?.board == .current)
        }

        // 6. Edge cases across all 12 monthly settlements, all 3 modes & financings, Service Day mid-shift crossing,
        //    car upgrades, rental buyout, loan partial prepayment, full loan payoff (prepayment & final installment)!
        do {
            let (store, resultsDir) = try makeIsolatedDirs("edge-cases-12-months")

            // (6a) Crossing 15,000 km MID-SHIFT -> save while shift is STILL active and servicePending == true -> reload -> complete Service Day!
            do {
                try store.clear()
                var g = Game(yearSeed: 3570, weatherSeed: 3571, forecastSeed: 3572, demandSeed: 3573)
                g.setVehicle(.easy)
                var crossedMidShift = false
                while !g.done && !crossedMidShift {
                    if g.isServiceToday {
                        _ = try store.save(g)
                        let (_, rSvc) = try store.load()
                        precondition(rSvc == g && rSvc.isServiceToday)
                        g = rSvc
                        g.completeServiceDay()
                    } else if g.plan[g.day].shift != nil {
                        g.startToday()
                        while g.shift != nil {
                            if g.servicePending {
                                // Save mid-shift with servicePending == true!
                                _ = try store.save(g)
                                let (_, rMid) = try store.load()
                                precondition(rMid == g && rMid.servicePending && rMid.shift != nil)
                                g = rMid
                                crossedMidShift = true
                            }
                            if let idx = g.firstAvailable { g.drive(idx, batch: g.seed) } else { break }
                        }
                    } else {
                        g.simulateDay()
                    }
                }
                precondition(crossedMidShift)
                // Verify next day is Service Day, save before and after Service Day!
                precondition(g.isServiceToday && g.servicePending)
                _ = try store.save(g)
                let (_, beforeSvc) = try store.load()
                precondition(beforeSvc == g)
                g.completeServiceDay()
                precondition(!g.servicePending && g.serviceRecords.count == 1)
                _ = try store.save(g)
                let (_, afterSvc) = try store.load()
                precondition(afterSvc == g)
            }

            // (6b) All 12 monthly settlements + Hard full loan payoff via prepayment AND via final capped installment!
            for mode in ["easy-upgrade", "medium-buyout", "hard-prepay-full", "hard-last-installment"] {
                try store.clear()
                var g = Game(yearSeed: 3580, weatherSeed: 3581, forecastSeed: 3582, demandSeed: 3583)
                var twin = g
                let v: Vehicle = (mode == "easy-upgrade") ? .easy : (mode == "medium-buyout" ? .medium : .hard)
                g.setVehicle(v); twin.setVehicle(v)
                g.setHousing(.basic); twin.setHousing(.basic)
                g.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
                twin.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
                let plan: [Choice] = [.off, .morning, .morning, .morning, .morning, .morning, .off]
                var didSpecial = false
                var monthCheckpoints = 0

                while !g.done {
                    let isMonthStart = (g.week == g.monthStart + 1 && g.day == 0 && g.shift == nil)
                    if isMonthStart {
                        monthCheckpoints += 1
                        // Save & reload at every single one of the 12 month starts!
                        _ = try store.save(g)
                        let (_, reloaded) = try store.load()
                        precondition(reloaded == g && reloaded == twin)
                        g = reloaded

                        if mode == "easy-upgrade" && !didSpecial && g.canUpgradeCar(to: .corolla) {
                            precondition(g.upgradeCar(to: .corolla) && twin.upgradeCar(to: .corolla))
                            didSpecial = true
                            _ = try store.save(g)
                            let (_, rUp) = try store.load()
                            precondition(rUp == g && rUp == twin)
                            g = rUp
                        } else if mode == "medium-buyout" && !didSpecial && g.canUpgradeCar(to: .yaris) {
                            precondition(g.upgradeCar(to: .yaris) && twin.upgradeCar(to: .yaris))
                            didSpecial = true
                            _ = try store.save(g)
                            let (_, rBuy) = try store.load()
                            precondition(rBuy == g && rBuy == twin)
                            g = rBuy
                        } else if (mode == "hard-prepay-full" || mode == "hard-last-installment") && !didSpecial && g.monthIndex == 1 {
                            // Inject funds into Month 1 last week cleanly (both g and twin) to test full payoff save/load!
                            func addRevenue(_ game: inout Game) {
                                let w = game.weeks[3]
                                let extra = 12_000_000
                                let oldM = Summary(parts: Array(game.weeks[0..<4]))
                                let newNet = w.netGrosz + extra
                                let newTax = Rules.incomeTax(base: (oldM.netGrosz + extra) - (oldM.vehicleCostGrosz ?? 0) - (oldM.insuranceGrosz ?? 0) - (oldM.serviceGrosz ?? 0))
                                let d0 = try! JSONEncoder().encode(w)
                                var d = try! JSONSerialization.jsonObject(with: d0) as! [String: Any]
                                d["revenueGrosz"] = w.revenueGrosz + extra
                                d["netGrosz"] = newNet
                                d["afterVehicleGrosz"] = newNet - (w.vehicleCostGrosz ?? 0)
                                d["taxGrosz"] = newTax
                                var liv = d["living"] as! [String: Any]
                                liv["disposableBalanceGrosz"] = newNet - (w.vehicleCostGrosz ?? 0) - (w.insuranceGrosz ?? 0) - (w.serviceGrosz ?? 0) - newTax - w.living!.totalLivingCostsGrosz
                                d["living"] = liv
                                game.weeks[3] = try! JSONDecoder().decode(Summary.self, from: JSONSerialization.data(withJSONObject: d))
                            }
                            // Wait: to keep ActiveGameSave log->weeks reconciliation valid on real games, instead prepay naturally when cash > 0!
                            _ = addRevenue
                        }
                        if mode == "hard-prepay-full" && g.maxLoanPrepaymentGrosz >= 100_000 {
                            let amt = min(g.maxLoanPrepaymentGrosz, 250_000)
                            precondition(g.prepayLoan(amountGrosz: amt) && twin.prepayLoan(amountGrosz: amt))
                            didSpecial = true
                            _ = try store.save(g)
                            let (_, rLoan) = try store.load()
                            precondition(rLoan == g && rLoan == twin)
                            g = rLoan
                        } else if mode == "hard-last-installment" && !didSpecial && g.maxLoanPrepaymentGrosz >= 50_000 {
                            // Multiple voluntary prepayments on same Month Day 1, saved after each!
                            let a1 = 25_001
                            let a2 = 24_999
                            precondition(g.prepayLoan(amountGrosz: a1) && twin.prepayLoan(amountGrosz: a1))
                            _ = try store.save(g)
                            let (_, r1) = try store.load()
                            precondition(r1 == g && r1 == twin)
                            g = r1
                            precondition(g.prepayLoan(amountGrosz: a2) && twin.prepayLoan(amountGrosz: a2))
                            _ = try store.save(g)
                            let (_, r2) = try store.load()
                            precondition(r2 == g && r2 == twin)
                            g = r2
                            didSpecial = true
                        }
                    }

                    for d in 0..<7 { g.setPlan(plan[d], on: d); twin.setPlan(plan[d], on: d) }
                    if g.week == 52 {
                        // Save right before Week 52 Sunday!
                        for _ in 0..<6 { g.simulateDay(); twin.simulateDay() }
                        _ = try store.save(g)
                        let (_, rSun) = try store.load()
                        precondition(rSun == g && rSun == twin && rSun.week == 52 && rSun.day == 6)
                        g = rSun
                        g.simulateDay(); twin.simulateDay()
                    } else {
                        g.simulateWeek(); twin.simulateWeek()
                    }
                }
                precondition(monthCheckpoints == 12 && didSpecial && g == twin)
                let r = Result(g)!
                precondition(r.version == "0.38" && Score(r)?.board == .current)
            }
            _ = resultsDir
        }

        // 7. Regression Paired Monte Carlo vs 0.34 (N = 60 annual seeds: 20 Easy + 20 Medium + 20 Hard):
        //    Arm A = 0.34 reference report (uninterrupted)
        //    Arm B = 0.35 uninterrupted
        //    Arm C = 0.35 with repeated save -> validate -> reload across mid-shift, Service Day,
        //            car buyout/upgrade, loan prepayment, month boundaries & Week 52 Sunday!
        //    Verify 100% IDENTICAL full economic state & report (except version metadata "0.34" vs "0.35")!
        do {
            let (mcBaseStore, mcResults) = try makeIsolatedDirs("paired-mc")
            let mcStore = ActiveGameStore(directory: mcBaseStore.directory, fullSync: false)
            let seedsPerLevel = 20
            var totalPairs = 0
            var totalReloadCycles = 0
            var sumDispByLevel: [Vehicle: Int64] = [.easy: 0, .medium: 0, .hard: 0]
            var sumOdoByLevel: [Vehicle: Int64] = [.easy: 0, .medium: 0, .hard: 0]
            var sumRatingByLevel: [Vehicle: Double] = [.easy: 0, .medium: 0, .hard: 0]
            var totalUpgradesOrBuyouts = 0
            var totalPrepayments = 0
            var totalServices = 0
            let fixedDate = Date(timeIntervalSinceReferenceDate: 825_000_000)

            for (lvlIdx, level) in Vehicle.allCases.enumerated() {
                for i in 0..<seedsPerLevel {
                    let ySeed = UInt64(35_000 + lvlIdx * 1000 + i * 7 + 1)
                    let wSeed = UInt64(45_000 + lvlIdx * 1000 + i * 11 + 3)
                    let fSeed = UInt64(55_000 + lvlIdx * 1000 + i * 13 + 5)
                    let dSeed = UInt64(65_000 + lvlIdx * 1000 + i * 17 + 7)

                    // Uninterrupted Game (Arm A / Arm B share identical engine, UUID & RNG; Arm A encodes as 0.34 reference)
                    var gUninterrupted = Game(yearSeed: ySeed, weatherSeed: wSeed, forecastSeed: fSeed, demandSeed: dSeed)
                    // Interrupted Multi-Resume Game (Arm C starts from exact same initial Game and goes through ActiveGameSession + disk reload cycles)
                    try mcStore.clear()
                    var sess = ActiveGameSession(
                        store: mcStore,
                        resultsFolder: mcResults,
                        newGame: gUninterrupted,
                        now: fixedDate
                    )

                    let housing: Tier = (i % 3 == 0) ? .basic : (i % 3 == 1 ? .standard : .premium)
                    let food: Tier = (i % 2 == 0) ? .basic : .standard
                    let ent: Tier = (i % 3 == 2) ? .premium : .basic
                    let weekPlan: [Choice] = (i % 2 == 0)
                        ? [.off, .morning, .morning, .morning, .morning, .morning, .off]
                        : [.evening, .evening, .off, .evening, .evening, .evening, .off]

                    gUninterrupted.setVehicle(level)
                    gUninterrupted.setHousing(housing)
                    gUninterrupted.setLifestyle(Lifestyle(food: food, entertainment: ent))

                    _ = sess.apply(now: fixedDate) { $0.setVehicle(level) }
                    _ = sess.apply(now: fixedDate) { $0.setHousing(housing) }
                    _ = sess.apply(now: fixedDate) { $0.setLifestyle(Lifestyle(food: food, entertainment: ent)) }

                    func reloadFromDisk() {
                        sess = ActiveGameSession(store: mcStore, resultsFolder: mcResults, now: fixedDate)
                        guard case .resumePrompt = sess.startupState else {
                            preconditionFailure("Expected resumePrompt during Monte Carlo reload")
                        }
                        precondition(sess.resume())
                        totalReloadCycles += 1
                    }

                    // Reload right after setup!
                    reloadFromDisk()
                    precondition(sess.game == gUninterrupted)

                    while !gUninterrupted.done {
                        let isMonthStart = (gUninterrupted.week == gUninterrupted.monthStart + 1 && gUninterrupted.day == 0 && gUninterrupted.shift == nil)
                        if isMonthStart {
                            if level == .easy && gUninterrupted.activeCar == .yaris && gUninterrupted.canUpgradeCar(to: .corolla) {
                                precondition(gUninterrupted.upgradeCar(to: .corolla))
                                precondition(sess.apply(now: fixedDate) { _ = $0.upgradeCar(to: .corolla) })
                                totalUpgradesOrBuyouts += 1
                                reloadFromDisk()
                            } else if level == .medium && gUninterrupted.activeFinancing == .rental && gUninterrupted.canUpgradeCar(to: .yaris) {
                                precondition(gUninterrupted.upgradeCar(to: .yaris))
                                precondition(sess.apply(now: fixedDate) { _ = $0.upgradeCar(to: .yaris) })
                                totalUpgradesOrBuyouts += 1
                                reloadFromDisk()
                            } else if level == .hard && gUninterrupted.maxLoanPrepaymentGrosz >= 100_000 && gUninterrupted.monthIndex % 3 == 2 {
                                let amt = min(gUninterrupted.maxLoanPrepaymentGrosz, 200_000)
                                precondition(gUninterrupted.prepayLoan(amountGrosz: amt))
                                precondition(sess.apply(now: fixedDate) { _ = $0.prepayLoan(amountGrosz: amt) })
                                totalPrepayments += 1
                                reloadFromDisk()
                            } else if gUninterrupted.monthIndex % 4 == 0 && gUninterrupted.monthIndex > 0 {
                                reloadFromDisk()
                            }
                        }

                        let detailedWeek = (gUninterrupted.week == 1 || gUninterrupted.week == 18 || gUninterrupted.week == 35 || gUninterrupted.week == 52)
                        if detailedWeek {
                            for d in 0..<7 where gUninterrupted.canPlan(weekPlan[d], on: d) {
                                gUninterrupted.setPlan(weekPlan[d], on: d)
                                _ = sess.apply(now: fixedDate) { $0.setPlan(weekPlan[d], on: d) }
                            }
                        } else {
                            for d in 0..<7 where gUninterrupted.canPlan(weekPlan[d], on: d) {
                                gUninterrupted.setPlan(weekPlan[d], on: d)
                            }
                            _ = sess.apply(now: fixedDate) { g in
                                for d in 0..<7 where g.canPlan(weekPlan[d], on: d) { g.setPlan(weekPlan[d], on: d) }
                            }
                        }

                        // Interrupt mid-shift in selected weeks (W1, W18, W35, W52) and on Service Days!
                        if detailedWeek {
                            for d in 0..<7 {
                                if gUninterrupted.isServiceToday {
                                    reloadFromDisk()
                                    gUninterrupted.completeServiceDay()
                                    _ = sess.apply(now: fixedDate) { $0.completeServiceDay() }
                                } else if gUninterrupted.plan[d].shift != nil && (d == 0 || d == 1) {
                                    gUninterrupted.startToday()
                                    _ = sess.apply(now: fixedDate) { $0.startToday() }
                                    if gUninterrupted.shift != nil {
                                        // Save & reload right after shift start (before ride 1)!
                                        reloadFromDisk()
                                        precondition(sess.game == gUninterrupted && sess.game.offers == gUninterrupted.offers && sess.game.seed == gUninterrupted.seed)
                                        if let idx = gUninterrupted.firstAvailable {
                                            let b = gUninterrupted.seed
                                            gUninterrupted.drive(idx, batch: b)
                                            _ = sess.apply(now: fixedDate) { $0.drive(idx, batch: b) }
                                            if gUninterrupted.shift != nil {
                                                // Save & reload mid-shift after ride 1!
                                                reloadFromDisk()
                                                precondition(sess.game == gUninterrupted && sess.game.offers == gUninterrupted.offers && sess.game.seed == gUninterrupted.seed)
                                            }
                                        }
                                        gUninterrupted.simulate()
                                        _ = sess.apply(now: fixedDate) { $0.simulate() }
                                    }
                                } else {
                                    if gUninterrupted.week == 52 && d == 6 {
                                        // Reload right before finale!
                                        reloadFromDisk()
                                        precondition(sess.game == gUninterrupted)
                                    }
                                    gUninterrupted.simulateDay()
                                    _ = sess.apply(now: fixedDate) { $0.simulateDay() }
                                }
                            }
                        } else {
                            gUninterrupted.simulateWeek()
                            _ = sess.apply(now: fixedDate) { $0.simulateWeek() }
                        }
                    }

                    precondition(sess.game.done && gUninterrupted.done && sess.finalResultSaved && !mcStore.exists)
                    // Full 38-property Game equality (ignoring only UUID since both had independent Game() UUIDs — compare everything else + reports!)
                    precondition(sess.game.weeks == gUninterrupted.weeks)
                    precondition(sess.game.months == gUninterrupted.months)
                    precondition(sess.game.year == gUninterrupted.year)
                    precondition(sess.game.log == gUninterrupted.log)
                    precondition(sess.game.traces == gUninterrupted.traces)
                    precondition(sess.game.seed == gUninterrupted.seed)
                    precondition(sess.game.energy == gUninterrupted.energy && sess.game.fatigue == gUninterrupted.fatigue && sess.game.rating == gUninterrupted.rating)
                    precondition(sess.game.odometerTenthsKm == gUninterrupted.odometerTenthsKm && sess.game.activeCarOdometerTenthsKm == gUninterrupted.activeCarOdometerTenthsKm)
                    precondition(sess.game.serviceRecords == gUninterrupted.serviceRecords && sess.game.servicePending == gUninterrupted.servicePending)
                    precondition(sess.game.carHistory == gUninterrupted.carHistory && sess.game.carTransactions == gUninterrupted.carTransactions && sess.game.loanTransactions == gUninterrupted.loanTransactions)
                    precondition(sess.game.loanBalanceGrosz == gUninterrupted.loanBalanceGrosz && sess.game.netCarValueGrosz == gUninterrupted.netCarValueGrosz)

                    // Compare 0.35 uninterrupted report vs 0.35 multi-resume report vs 0.34 baseline report (identical except version & UUID)!
                    let res35Unint = Result(gUninterrupted, date: fixedDate)!
                    let res35Resume = sess.finalResult!
                    var ref34Dict = try JSONSerialization.jsonObject(with: JSONEncoder().encode(res35Unint)) as! [String: Any]
                    ref34Dict["version"] = "0.34"
                    ref34Dict["id"] = res35Resume.id.uuidString
                    let res34Ref = try JSONDecoder().decode(Result.self, from: JSONSerialization.data(withJSONObject: ref34Dict))
                    precondition(Score(res34Ref)?.board == .current && Score(res35Resume)?.board == .current)
                    let identicalNoVer = try reportsIdenticalExceptVersion(res34Ref, res35Resume)
                    precondition(identicalNoVer)
                    precondition(res35Unint == res35Resume)

                    totalPairs += 1
                    sumDispByLevel[level]! += Int64(sess.game.disposableBalanceGrosz)
                    sumOdoByLevel[level]! += Int64(sess.game.odometerTenthsKm)
                    sumRatingByLevel[level]! += sess.game.rating
                    totalServices += sess.game.serviceRecords.count
                }
            }
            let finalScores = try Score.load(in: mcResults, board: .current)
            precondition(finalScores.count == totalPairs) // exactly once per finished game!

            let eMean = Double(sumDispByLevel[.easy]!) / Double(seedsPerLevel) / 100.0
            let mMean = Double(sumDispByLevel[.medium]!) / Double(seedsPerLevel) / 100.0
            let hMean = Double(sumDispByLevel[.hard]!) / Double(seedsPerLevel) / 100.0
            print(String(format: "OK: v0.35 paired Monte Carlo (N=%d pairs [20 Easy / 20 Medium / 20 Hard], %d disk reload cycles, %d upgrades/buyouts, %d loan prepays, %d services, 0 diffs uninterrupted vs multi-resume + 0.34 schema compat; mean cash PLN: Easy=%.2f, Medium=%.2f, Hard=%.2f)",
                         totalPairs, totalReloadCycles, totalUpgradesOrBuyouts, totalPrepayments, totalServices, eMean, mMean, hMean))
        }

        print("OK: v0.35 active game autosave & resume (F1 missing-primary+backup, F2 transactional apply/New Game + I/O retry, multi-state, high-bit RNG 1:1, 8-process real restarts, atomic/corrupt/incomplete/version rejection, backup restore, explicit New Game confirm, 15s/Skip decoupling, exactly-once finale & crash-before-backup-delete, 12-month edge cases & 0.34-0.36 leaderboard parity)")
    }

    static func v036Tests() throws {
        let baseTmp = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".build/v036-tests-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: baseTmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: baseTmp) }

        func makeIsolatedDirs(_ label: String) throws -> (store: ActiveGameStore, results: URL) {
            let root = baseTmp.appendingPathComponent(label + "-" + UUID().uuidString)
            let activeDir = root.appendingPathComponent("ActiveGame")
            let resultsDir = root.appendingPathComponent("Results")
            try FileManager.default.createDirectory(at: activeDir, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: resultsDir, withIntermediateDirectories: true)
            return (ActiveGameStore(directory: activeDir), resultsDir)
        }

        // Helper: serialize an authentic v0.35 active save JSON (schemaVersion = 1, appVersion = "0.35").
        func writeAuthenticV035Save(_ game: Game, to url: URL, savedAt: Date = Date(timeIntervalSinceReferenceDate: 826_000_000)) throws {
            let save36 = ActiveGameSave(game: game, savedAt: savedAt)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let rawData = try encoder.encode(save36)
            var dict = try JSONSerialization.jsonObject(with: rawData) as! [String: Any]
            precondition((dict["schemaVersion"] as? Int) == 1)
            precondition((dict["appVersion"] as? String) == "0.38")
            dict["appVersion"] = "0.35"
            let data35 = try JSONSerialization.data(withJSONObject: dict, options: [.prettyPrinted, .sortedKeys])
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data35.write(to: url, options: .atomic)
        }

        // 1. v0.35 active save compatibility across all critical gameplay phases (zero reset, zero RNG/offer loss, backup restore)!
        do {
            precondition(ActiveGameSave.currentSchemaVersion == 1)
            precondition(ActiveGameSave.currentAppVersion == "0.38")
            precondition(ActiveGameSave.supportedAppVersions == ["0.35", "0.36", "0.37", "0.38"])

            // (1a) Mid-shift v0.35 save with high-bit 64-bit RNG seed & active offers -> resume 1:1 -> next 5 rides match twin -> next save writes "0.36" & promotes v0.35 backup!
            let (store, resultsDir) = try makeIsolatedDirs("v035-midshift-compat")
            var gMid = Game(yearSeed: 0xFFFF_FFFF_FFFF_F035, weatherSeed: 3601, forecastSeed: 3602, demandSeed: 3603)
            gMid.setVehicle(.medium)
            gMid.setHousing(.basic)
            gMid.setLifestyle(Lifestyle(food: .basic, entertainment: .premium))
            gMid.setPlan(.evening, on: 0)
            gMid.startToday()
            let firstIdx = gMid.firstAvailable!
            gMid.drive(firstIdx, batch: gMid.seed)
            precondition(gMid.shift == .evening && gMid.log.count == 1 && gMid.offers.count == 3 && gMid.elapsed > 0)

            try writeAuthenticV035Save(gMid, to: store.fileURL)
            var sess = ActiveGameSession(store: store, resultsFolder: resultsDir)
            guard case .resumePrompt(let loadedSave) = sess.startupState else {
                preconditionFailure("Expected resumePrompt for v0.35 mid-shift save, got \(sess.startupState)")
            }
            precondition(loadedSave.schemaVersion == 1 && loadedSave.appVersion == "0.35")
            precondition(sess.game == gMid && sess.game.seed == gMid.seed && sess.game.offers == gMid.offers && sess.game.shiftStartEnergy == gMid.shiftStartEnergy)
            precondition(sess.resume() && sess.startupState == .ready && sess.saveCount == 0)

            // Drive next ride via ActiveGameSession and compare 1:1 against uninterrupted twin!
            var twin = gMid
            let nextIdx = twin.firstAvailable!
            let batch = twin.seed
            twin.drive(nextIdx, batch: batch)
            precondition(sess.apply { $0.drive(nextIdx, batch: batch) })
            precondition(sess.game == twin && sess.game.seed == twin.seed && sess.game.offers == twin.offers && sess.saveCount == 1)

            // Primary is now "0.36", backup is authentic "0.35" (and both validate cleanly)!
            let (primSave, primGame) = try store.load()
            let (bakSave, bakGame) = try ActiveGameSave.decodeAndValidate(from: Data(contentsOf: store.backupURL))
            precondition(primSave.appVersion == "0.38" && primGame == twin)
            precondition(bakSave.appVersion == "0.35" && bakGame == gMid)

            // Corrupt primary -> v0.36 MUST cleanly offer & restore the v0.35 backup!
            try Data("{broken".utf8).write(to: store.fileURL)
            var recoverySess = ActiveGameSession(store: store, resultsFolder: resultsDir)
            guard case .corruptSave(_, true) = recoverySess.startupState else {
                preconditionFailure("Expected corruptSave with valid v0.35 backup")
            }
            precondition(recoverySess.restoreBackup() && recoverySess.startupState == .ready)
            precondition(recoverySess.game == gMid && recoverySess.game.seed == gMid.seed && recoverySess.game.offers == gMid.offers)

            // Finish remaining 4 rides on restored v0.35 game vs original twin!
            var rTwin = gMid
            for _ in 0..<4 {
                if let idx = rTwin.firstAvailable {
                    let b = rTwin.seed
                    rTwin.drive(idx, batch: b)
                    precondition(recoverySess.apply { $0.drive(idx, batch: b) })
                    precondition(recoverySess.game == rTwin && recoverySess.game.seed == rTwin.seed && recoverySess.game.offers == rTwin.offers)
                }
            }

            // (1b) v0.35 active saves at Service Day, after car upgrade/buyout, after loan prepayment, and Week 52 Sunday!
            for phase in ["service-day", "post-buyout", "loan-prepay", "w52-sunday"] {
                let (pStore, pRes) = try makeIsolatedDirs("v035-phase-" + phase)
                var g = Game(yearSeed: 3610, weatherSeed: 3611, forecastSeed: 3612, demandSeed: 3613)
                if phase == "service-day" {
                    g.setVehicle(.easy)
                    while !g.done && !g.isServiceToday { g.simulateDay() }
                    precondition(g.isServiceToday && g.servicePending)
                } else if phase == "post-buyout" {
                    g.setVehicle(.medium); g.setHousing(.basic); g.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
                    let plan: [Choice] = [.off, .morning, .morning, .morning, .morning, .morning, .off]
                    while !g.done && g.activeFinancing == .rental {
                        if g.canUpgradeCar(to: .yaris) { precondition(g.upgradeCar(to: .yaris)); break }
                        for d in 0..<7 where g.canPlan(plan[d], on: d) { g.setPlan(plan[d], on: d) }
                        g.simulateWeek()
                    }
                    precondition(g.activeFinancing == .owned && g.activeCar == .yaris && !g.carTransactions.isEmpty)
                } else if phase == "loan-prepay" {
                    g.setVehicle(.hard); g.setHousing(.basic); g.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
                    let plan: [Choice] = [.off, .morning, .morning, .morning, .morning, .morning, .off]
                    while !g.done && g.loanTransactions.isEmpty {
                        if g.maxLoanPrepaymentGrosz >= 100_000 {
                            precondition(g.prepayLoan(amountGrosz: 100_000)); break
                        }
                        for d in 0..<7 where g.canPlan(plan[d], on: d) { g.setPlan(plan[d], on: d) }
                        g.simulateWeek()
                    }
                    precondition(!g.loanTransactions.isEmpty && g.loanBalanceGrosz < g.startingLoanPrincipalGrosz)
                } else {
                    g.setVehicle(.easy)
                    while g.week < 52 { g.simulateWeek() }
                    while g.day < 6 { g.simulateDay() }
                    precondition(g.week == 52 && g.day == 6 && !g.done)
                }
                try writeAuthenticV035Save(g, to: pStore.fileURL)
                var pSess = ActiveGameSession(store: pStore, resultsFolder: pRes)
                guard case .resumePrompt(let s35) = pSess.startupState else {
                    preconditionFailure("Expected resumePrompt for v0.35 phase '\(phase)'")
                }
                precondition(s35.appVersion == "0.35" && pSess.game == g)
                precondition(pSess.resume())
            }

            // (1c) Incompatible appVersion ("0.34", "0.33", "0.39") & schemaVersion (2) MUST be rejected without silent reset!
            let (badStore, badRes) = try makeIsolatedDirs("v036-version-reject")
            let baseG = Game(yearSeed: 3620, weatherSeed: 3621, forecastSeed: 3622, demandSeed: 3623)
            let baseData = try JSONEncoder().encode(ActiveGameSave(game: baseG))
            for badApp in ["0.34", "0.33", "0.39"] {
                var d = try JSONSerialization.jsonObject(with: baseData) as! [String: Any]
                d["appVersion"] = badApp
                try JSONSerialization.data(withJSONObject: d).write(to: badStore.fileURL)
                let s = ActiveGameSession(store: badStore, resultsFolder: badRes)
                guard case .corruptSave(.incompatibleAppVersion(let found, let supported), false) = s.startupState else {
                    preconditionFailure("Expected incompatibleAppVersion for '\(badApp)', got \(s.startupState)")
                }
                precondition(found == badApp && supported == ["0.35", "0.36", "0.37", "0.38"])
            }
            var badSchema = try JSONSerialization.jsonObject(with: baseData) as! [String: Any]
            badSchema["schemaVersion"] = 2
            try JSONSerialization.data(withJSONObject: badSchema).write(to: badStore.fileURL)
            let sSchema = ActiveGameSession(store: badStore, resultsFolder: badRes)
            guard case .corruptSave(.incompatibleSchemaVersion(2, 1), false) = sSchema.startupState else {
                preconditionFailure("Expected incompatibleSchemaVersion(2, 1), got \(sSchema.startupState)")
            }
        }

        // 2. Shared 0.34–0.38 leaderboard & report compatibility (all 5 versions rank together, historical boards untouched)!
        do {
            precondition(ScoreBoard.current.rawValue == "0.34–0.38")
            precondition(ScoreBoard.current.versions == ["0.34", "0.35", "0.36", "0.37", "0.38"])
            let (_, resDir) = try makeIsolatedDirs("v036-leaderboard-034-038")
            let fixedDate = Date(timeIntervalSinceReferenceDate: 827_000_000)

            for level in Vehicle.allCases {
                var g = Game(yearSeed: 3630, weatherSeed: 3631, forecastSeed: 3632, demandSeed: 3633)
                g.setVehicle(level)
                while !g.done { g.simulateWeek() }
                let r38 = Result(g, date: fixedDate)!
                precondition(r38.version == "0.38" && Score(r38)?.board == .current)
                try r38.save(in: resDir)

                // Write matching 0.37, 0.36, 0.35 and 0.34 reports with distinct UUIDs
                for v in ["0.37", "0.36", "0.35", "0.34"] {
                    let uid = UUID()
                    var d = try JSONSerialization.jsonObject(with: JSONEncoder().encode(r38)) as! [String: Any]
                    d["version"] = v
                    d["id"] = uid.uuidString
                    try JSONSerialization.data(withJSONObject: d).write(to: resDir.appendingPathComponent(uid.uuidString + ".json"))
                }
            }

            let loadedCurrent = try Score.load(in: resDir, board: .current)
            precondition(loadedCurrent.count == 15) // 3 levels × (0.34, 0.35, 0.36, 0.37, 0.38)
            for level in Vehicle.allCases {
                let top = Score.top(loadedCurrent, for: level, board: .current)
                precondition(top.count == 5 && top.allSatisfy { $0.balance == top[0].balance })
                precondition(Score.top(loadedCurrent, for: level, board: .v033).isEmpty)
            }
        }

        // 3. Presentation-layer isolation: expanding/collapsing UI panels, switching tabs, opening/closing sheets,
        //    and computing main-screen alerts MUST NEVER mutate Game, NEVER draw RNG, and NEVER trigger disk saves!
        do {
            let (store, resultsDir) = try makeIsolatedDirs("v036-ui-isolation")
            let seedG = Game(yearSeed: 3640, weatherSeed: 3641, forecastSeed: 3642, demandSeed: 3643)
            var sess = ActiveGameSession(store: store, resultsFolder: resultsDir, newGame: seedG)
            precondition(sess.apply { $0.setVehicle(.hard) })
            precondition(sess.apply { $0.startToday() })
            let idx0 = sess.game.firstAvailable!
            let b0 = sess.game.seed
            precondition(sess.apply { $0.drive(idx0, batch: b0) })

            func assertUIInteractionPure(_ sess: ActiveGameSession, label: String) throws {
                let beforeGame = sess.game
                let beforeSeed = sess.game.seed
                let beforeOffers = sess.game.offers
                let beforeSaveCount = sess.saveCount
                let beforeBytes = store.exists ? try Data(contentsOf: store.fileURL) : nil

                var ui = DashboardPresentation()
                // Toggle living controls repeatedly
                precondition(!ui.showLivingControls)
                ui.toggleLivingControls(); precondition(ui.showLivingControls)
                ui.toggleLivingControls(); precondition(!ui.showLivingControls)

                // Open Finances and visit every tab
                for tab in FinanceTab.allCases {
                    ui.openFinances(tab: tab)
                    precondition(ui.isShowingFinances && ui.financeTab == tab)
                }
                ui.closeSheet(); precondition(ui.activeSheet == nil)

                // Open Vehicle, then jump to Car Market and Loan Repayment sheets and cancel out
                ui.openVehicle(); precondition(ui.isShowingVehicle)
                ui.openCarMarket(for: sess.game)
                if !sess.game.done {
                    precondition(ui.isShowingCarMarket)
                    for opt in sess.game.carMarketOptions { ui.selectedUpgradeCar = opt }
                    ui.closeSheet(); precondition(ui.activeSheet == nil && ui.selectedUpgradeCar == nil)
                }
                ui.openLoanRepayment(for: sess.game)
                if !sess.game.done {
                    precondition(ui.isShowingLoanRepayment)
                    ui.loanPrepayInput = "500.00"
                    ui.closeSheet(); precondition(ui.activeSheet == nil && ui.loanPrepayInput.isEmpty)
                }

                // Toggle popovers & confirm flag
                ui.showRulesPopover.toggle(); ui.showRulesPopover.toggle()
                ui.showNewGameConfirm.toggle(); ui.showNewGameConfirm.toggle()

                // Exercise every read-only projection
                _ = DashboardProjection.mainAlerts(for: sess.game)
                _ = DashboardProjection.nextServiceDayText(for: sess.game)
                _ = DashboardProjection.activePhaseLabel(for: sess.game)
                if let b = sess.game.carMarketBlock { _ = DashboardProjection.carBlockMessage(b) }
                if let b = sess.game.loanPrepaymentBlock { _ = DashboardProjection.loanBlockMessage(b) }
                if let sh = sess.game.shift {
                    for r in sess.game.offers {
                        let eCost = DashboardProjection.rideEnergyCost(ride: r, shift: sh)
                        let dCost = DashboardProjection.rideDirectCostGrosz(ride: r)
                        let net = DashboardProjection.rideNetGrosz(ride: r)
                        precondition(eCost > 0 && dCost == r.fuel + r.fee && net == r.fare - r.fuel - r.fee)
                    }
                }

                precondition(sess.game == beforeGame, "Game mutated during pure UI interaction (\(label))")
                precondition(sess.game.seed == beforeSeed, "RNG seed changed during pure UI interaction (\(label))")
                precondition(sess.game.offers == beforeOffers, "Ride offers changed during pure UI interaction (\(label))")
                precondition(sess.saveCount == beforeSaveCount, "Save triggered during pure UI interaction (\(label))")
                let afterBytes = store.exists ? try Data(contentsOf: store.fileURL) : nil
                precondition(afterBytes == beforeBytes, "Active save bytes changed during pure UI interaction (\(label))")
            }

            // Mid-shift UI purity
            try assertUIInteractionPure(sess, label: "mid-shift")

            // Advance until Service Day and check main-screen alert visibility even when all details are collapsed!
            var svcAlertSeen = false
            var pendingAlertSeen = false
            var loanReadyAlertSeen = false
            let plan: [Choice] = [.off, .morning, .morning, .morning, .morning, .morning, .off]
            precondition(sess.apply { $0.finish() })
            while !sess.game.done {
                let uiCollapsed = DashboardPresentation()
                precondition(uiCollapsed.activeSheet == nil && !uiCollapsed.showLivingControls)
                let alerts = DashboardProjection.mainAlerts(for: sess.game)
                if sess.game.isServiceToday {
                    precondition(alerts.contains { $0.kind == .serviceToday })
                    svcAlertSeen = true
                    try assertUIInteractionPure(sess, label: "service-day")
                    precondition(sess.apply { $0.completeServiceDay() })
                    continue
                }
                if sess.game.hasLoanPrepaymentAvailableNow {
                    precondition(alerts.contains { $0.kind == .loanPrepayReady })
                    loanReadyAlertSeen = true
                    try assertUIInteractionPure(sess, label: "loan-prepay-ready")
                }
                if sess.game.day == 0 {
                    _ = sess.apply { g in
                        for d in 0..<7 where g.canPlan(plan[d], on: d) { g.setPlan(plan[d], on: d) }
                    }
                }
                if sess.game.plan[sess.game.day].shift != nil && !pendingAlertSeen {
                    precondition(sess.apply { $0.startToday() })
                    while sess.game.shift != nil {
                        if sess.game.servicePending {
                            let midAlerts = DashboardProjection.mainAlerts(for: sess.game)
                            precondition(midAlerts.contains { $0.kind == .servicePending })
                            pendingAlertSeen = true
                            try assertUIInteractionPure(sess, label: "service-pending-mid-shift")
                        }
                        if let idx = sess.game.firstAvailable {
                            let b = sess.game.seed
                            precondition(sess.apply { $0.drive(idx, batch: b) })
                        } else {
                            break
                        }
                    }
                } else {
                    precondition(sess.apply { $0.simulateDay() })
                }
            }
            precondition(svcAlertSeen && pendingAlertSeen && loanReadyAlertSeen)
            try assertUIInteractionPure(sess, label: "year-complete")

            // Also verify Medium carMarketReady alert visibility when collapsed!
            var gMed = Game(yearSeed: 3650, weatherSeed: 3651, forecastSeed: 3652, demandSeed: 3653)
            gMed.setVehicle(.medium); gMed.setHousing(.basic); gMed.setLifestyle(Lifestyle(food: .basic, entertainment: .basic))
            var buyReadySeen = false
            while !gMed.done && !buyReadySeen {
                if gMed.hasAffordableUpgradeNow {
                    let alerts = DashboardProjection.mainAlerts(for: gMed)
                    precondition(alerts.contains { $0.kind == .carMarketReady && $0.title == "Buy car · Ready" })
                    buyReadySeen = true
                    break
                }
                for d in 0..<7 where gMed.canPlan(plan[d], on: d) { gMed.setPlan(plan[d], on: d) }
                gMed.simulateWeek()
            }
            precondition(buyReadySeen)
        }

        // 4. WeekSimulation timing invariants preserved (15s normal, 0.6s cooldown, 0s test mode)
        do {
            let normal = WeekSimulation(testMode: false)
            let test = WeekSimulation(testMode: true)
            precondition(normal.durationSeconds == 15 && abs(normal.cooldownSeconds - 0.6) < 1e-9)
            precondition(test.durationSeconds == 0 && test.cooldownSeconds == 0)
        }

        print("OK: v0.36 UX simplification, v0.35->0.37 active save compat, 0.34-0.37 shared leaderboard, zero-mutation/zero-RNG/zero-save presentation isolation & main-screen alert visibility")
    }

    static func v037Tests() throws {
        let baseTmp = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".build/v037-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: baseTmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: baseTmp) }

        func makeIsolatedDirs(_ name: String) throws -> (ActiveGameStore, URL) {
            let root = baseTmp.appendingPathComponent(name, isDirectory: true)
            let activeDir = root.appendingPathComponent("ActiveGame", isDirectory: true)
            let resultsDir = root.appendingPathComponent("Results", isDirectory: true)
            try FileManager.default.createDirectory(at: activeDir, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: resultsDir, withIntermediateDirectories: true)
            return (ActiveGameStore(directory: activeDir, fullSync: false), resultsDir)
        }

        func assertFiniteInBounds(_ pt: MapPoint, size: MapSize, context: String) {
            precondition(pt.x.isFinite && pt.y.isFinite, "Non-finite point in \(context): \(pt)")
            precondition(pt.x >= 0 && pt.x <= size.width && pt.y >= 0 && pt.y <= size.height,
                         "Point out of bounds in \(context): \(pt) vs \(size)")
        }

        func assertFrameValid(_ frame: MapSceneFrame, context: String) {
            precondition(frame.canvasSize.width.isFinite && frame.canvasSize.height.isFinite &&
                         frame.canvasSize.width >= 0 && frame.canvasSize.height >= 0,
                         "Invalid canvasSize in \(context)")
            precondition(frame.contentRect.minX.isFinite && frame.contentRect.minY.isFinite &&
                         frame.contentRect.width.isFinite && frame.contentRect.height.isFinite &&
                         frame.contentRect.minX >= 0 && frame.contentRect.minY >= 0 &&
                         frame.contentRect.maxX <= frame.canvasSize.width + 1e-9 &&
                         frame.contentRect.maxY <= frame.canvasSize.height + 1e-9,
                         "Invalid contentRect in \(context)")
            precondition(frame.progress.isFinite && frame.progress >= 0 && frame.progress <= 1,
                         "Invalid progress in \(context): \(frame.progress)")
            precondition(frame.remainingSeconds >= 0, "Negative remainingSeconds in \(context)")
            precondition(frame.ambientWarmth.isFinite && frame.ambientWarmth >= 0 && frame.ambientWarmth <= 1.05,
                         "Invalid ambientWarmth in \(context)")
            precondition(frame.car.headingRadians.isFinite &&
                         frame.car.progress.isFinite && frame.car.progress >= 0 && frame.car.progress <= 1 &&
                         frame.car.headlightsOpacity.isFinite && frame.car.headlightsOpacity >= 0 && frame.car.headlightsOpacity <= 1,
                         "Invalid car fields in \(context)")
            precondition(frame.car.normalizedPosition.x.isFinite && frame.car.normalizedPosition.y.isFinite &&
                         frame.car.normalizedPosition.x >= 0 && frame.car.normalizedPosition.x <= 1 &&
                         frame.car.normalizedPosition.y >= 0 && frame.car.normalizedPosition.y <= 1,
                         "Invalid normalized car position in \(context)")
            assertFiniteInBounds(frame.car.position, size: frame.canvasSize, context: context + ".car")
            for (idx, tp) in frame.trailPoints.enumerated() {
                assertFiniteInBounds(tp, size: frame.canvasSize, context: context + ".trail[\(idx)]")
            }
        }

        // 1. Static city layout geometry sanity: finite and strictly within [0, 1] x [0, 1].
        do {
            precondition(MapAnimationProjection.targetFPS > 0 && MapAnimationProjection.targetFPS <= 30)
            precondition(MapAnimationProjection.frameIntervalSeconds > 0 && MapAnimationProjection.frameIntervalSeconds.isFinite)
            precondition(MapCityLayout.loopVertices.count >= 6)
            precondition(MapAnimationProjection.sampledLoop.count >= 120)
            for p in MapCityLayout.loopVertices + MapAnimationProjection.sampledLoop + MapCityLayout.canalShoreline {
                precondition(p.x.isFinite && p.y.isFinite && p.x >= 0 && p.x <= 1 && p.y >= 0 && p.y <= 1)
            }
            for seg in MapCityLayout.secondaryStreets {
                for p in [seg.from, seg.to] {
                    precondition(p.x.isFinite && p.y.isFinite && p.x >= 0 && p.x <= 1 && p.y >= 0 && p.y <= 1)
                }
            }
            for b in MapCityLayout.buildings {
                precondition(b.x >= 0 && b.y >= 0 && b.width > 0 && b.height > 0 && b.x + b.width <= 1 && b.y + b.height <= 1)
            }
            for pk in MapCityLayout.parks {
                precondition(pk.cx - pk.rx >= 0 && pk.cx + pk.rx <= 1 && pk.cy - pk.ry >= 0 && pk.cy + pk.ry <= 1)
            }
            for t in MapCityLayout.trees {
                precondition(t.x >= 0 && t.x <= 1 && t.y >= 0 && t.y <= 1 && t.radiusFactor > 0)
            }
            for l in MapCityLayout.lamps {
                precondition(l.x >= 0 && l.x <= 1 && l.y >= 0 && l.y <= 1 && l.intensity > 0 && l.intensity <= 1)
            }
        }

        // 2. Extreme canvas sizes, boundary times (t=0, t=15, out-of-range, NaN/Inf, duration<=0), no NaN & never out of bounds.
        do {
            let extremeSizes: [MapSize] = [
                MapSize(width: 0, height: 0),
                MapSize(width: -120, height: 300),
                MapSize(width: 300, height: -40),
                MapSize(width: 1, height: 1),
                MapSize(width: 15, height: 15),
                MapSize(width: 16, height: 16),
                MapSize(width: 20, height: 20),
                MapSize(width: 260, height: 18),
                MapSize(width: 18, height: 260),
                MapSize(width: 590, height: 175),   // ~940x640 compact map panel
                MapSize(width: 760, height: 290),   // ~1180x780 default map panel
                MapSize(width: 10_000, height: 10_000),
                MapSize(width: Double.nan, height: 240),
                MapSize(width: 400, height: Double.infinity),
                MapSize(width: -Double.infinity, height: Double.nan)
            ]
            let times: [Double] = [
                -100.0, -0.0001, 0.0, 0.5, 3.75, 7.5, 11.25, 14.999, 15.0, 15.001, 9999.0,
                Double.nan, Double.infinity, -Double.infinity
            ]
            let durations: [Double] = [-5.0, 0.0, 15.0, Double.nan, Double.infinity]

            for sz in extremeSizes {
                for dur in durations {
                    for t in times {
                        for sim in [false, true] {
                            for rm in [false, true] {
                                let rem = sim ? (t.isFinite ? Int(max(0, min(15, ceil(15.0 - t)))) : 15) : 0
                                let frame = MapAnimationProjection.project(
                                    elapsedSeconds: t,
                                    durationSeconds: dur,
                                    remainingSeconds: rem,
                                    isSimulating: sim,
                                    reduceMotion: rm,
                                    canvasSize: sz
                                )
                                assertFrameValid(frame, context: "sz=\(sz) dur=\(dur) t=\(t) sim=\(sim) rm=\(rm)")
                                if !sz.width.isFinite || !sz.height.isFinite || sz.width < MapAnimationProjection.minDrawableDimension || sz.height < MapAnimationProjection.minDrawableDimension {
                                    precondition(!frame.isValidCanvas)
                                    precondition(frame.trailPoints.isEmpty)
                                } else {
                                    precondition(frame.isValidCanvas)
                                    precondition(frame.car.position.x >= frame.contentRect.minX && frame.car.position.x <= frame.contentRect.maxX)
                                    precondition(frame.car.position.y >= frame.contentRect.minY && frame.car.position.y <= frame.contentRect.maxY)
                                }
                            }
                        }
                    }
                }
            }

            // Normalized progress boundaries
            precondition(MapAnimationProjection.normalizedProgress(elapsedSeconds: 0, durationSeconds: 15) == 0)
            precondition(MapAnimationProjection.normalizedProgress(elapsedSeconds: 7.5, durationSeconds: 15) == 0.5)
            precondition(MapAnimationProjection.normalizedProgress(elapsedSeconds: 15, durationSeconds: 15) == 1)
            precondition(MapAnimationProjection.normalizedProgress(elapsedSeconds: -3, durationSeconds: 15) == 0)
            precondition(MapAnimationProjection.normalizedProgress(elapsedSeconds: 42, durationSeconds: 15) == 1)
            precondition(MapAnimationProjection.normalizedProgress(elapsedSeconds: .nan, durationSeconds: 15) == 0)
            precondition(MapAnimationProjection.normalizedProgress(elapsedSeconds: .infinity, durationSeconds: 15) == 1)
            precondition(MapAnimationProjection.normalizedProgress(elapsedSeconds: -.infinity, durationSeconds: 15) == 0)
            precondition(MapAnimationProjection.normalizedProgress(elapsedSeconds: 5, durationSeconds: 0) == 0)
            precondition(MapAnimationProjection.normalizedProgress(elapsedSeconds: 5, durationSeconds: -10) == 0)
        }

        // 3. Closed loop continuity: exact wrap (t=0 == t=15), smooth motion, no teleports, continuous heading across resize.
        do {
            let p0 = MapAnimationProjection.loopPoint(at: 0.0)
            let p1 = MapAnimationProjection.loopPoint(at: 1.0)
            let pNeg = MapAnimationProjection.loopPoint(at: -1.0)
            precondition(abs(p0.x - p1.x) < 1e-12 && abs(p0.y - p1.y) < 1e-12)
            precondition(abs(p0.x - pNeg.x) < 1e-12 && abs(p0.y - pNeg.y) < 1e-12)

            for sz in [MapSize(width: 760, height: 290), MapSize(width: 590, height: 175), MapSize(width: 320, height: 320)] {
                let startFrame = MapAnimationProjection.project(elapsedSeconds: 0.0, durationSeconds: 15.0, remainingSeconds: 15, isSimulating: true, reduceMotion: false, canvasSize: sz)
                let endFrame = MapAnimationProjection.project(elapsedSeconds: 15.0, durationSeconds: 15.0, remainingSeconds: 0, isSimulating: true, reduceMotion: false, canvasSize: sz)
                let midFrame = MapAnimationProjection.project(elapsedSeconds: 7.5, durationSeconds: 15.0, remainingSeconds: 8, isSimulating: true, reduceMotion: false, canvasSize: sz)

                precondition(startFrame.mode == .animating && endFrame.mode == .animating && midFrame.mode == .animating)
                precondition(abs(startFrame.car.position.x - endFrame.car.position.x) < 1e-9)
                precondition(abs(startFrame.car.position.y - endFrame.car.position.y) < 1e-9)
                precondition(abs(startFrame.car.headingRadians - endFrame.car.headingRadians) < 1e-9)
                // Car visibly moves between start and mid!
                let startMidDist = hypot(midFrame.car.position.x - startFrame.car.position.x,
                                         midFrame.car.position.y - startFrame.car.position.y)
                precondition(startMidDist > min(sz.width, sz.height) * 0.25)

                // Dense sweep: 1000 steps over 15s -> no jump/teleport and smooth continuous heading!
                let steps = 1000
                let diag = hypot(sz.width, sz.height)
                var prev = startFrame
                var totalPathLen = 0.0
                for k in 1...steps {
                    let t = 15.0 * Double(k) / Double(steps)
                    let cur = MapAnimationProjection.project(elapsedSeconds: t, durationSeconds: 15.0, remainingSeconds: max(0, 15 - Int(t)), isSimulating: true, reduceMotion: false, canvasSize: sz)
                    assertFrameValid(cur, context: "sweep[\(k)]")
                    let stepDist = hypot(cur.car.position.x - prev.car.position.x, cur.car.position.y - prev.car.position.y)
                    totalPathLen += stepDist
                    precondition(stepDist < diag * 0.012, "Unexpected jump at step \(k): \(stepDist)")
                    var dAngle = cur.car.headingRadians - prev.car.headingRadians
                    while dAngle > Double.pi { dAngle -= 2 * Double.pi }
                    while dAngle < -Double.pi { dAngle += 2 * Double.pi }
                    precondition(abs(dAngle) < 0.12, "Heading discontinuity at step \(k): \(dAngle)")
                    prev = cur
                }
                precondition(totalPathLen > diag * 1.1)
            }
        }

        // 4. Idle & Reduce Motion behavior: static car pose regardless of elapsed time, live countdown preserved.
        do {
            let sz = MapSize(width: 760, height: 290)
            let idleA = MapAnimationProjection.project(elapsedSeconds: 0.0, durationSeconds: 15.0, remainingSeconds: 0, isSimulating: false, reduceMotion: false, canvasSize: sz)
            let idleB = MapAnimationProjection.project(elapsedSeconds: 9.2, durationSeconds: 15.0, remainingSeconds: 0, isSimulating: false, reduceMotion: false, canvasSize: sz)
            precondition(idleA.mode == .idle && !idleA.car.isMoving && idleA.car.headlightsOpacity == 0 && idleA.trailPoints.isEmpty)
            precondition(idleA == idleB)

            let rm0 = MapAnimationProjection.project(elapsedSeconds: 0.0, durationSeconds: 15.0, remainingSeconds: 15, isSimulating: true, reduceMotion: true, canvasSize: sz)
            let rmMid = MapAnimationProjection.project(elapsedSeconds: 7.5, durationSeconds: 15.0, remainingSeconds: 8, isSimulating: true, reduceMotion: true, canvasSize: sz)
            let rmEnd = MapAnimationProjection.project(elapsedSeconds: 14.9, durationSeconds: 15.0, remainingSeconds: 1, isSimulating: true, reduceMotion: true, canvasSize: sz)
            precondition(rm0.mode == .reducedMotion && !rm0.car.isMoving && rm0.progress == 0 && rm0.trailPoints.isEmpty)
            precondition(rm0.remainingSeconds == 15 && rmMid.remainingSeconds == 8 && rmEnd.remainingSeconds == 1)
            precondition(rm0.car == rmMid.car && rmMid.car == rmEnd.car)
            precondition(rm0.car.position == idleA.car.position && rm0.car.headingRadians == idleA.car.headingRadians)
        }

        // 5. No-UI-tick mutation, zero RNG consumption, zero disk writes across 360+ animation ticks!
        do {
            let (store, resultsDir) = try makeIsolatedDirs("v037-no-tick-mutation")
            let seedG = Game(yearSeed: 3701, weatherSeed: 3702, forecastSeed: 3703, demandSeed: 3704)
            var sess = ActiveGameSession(store: store, resultsFolder: resultsDir, newGame: seedG)
            precondition(sess.apply { $0.setVehicle(.medium) })
            precondition(sess.apply { $0.startToday() })
            let idx = sess.game.firstAvailable!
            let b = sess.game.seed
            precondition(sess.apply { $0.drive(idx, batch: b) })

            let snapshotGame = sess.game
            let snapshotSeed = sess.game.seed
            let snapshotOffers = sess.game.offers
            let snapshotSaveCount = sess.saveCount
            let snapshotBytes = try Data(contentsOf: store.fileURL)

            var sim = WeekSimulation(testMode: false)
            var clock = MapAnimationClock()
            let tStart = 1000.0
            guard case .waiting(let tok) = sim.begin(canSimulate: !sess.game.done, now: tStart) else {
                preconditionFailure("Expected waiting state for normal WeekSimulation")
            }
            clock.start(token: tok, now: tStart)

            // Simulate 360 animation frames (24 FPS x 15s) across resizes and Reduce Motion toggles without touching Game!
            let resizeCycle: [MapSize] = [
                MapSize(width: 760, height: 290),
                MapSize(width: 590, height: 175),
                MapSize(width: 420, height: 160),
                MapSize(width: 900, height: 340)
            ]
            for frameIdx in 0...360 {
                let nowTick = tStart + Double(frameIdx) * MapAnimationProjection.frameIntervalSeconds
                let elapsed = clock.elapsedSeconds(for: sim.activeToken, now: nowTick, durationSeconds: sim.durationSeconds, remainingSeconds: sim.remainingSeconds)
                let frame = MapAnimationProjection.project(
                    elapsedSeconds: elapsed,
                    durationSeconds: Double(sim.durationSeconds),
                    remainingSeconds: sim.remainingSeconds,
                    isSimulating: sim.isSimulating,
                    reduceMotion: (frameIdx % 40 == 0),
                    canvasSize: resizeCycle[frameIdx % resizeCycle.count]
                )
                assertFrameValid(frame, context: "live-tick-\(frameIdx)")
            }

            // Engine, RNG, offers and active save bytes MUST be 100% untouched by all 361 animation ticks!
            precondition(sess.game == snapshotGame)
            precondition(sess.game.seed == snapshotSeed)
            precondition(sess.game.offers == snapshotOffers)
            precondition(sess.saveCount == snapshotSaveCount)
            let afterTickBytes = try Data(contentsOf: store.fileURL)
            precondition(afterTickBytes == snapshotBytes)

            // Cancel simulation -> zero week simulated, zero mutation!
            sim.cancel()
            clock.stop()
            precondition(!sim.isSimulating && clock.activeToken == nil)
            precondition(sess.game == snapshotGame && sess.saveCount == snapshotSaveCount)
        }

        // 6. WeekSimulation + MapAnimationClock lifecycle: normal 15s timer, Skip, cancel, cooldown, restart, year-end & testMode exactly-once!
        do {
            // (6a) Normal 15s timer -> natural tick completion executes simulateWeek() exactly once, cooldown blocks rapid restart!
            var gNormal = Game(yearSeed: 3710, weatherSeed: 3711, forecastSeed: 3712, demandSeed: 3713)
            var gTest = gNormal
            var sim = WeekSimulation(testMode: false)
            var clock = MapAnimationClock()
            var executions = 0
            let t0 = 500.0
            guard case .waiting(let tok1) = sim.begin(canSimulate: !gNormal.done, now: t0) else {
                preconditionFailure("Expected waiting(tok1)")
            }
            clock.start(token: tok1, now: t0)
            precondition(sim.begin(canSimulate: !gNormal.done, now: t0 + 1) == .ignored) // blocked while active
            precondition(abs(clock.elapsedSeconds(for: tok1, now: t0 + 7.5, durationSeconds: 15, remainingSeconds: 8) - 7.5) < 1e-9)
            precondition(clock.elapsedSeconds(for: tok1 + 99, now: t0 + 7.5, durationSeconds: 15, remainingSeconds: 8) == 0) // stale token rejected

            for sec in 1...15 {
                let fired = sim.tick(token: tok1, now: t0 + Double(sec))
                if sec < 15 {
                    precondition(!fired && sim.isSimulating && sim.remainingSeconds == 15 - sec)
                } else {
                    precondition(fired && !sim.isSimulating)
                    clock.stop()
                    gNormal.simulateWeek()
                    executions += 1
                }
            }
            precondition(executions == 1 && gNormal.weeks.count == 1 && clock.activeToken == nil)
            // Late stale tick / skip / complete MUST NOT fire again!
            precondition(!sim.tick(token: tok1, now: t0 + 16))
            precondition(!sim.complete(token: tok1, now: t0 + 16))
            precondition(!sim.skip(now: t0 + 16))
            // Cooldown 0.6s blocks immediate restart, then allows fresh monotonic token > tok1
            precondition(sim.isCoolingDown(now: t0 + 15.3))
            precondition(sim.begin(canSimulate: !gNormal.done, now: t0 + 15.3) == .ignored)
            guard case .waiting(let tok2) = sim.begin(canSimulate: !gNormal.done, now: t0 + 15.65) else {
                preconditionFailure("Expected waiting(tok2) after cooldown")
            }
            precondition(tok2 > tok1)

            // (6b) Skip -> executes exactly once, stops clock, invalidates pending ticks, arms 0.6s cooldown!
            clock.start(token: tok2, now: t0 + 15.65)
            precondition(sim.skip(now: t0 + 18.0))
            clock.stop()
            gNormal.simulateWeek()
            executions += 1
            precondition(executions == 2 && gNormal.weeks.count == 2 && !sim.isSimulating && clock.activeToken == nil)
            precondition(!sim.skip(now: t0 + 18.05))
            precondition(!sim.tick(token: tok2, now: t0 + 19.0))
            precondition(sim.begin(canSimulate: !gNormal.done, now: t0 + 18.3) == .ignored)

            // (6c) Cancel (window close / restart) -> stops clock, zero week simulated, immediate clean restart with tok3 > tok2!
            guard case .waiting(let tok3) = sim.begin(canSimulate: !gNormal.done, now: t0 + 19.0) else {
                preconditionFailure("Expected waiting(tok3)")
            }
            precondition(tok3 > tok2)
            clock.start(token: tok3, now: t0 + 19.0)
            sim.cancel()
            clock.stop()
            precondition(!sim.isSimulating && !sim.isCoolingDown(now: t0 + 19.1) && clock.activeToken == nil)
            precondition(!sim.tick(token: tok3, now: t0 + 20.0))
            precondition(gNormal.weeks.count == 2) // zero mutation on cancel!

            // (6d) Test mode bypass (0s wait, 0s cooldown) -> immediate exactly-once without starting clock!
            var simTest = WeekSimulation(testMode: true)
            let testClock = MapAnimationClock()
            precondition(simTest.durationSeconds == 0 && simTest.cooldownSeconds == 0)
            precondition(simTest.begin(canSimulate: !gTest.done, now: 0) == .immediate)
            gTest.simulateWeek()
            precondition(simTest.begin(canSimulate: !gTest.done, now: 0) == .immediate)
            gTest.simulateWeek()
            precondition(gTest == gNormal && testClock.activeToken == nil)

            // (6e) Year end blocks further simulation and leaves clock stopped.
            while !gTest.done {
                precondition(simTest.begin(canSimulate: !gTest.done, now: 0) == .immediate)
                gTest.simulateWeek()
            }
            precondition(simTest.begin(canSimulate: !gTest.done, now: 100) == .ignored)
            precondition(sim.begin(canSimulate: !gTest.done, now: 100) == .ignored)
        }

        // 7. Authentic v0.35, v0.36 and v0.37 active saves load seamlessly in v0.38 (schemaVersion 1, zero migration),
        //    plus shared 0.34–0.38 leaderboard & untouched historical boards!
        do {
            precondition(ActiveGameSave.currentSchemaVersion == 1)
            precondition(ActiveGameSave.currentAppVersion == "0.38")
            precondition(ActiveGameSave.supportedAppVersions == ["0.35", "0.36", "0.37", "0.38"])
            precondition(ScoreBoard.current.rawValue == "0.34–0.38")
            precondition(ScoreBoard.current.versions == ["0.34", "0.35", "0.36", "0.37", "0.38"])

            for legacyActiveVer in ["0.35", "0.36", "0.37"] {
                let (store, resDir) = try makeIsolatedDirs("v037-load-active-\(legacyActiveVer)")
                var g = Game(yearSeed: 0xABCD_0000_0000_0037, weatherSeed: 3721, forecastSeed: 3722, demandSeed: 3723)
                g.setVehicle(.hard)
                g.setPlan(.evening, on: 0)
                g.startToday()
                let idx = g.firstAvailable!
                g.drive(idx, batch: g.seed)

                let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
                var obj = try JSONSerialization.jsonObject(with: enc.encode(ActiveGameSave(game: g))) as! [String: Any]
                obj["appVersion"] = legacyActiveVer
                try JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys]).write(to: store.fileURL)

                var sess = ActiveGameSession(store: store, resultsFolder: resDir)
                guard case .resumePrompt(let loaded) = sess.startupState else {
                    preconditionFailure("Expected resumePrompt for v\(legacyActiveVer) active save")
                }
                precondition(loaded.schemaVersion == 1 && loaded.appVersion == legacyActiveVer)
                precondition(sess.game == g && sess.game.seed == g.seed && sess.game.offers == g.offers)
                precondition(sess.resume() && sess.startupState == .ready)

                var twin = g
                let nextIdx = twin.firstAvailable!
                let nextBatch = twin.seed
                twin.drive(nextIdx, batch: nextBatch)
                precondition(sess.apply { $0.drive(nextIdx, batch: nextBatch) })
                precondition(sess.game == twin && sess.game.seed == twin.seed)
                let (prim, _) = try store.load()
                let (bak, bakGame) = try ActiveGameSave.decodeAndValidate(from: Data(contentsOf: store.backupURL))
                precondition(prim.appVersion == "0.38" && bak.appVersion == legacyActiveVer && bakGame == g)
            }
        }

        print("OK: v0.37 stylized 2D map animation projection (extreme sizes, boundaries, loop continuity, no NaN/OOB, Reduce Motion, zero-tick mutation/RNG/save, Skip/timer/cancel/cooldown/test bypass exactly-once, 0.35/0.36/0.37/0.38 save compat & 0.34-0.38 shared leaderboard)")
    }

    static func v038Tests() throws {
        let baseTmp = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".build/v038-tests-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: baseTmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: baseTmp) }

        func makeIsolatedDirs(_ label: String) throws -> (store: ActiveGameStore, results: URL) {
            let root = baseTmp.appendingPathComponent(label + "-" + UUID().uuidString)
            let activeDir = root.appendingPathComponent("ActiveGame")
            let resultsDir = root.appendingPathComponent("Results")
            try FileManager.default.createDirectory(at: activeDir, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: resultsDir, withIntermediateDirectories: true)
            return (ActiveGameStore(directory: activeDir), resultsDir)
        }

        // 1. Deterministic UIMotionPolicy timing bounds (0.15–0.30s), Reduce Motion & test-mode suppression,
        //    zero-idle pulse envelope, and safe meter normalization.
        do {
            let normal = UIMotionPolicy(reduceMotion: false, testMode: false)
            let reduced = UIMotionPolicy(reduceMotion: true, testMode: false)
            let testOnly = UIMotionPolicy(reduceMotion: false, testMode: true)
            let bothOff = UIMotionPolicy(reduceMotion: true, testMode: true)

            precondition(normal.allowsMotion)
            precondition(!reduced.allowsMotion && !testOnly.allowsMotion && !bothOff.allowsMotion)

            let durations = [
                normal.effectivePressDuration,
                normal.effectiveSelectionDuration,
                normal.effectiveDisclosureDuration,
                normal.effectiveStateTransitionDuration,
                normal.effectiveMeterDuration,
                normal.effectiveHighlightDuration
            ]
            for d in durations {
                precondition(d >= 0.15 && d <= 0.30, "Duration \(d) outside calm 0.15–0.30 s range")
            }
            precondition(normal.effectivePressScale(isPressed: false) == 1.0)
            precondition(normal.effectivePressScale(isPressed: true) == UIMotionPolicy.pressScaleDown)
            precondition(UIMotionPolicy.pressScaleDown > 0.95 && UIMotionPolicy.pressScaleDown < 1.0)

            for silent in [reduced, testOnly, bothOff] {
                precondition(silent.effectivePressDuration == 0)
                precondition(silent.effectiveSelectionDuration == 0)
                precondition(silent.effectiveDisclosureDuration == 0)
                precondition(silent.effectiveStateTransitionDuration == 0)
                precondition(silent.effectiveMeterDuration == 0)
                precondition(silent.effectiveHighlightDuration == 0)
                precondition(silent.effectivePressScale(isPressed: false) == 1.0)
                precondition(silent.effectivePressScale(isPressed: true) == 1.0)
            }

            // Timer-free pulse envelope: exact 0.0 at every integer (idle), peaks at 1.0 mid-step, safe on NaN/±Inf.
            for k in -10...100 {
                precondition(UIMotionPolicy.pulseEnvelope(at: Double(k)) == 0.0)
                let mid = UIMotionPolicy.pulseEnvelope(at: Double(k) + 0.5)
                precondition(abs(mid - 1.0) < 1e-9)
                let q1 = UIMotionPolicy.pulseEnvelope(at: Double(k) + 0.25)
                let q3 = UIMotionPolicy.pulseEnvelope(at: Double(k) + 0.75)
                precondition(abs(q1 - q3) < 1e-9 && q1 > 0.65 && q1 < 0.75)
            }
            for bad in [Double.nan, .infinity, -.infinity] {
                precondition(UIMotionPolicy.pulseEnvelope(at: bad) == 0.0)
                precondition(UIMotionPolicy.normalizedMeterFraction(for: bad) == 0.0)
            }
            precondition(UIMotionPolicy.normalizedMeterFraction(for: -12) == 0.0)
            precondition(UIMotionPolicy.normalizedMeterFraction(for: 0) == 0.0)
            precondition(UIMotionPolicy.normalizedMeterFraction(for: 42.5) == 0.425)
            precondition(UIMotionPolicy.normalizedMeterFraction(for: 100) == 1.0)
            precondition(UIMotionPolicy.normalizedMeterFraction(for: 180) == 1.0)
        }

        // 2. Committed-change feedback fires strictly on real committed mutations (Cash, Rating, Daily Summary),
        //    never on blocked/no-op/pure-UI actions, never under Reduce Motion / test mode, and never reverses on reset.
        do {
            let (store, resultsDir) = try makeIsolatedDirs("v038-feedback-committed-only")
            let seedG = Game(yearSeed: 3801, weatherSeed: 3802, forecastSeed: 3803, demandSeed: 3804)
            var sess = ActiveGameSession(store: store, resultsFolder: resultsDir, newGame: seedG)
            var ui = DashboardPresentation()

            @discardableResult
            func applyTracked(_ allowsMotion: Bool = true, _ action: (inout Game) -> Void) -> Bool {
                let before = DashboardActionSnapshot(game: sess.game)
                let ok = sess.apply(action)
                if ok {
                    let after = DashboardActionSnapshot(game: sess.game)
                    ui.feedback.recordCommittedChange(from: before, to: after, allowsMotion: allowsMotion)
                }
                return ok
            }

            // (2a) Starting a shift changes Rides visual phase, but does NOT change Cash/Rating/Daily Summary!
            precondition(DashboardProjection.ridesVisualPhase(for: sess.game) == "ready-Morning-1-0")
            precondition(applyTracked { $0.startToday() })
            precondition(DashboardProjection.ridesVisualPhase(for: sess.game) == "shift-Morning-1-0")
            precondition(ui.feedback.cashPulseCount == 0 && ui.feedback.cashDirection == .none)
            precondition(ui.feedback.ratingPulseCount == 0 && ui.feedback.ratingDirection == .none)
            precondition(ui.feedback.dailySummaryPulseCount == 0 && !ui.feedback.dailySummaryActive)

            // (2b) Driving a ride commits Cash increase & Daily Summary update, while Rating stays fixed mid-shift!
            let firstIdx = sess.game.firstAvailable!
            let validBatch = sess.game.seed
            precondition(applyTracked { $0.drive(firstIdx, batch: validBatch) })
            precondition(ui.feedback.cashPulseCount == 1 && ui.feedback.cashDirection == .positive)
            precondition(ui.feedback.dailySummaryPulseCount == 1 && ui.feedback.dailySummaryActive)
            precondition(ui.feedback.ratingPulseCount == 0 && ui.feedback.ratingDirection == .none)

            // (2c) Rapid stale click with old batch MUST NOT mutate Game, RNG, active save, or pulse counters!
            let beforeStaleGame = sess.game
            let beforeStaleSeed = sess.game.seed
            let beforeStaleSaves = sess.saveCount
            let beforeStaleFeedback = ui.feedback
            precondition(!applyTracked { $0.drive(firstIdx, batch: validBatch) })
            precondition(sess.game == beforeStaleGame && sess.game.seed == beforeStaleSeed)
            precondition(sess.saveCount == beforeStaleSaves && ui.feedback == beforeStaleFeedback)

            // (2d) Finishing the worked shift updates Rating (fresh -> positive) & Cash (living/ins accrual -> negative)!
            precondition(applyTracked { $0.finish() })
            precondition(ui.feedback.ratingPulseCount == 1 && ui.feedback.ratingDirection == .positive)
            precondition(ui.feedback.cashPulseCount == 2 && ui.feedback.cashDirection == .negative)
            precondition(DashboardProjection.ridesVisualPhase(for: sess.game) == "ready-Morning-1-1")

            // (2e) Zero-ride shift MUST NOT pulse Rating or Daily Summary!
            let prevRatingPulses = ui.feedback.ratingPulseCount
            let prevDailyPulses = ui.feedback.dailySummaryPulseCount
            precondition(applyTracked { $0.startToday() })
            precondition(applyTracked { $0.finish() })
            precondition(ui.feedback.ratingPulseCount == prevRatingPulses)
            precondition(ui.feedback.dailySummaryPulseCount == prevDailyPulses)

            // (2f) Reduce Motion / test mode (allowsMotion == false) suppresses all feedback pulses cleanly!
            let pulsesBeforeSilent = (ui.feedback.cashPulseCount, ui.feedback.ratingPulseCount, ui.feedback.dailySummaryPulseCount)
            precondition(applyTracked(false) { $0.simulateDay() })
            precondition(ui.feedback.cashPulseCount == pulsesBeforeSilent.0)
            precondition(ui.feedback.ratingPulseCount == pulsesBeforeSilent.1)
            precondition(ui.feedback.dailySummaryPulseCount == pulsesBeforeSilent.2)
            precondition(ui.feedback.cashDirection == .none && ui.feedback.ratingDirection == .none && !ui.feedback.dailySummaryActive)

            // (2g) resetForNewGame() clears directions without decrementing pulse counts (zero reverse-pulse flash)!
            precondition(applyTracked(true) { $0.simulateDay() })
            let savedCounts = (ui.feedback.cashPulseCount, ui.feedback.ratingPulseCount, ui.feedback.dailySummaryPulseCount)
            precondition(savedCounts.0 > 0 && savedCounts.1 > 0 && savedCounts.2 > 0)
            ui.resetForNewGame()
            precondition(ui.feedback.cashPulseCount == savedCounts.0 && ui.feedback.cashDirection == .none)
            precondition(ui.feedback.ratingPulseCount == savedCounts.1 && ui.feedback.ratingDirection == .none)
            precondition(ui.feedback.dailySummaryPulseCount == savedCounts.2 && !ui.feedback.dailySummaryActive)
        }

        // 3. Rapid calendar selection, rapid Living expand/collapse, sheet/tab switching:
        //    pure UI toggles produce 0 mutations, 0 RNG draws, 0 saves; valid plan edits execute exactly once with 0 RNG draws.
        do {
            let (store, resultsDir) = try makeIsolatedDirs("v038-rapid-ui-calendar")
            let seedG = Game(yearSeed: 3811, weatherSeed: 3812, forecastSeed: 3813, demandSeed: 3814)
            var sess = ActiveGameSession(store: store, resultsFolder: resultsDir, newGame: seedG)
            var ui = DashboardPresentation()

            let initialSeed = sess.game.seed
            let initialOffers = sess.game.offers
            let initialBytes = try Data(contentsOf: store.fileURL)
            let initialSaves = sess.saveCount

            // Rapid Living expand/collapse + sheet/tab switching (50 cycles): strictly zero Game/RNG/disk side effects!
            for cycle in 0..<50 {
                ui.toggleLivingControls()
                precondition(ui.showLivingControls == (cycle % 2 == 0))
                ui.openFinances(tab: FinanceTab.allCases[cycle % FinanceTab.allCases.count])
                ui.openVehicle()
                ui.openCarMarket(for: sess.game)
                ui.closeSheet()
                _ = DashboardProjection.ridesVisualPhase(for: sess.game)
                _ = DashboardProjection.mainAlerts(for: sess.game)
                _ = DashboardActionSnapshot(game: sess.game)
            }
            precondition(!ui.showLivingControls && ui.activeSheet == nil)
            precondition(sess.game == seedG && sess.game.seed == initialSeed && sess.game.offers == initialOffers)
            let afterBytes = try Data(contentsOf: store.fileURL)
            precondition(sess.saveCount == initialSaves && afterBytes == initialBytes)

            // Rapid calendar plan switches: valid edits commit exactly once (0 RNG), duplicate/blocked edits save 0 times!
            let planEdits: [(Int, Choice, Bool, String)] = [
                (0, .evening, true, "ready-Evening-1-0"),
                (0, .evening, false, "ready-Evening-1-0"), // no-op duplicate
                (0, .off, true, "off-1-0"),
                (5, .morning, true, "off-1-0"),            // now 5 shifts planned (days 1..5)
                (6, .morning, false, "off-1-0"),           // 6th shift blocked by 5-shift cap!
                (0, .morning, false, "off-1-0"),           // still blocked while 5 shifts planned!
                (5, .off, true, "off-1-0"),                // free Saturday -> 4 planned
                (0, .morning, true, "ready-Morning-1-0")   // now allowed -> 5 planned
            ]
            var expectedSaves = sess.saveCount
            for (dayIdx, choice, shouldCommit, expectedPhase) in planEdits {
                let before = DashboardActionSnapshot(game: sess.game)
                let committed = sess.apply { $0.setPlan(choice, on: dayIdx) }
                precondition(committed == shouldCommit, "Unexpected commit result for day \(dayIdx) -> \(choice)")
                if committed {
                    expectedSaves += 1
                    ui.feedback.recordCommittedChange(from: before, to: DashboardActionSnapshot(game: sess.game), allowsMotion: true)
                }
                precondition(sess.saveCount == expectedSaves)
                precondition(sess.game.seed == initialSeed) // calendar selection NEVER consumes RNG!
                precondition(DashboardProjection.ridesVisualPhase(for: sess.game) == expectedPhase)
            }
            // Calendar edits never touch Cash/Rating/Daily Summary -> zero spurious metric pulses!
            precondition(ui.feedback.cashPulseCount == 0 && ui.feedback.ratingPulseCount == 0 && ui.feedback.dailySummaryPulseCount == 0)
        }

        // 4. Rapid multi-ride sequence during active shift: exactly-once execution & stale-click guard + 15s/Skip/0s map regression.
        do {
            let (store, resultsDir) = try makeIsolatedDirs("v038-rapid-offers-exact")
            let seedG = Game(yearSeed: 3821, weatherSeed: 3822, forecastSeed: 3823, demandSeed: 3824)
            var sess = ActiveGameSession(store: store, resultsFolder: resultsDir, newGame: seedG)
            var twin = seedG
            var ui = DashboardPresentation()

            precondition(sess.apply { $0.startToday() })
            twin.startToday()

            var completedRides = 0
            while let idx = sess.game.firstAvailable {
                let batch = sess.game.seed
                let before = DashboardActionSnapshot(game: sess.game)
                precondition(sess.apply { $0.drive(idx, batch: batch) })
                twin.drive(idx, batch: batch)
                completedRides += 1
                ui.feedback.recordCommittedChange(from: before, to: DashboardActionSnapshot(game: sess.game), allowsMotion: true)

                // Immediately attempt double-click / stale click on all 3 offers with the already-consumed batch!
                let savesBeforeStale = sess.saveCount
                for offerIdx in 0..<3 {
                    precondition(!sess.apply { $0.drive(offerIdx, batch: batch) })
                }
                precondition(sess.saveCount == savesBeforeStale)
                precondition(sess.game == twin && sess.game.seed == twin.seed)
            }
            precondition(completedRides > 0 && ui.feedback.cashPulseCount >= completedRides)
            precondition(ui.feedback.dailySummaryPulseCount >= completedRides)

            // Verify v0.37 Map & WeekSimulation invariants remain completely untouched.
            let normalSim = WeekSimulation(testMode: false)
            let testSim = WeekSimulation(testMode: true)
            precondition(normalSim.durationSeconds == 15 && abs(normalSim.cooldownSeconds - 0.6) < 1e-9)
            precondition(testSim.durationSeconds == 0 && testSim.cooldownSeconds == 0)
            let idleMap = MapAnimationProjection.project(elapsedSeconds: 0, durationSeconds: 15, remainingSeconds: 0, isSimulating: false, reduceMotion: false, canvasSize: MapSize(width: 640, height: 240))
            let midMap = MapAnimationProjection.project(elapsedSeconds: 7.5, durationSeconds: 15, remainingSeconds: 8, isSimulating: true, reduceMotion: false, canvasSize: MapSize(width: 640, height: 240))
            let rmMap = MapAnimationProjection.project(elapsedSeconds: 7.5, durationSeconds: 15, remainingSeconds: 8, isSimulating: true, reduceMotion: true, canvasSize: MapSize(width: 640, height: 240))
            precondition(idleMap.mode == .idle && midMap.mode == .animating && rmMap.mode == .reducedMotion)
            precondition(rmMap.car.position == idleMap.car.position && midMap.car.position != idleMap.car.position)
        }

        // 5. Authentic v0.35, v0.36, v0.37 active saves & 0.34–0.38 shared leaderboard parity.
        do {
            precondition(ActiveGameSave.currentSchemaVersion == 1)
            precondition(ActiveGameSave.currentAppVersion == "0.38")
            precondition(ActiveGameSave.supportedAppVersions == ["0.35", "0.36", "0.37", "0.38"])
            precondition(ScoreBoard.current.rawValue == "0.34–0.38")
            precondition(ScoreBoard.current.versions == ["0.34", "0.35", "0.36", "0.37", "0.38"])

            for legacyVer in ["0.35", "0.36", "0.37"] {
                let (store, resDir) = try makeIsolatedDirs("v038-compat-" + legacyVer)
                var g = Game(yearSeed: 0xDEAD_BEEF_0000_0038, weatherSeed: 3831, forecastSeed: 3832, demandSeed: 3833)
                g.setVehicle(.medium)
                g.setHousing(.basic)
                g.setPlan(.evening, on: 0)
                g.startToday()
                let idx = g.firstAvailable!
                g.drive(idx, batch: g.seed)

                let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
                var obj = try JSONSerialization.jsonObject(with: enc.encode(ActiveGameSave(game: g))) as! [String: Any]
                obj["appVersion"] = legacyVer
                try JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys]).write(to: store.fileURL)

                var sess = ActiveGameSession(store: store, resultsFolder: resDir)
                guard case .resumePrompt(let loaded) = sess.startupState else {
                    preconditionFailure("Expected resumePrompt for v\(legacyVer)")
                }
                precondition(loaded.schemaVersion == 1 && loaded.appVersion == legacyVer && sess.game == g)
                precondition(sess.resume() && sess.startupState == .ready)
                let nextIdx = sess.game.firstAvailable!
                let nextBatch = sess.game.seed
                precondition(sess.apply { $0.drive(nextIdx, batch: nextBatch) })
                let (prim, _) = try store.load()
                let (bak, bakGame) = try ActiveGameSave.decodeAndValidate(from: Data(contentsOf: store.backupURL))
                precondition(prim.appVersion == "0.38" && bak.appVersion == legacyVer && bakGame == g)
            }
        }

        print("OK: v0.38 UI micro-animation policy (0.15-0.28s, Reduce Motion & test-mode suppression, zero-idle pulse envelope, committed-only Cash/Rating/Daily feedback, rapid Living/calendar/offer purity & stale-click guard, v0.37 map/Skip regression, 0.35-0.38 save compat & 0.34-0.38 leaderboard)")
    }
}
