@main struct Tests {
 static func main(){
    let r=Ride(minutes:20,wait:4,tenths:100)
    precondition(r.fare==3300 && r.fuel==520 && r.time==24)
    for i in 1...100 {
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
                g.drive()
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
        precondition(g.revenue-g.cost==g.log.reduce(0){$0+$1.ride.fare-$1.ride.fuel})
        g.reset()
        precondition(g.energy==100 && g.day==0 && g.log.isEmpty && g.totalMinutes==0 && !g.done)
        g.start(.morning);g.finish()
        precondition(g.idle==480 && g.cost==0 && g.energy==58)
        g.skip();precondition(g.energy==100)
    }
    print("OK – 100 tygodni, 500 pełnych zmian, reset i oczekiwanie")
 }
}
