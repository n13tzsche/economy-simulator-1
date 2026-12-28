@main struct Tests {
 static func main(){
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
            precondition(abs(g.energy-max(0,energy-(n%2==0 ? 42:65)))<0.001)
            precondition(g.done==(n==4) && g.totalMinutes==480*(n+1))
        }
        g.start(.morning);g.skip()
        precondition(g.shift==nil && g.day==5+i%3)
        precondition(g.log.reduce(g.idle){$0+$1.ride.time}==2400)
        precondition(g.net==g.log.reduce(0){$0+$1.ride.fare-$1.ride.fuel-$1.ride.fee})
        g.reset()
        precondition(g.fees==0 && g.net==0)
        precondition(g.energy==100 && g.day==0 && g.log.isEmpty && g.totalMinutes==0 && !g.done)
        g.start(.morning);g.finish()
        precondition(g.idle==480 && g.cost==0 && g.energy==58)
        g.skip();precondition(g.energy==100)
    }
    print("OK – 14 calendar cases, rounding, 100 weeks, 500 shifts, totals, rest, reset and idle time")
 }
}
