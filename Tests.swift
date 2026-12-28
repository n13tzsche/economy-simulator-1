import Foundation
@main struct Tests {
 static func main() throws {
    let r=Ride(minutes:20,wait:4,tenths:100,farePercent:100)
    precondition(r.fare==3300 && r.fuel==520 && r.time==24)
    precondition(r.fee==330)
    precondition(Ride(minutes:15,wait:2,tenths:65,farePercent:95).fare==2271)
    let tie=Ride(minutes:10,wait:2,tenths:25,farePercent:90)
    precondition(tie.fare==1215 && tie.fee==122)
    let calendar=["Monday","Tuesday","Wednesday","Thursday","Friday","Saturday","Sunday"]
    for day in calendar.indices {
        for morning in [true,false] {
            var g=Game(seed:42)
            for _ in 0..<min(day,2) { g.skip() }
            while g.day<day { g.start(.evening);g.finish() }
            precondition(Game.days[g.day]==calendar[day])
            let previous=g.energy
            g.start(morning ? .morning : .evening)
            precondition(g.energy==min(100,previous+48))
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
        var g=Game(seed:UInt64(i))
        for _ in 0..<(i%3){g.skip()}
        if g.off==2 {g.skip();precondition(g.off==2)}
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
                precondition(g.elapsed==t+ride.time && g.elapsed<=480)
            }
            precondition(g.elapsed>426)
            if n==0 {morning=g.log.count}
            if n==1 {precondition(g.log.count-count<morning)}
            g.finish()
            let after=max(0,energy-(n%2==0 ? 42:65))
            let expectedEnergy=n==4 ? min(100,after+Double(2-i%3)*80) : after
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
        precondition(g.idle==480 && g.cost==0 && g.energy==58)
        g.skip();precondition(g.energy==100)
    }
    let folder=URL(fileURLWithPath:FileManager.default.currentDirectoryPath)
        .appendingPathComponent(".build/tests-"+UUID().uuidString)
    defer { try? FileManager.default.removeItem(at:folder) }
    for i in 1...12 {
        var g=Game(seed:UInt64(i))
        precondition(Result(g)==nil)
        var energy=100.0
        for w in 1...4 {
            precondition(g.week==w && g.day==0 && g.off==0 && g.worked==0)
            let daysOff=(i+w)%3
            for _ in 0..<daysOff {
                g.skip()
                energy=min(100,energy+80)
            }
            if daysOff==2 {g.skip();precondition(g.off==2)}
            for n in 0..<5 {
                precondition(g.day==n+daysOff)
                let evening=i<=3 || (i+n)%2==0
                g.start(evening ? .evening : .morning)
                energy=min(100,energy+48)
                precondition(abs(g.energy-energy)<0.00001)
                var simulated=g
                simulated.simulate()
                for _ in 0..<3 {g.drive()}
                var partial=g
                partial.simulate()
                while g.next != nil {g.drive()}
                g.finish()
                precondition(g==simulated && g==partial)
                precondition(g.month==simulated.month && g.net==partial.net && g.distance==partial.distance)
                energy=max(0,energy-(evening ? 65 : 42))
                if n==4 { energy=min(100,energy+Double(2-daysOff)*80) }
                precondition(abs(g.energy-energy)<0.00001)
                precondition(g.finishedShifts==(w-1)*5+n+1 && g.done==(w==4 && n==4))
                precondition((Result(g) != nil)==g.done)
            }
            let entries=g.log.filter{$0.week==w}
            let summary=g.weeks[w-1]
            precondition(summary==Summary(entries,minutes:2400,energy:g.energy))
            precondition(entries.first!.day==daysOff && entries.last!.day==4+daysOff)
            precondition(summary.endEnergyPercent==g.energy && g.day==0)
        }
        let closed=g
        g.start(.morning);g.drive();g.skip();g.simulate();g.finish()
        precondition(g==closed && g.totalMinutes==9600 && g.weeks.count==4)
        precondition(g.log.reduce(g.idle){$0+$1.ride.time}==9600)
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
