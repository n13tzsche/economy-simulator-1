import SwiftUI
func number(_ x:Double,_ digits:Int=2)->String { String(format:"%.*f",digits,x) }
func money(_ x:Int)->String { number(Double(x)/100)+" PLN" }
func time(_ x:Int)->String { String(format:"%02d:%02d",x/60,x%60) }
let gold=Color(red:1,green:0.76,blue:0.16)
@main struct Taxi:App {
    var body: some Scene {
        Window("Taxi Simulator • 0.11 PREVIEW",id:"taxi"){ Dashboard().preferredColorScheme(.dark) }
    }
}
struct Dashboard:View {
    @State var g=Game()
    func metric(_ title:String,_ value:String,_ highlight:Bool=false)->some View {
        VStack(alignment:.leading,spacing:6){
            Text(title).foregroundStyle(.secondary)
            Text(value).font(.system(size:18,weight:.semibold)).foregroundColor(highlight ? gold : .white)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    func choice(_ s:Shift,_ hint:String)->some View {
        Button { g.start(s) } label:{
            VStack(alignment:.leading,spacing:7){
                Text(s.name+"   "+time(s.start*60)+" – "+time(s.start*60+480)).font(.headline)
                Text(hint).foregroundStyle(.secondary)
            }.padding(9).frame(maxWidth:.infinity,alignment:.leading)
        }
    }
    @ViewBuilder var actions:some View {
        if g.done {
            Text("Week complete").font(.title2.bold())
            Text("5 shifts  •  40 hours  •  Days off: \(g.off)  •  Net profit: "+money(g.net))
            Button("New game"){g.reset()}.buttonStyle(.borderedProminent).tint(gold).foregroundColor(.black)
        } else if let s=g.shift {
            HStack {
                Text(s.name+"   "+time(g.clock)).font(.title2.bold())
                Spacer()
                Text("Shift  "+time(g.elapsed)+" / 08:00    •    Rides today: \(g.log.filter{$0.day==g.day}.count)")
            }
            if let r=g.next {
                HStack {
                    Button("Take ride  •  "+money(r.fare)){g.drive()}.buttonStyle(.borderedProminent).tint(gold).foregroundColor(.black).controlSize(.large)
                    Text("\(number(r.km,1)) km   •   \(r.wait) min waiting + \(r.minutes) min driving")
                }
            } else { Text("There is not enough time for another ride.").foregroundColor(gold) }
            Button("End shift  •  Wait until shift ends: \(480-g.elapsed) min"){g.finish()}
        } else {
            Text("Choose a shift").font(.headline)
            HStack {
                choice(.morning,"Shorter rides, less fatigue")
                choice(.evening,"Longer rides, more fatigue")
                Button("Day off (\(2-g.off))"){g.skip()}.disabled(g.off==2)
            }
        }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:16){
            HStack {
                Text("TAXI").font(.title.bold().italic()).foregroundColor(.black).padding(7).background(gold,in:RoundedRectangle(cornerRadius:6))
                Text(g.done ? "Weekly summary" : Game.days[g.day]).font(.title.bold())
                Spacer()
                Text("Completed shifts  \(g.worked) / 5")
                Divider().frame(height:22)
                Text("Energy  \(Int(g.energy.rounded()))%")
                ProgressView(value:g.energy,total:100).frame(width:80).tint(gold)
            }
            VStack(alignment:.leading,spacing:12){actions}.frame(maxWidth:.infinity,minHeight:104,alignment:.leading).padding().background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:12))
            Text("THIS WEEK   /   "+time(g.totalMinutes)+" h").font(.caption.bold()).foregroundStyle(.secondary)
            HStack {
                metric("Rides",String(g.log.count))
                metric("Distance",number(g.distance,1)+" km")
                metric("Revenue",money(g.revenue))
                metric("Fuel",money(g.cost))
                metric("Corporation fee",money(g.fees))
                metric("Net profit",money(g.net),true)
            }
            Divider()
            Text("Ride log").font(.headline)
            Table(Array(g.log.reversed())){
                TableColumn("#"){e in Text(String(e.id))}.width(40)
                TableColumn("Day"){e in Text(Game.days[e.day])}
                TableColumn("End"){e in Text(time(e.end))}
                TableColumn("Wait"){e in Text("\(e.ride.wait) min")}
                TableColumn("Drive"){e in Text("\(e.ride.minutes) min")}
                TableColumn("Distance"){e in Text(number(e.ride.km,1)+" km")}
                TableColumn("Fare"){e in Text(money(e.ride.fare))}
                TableColumn("Corp. fee"){e in Text(money(e.ride.fee))}
                TableColumn("Fuel"){e in Text(money(e.ride.fuel))}
            }.frame(minHeight:165)
            Text("Own car   •   8 L/100 km at 6.50 PLN/L   •   Corporation fee: 10%   •   Fictional rates").foregroundStyle(.secondary)
        }.monospacedDigit().padding(24).frame(minWidth:960,idealWidth:1020,minHeight:600,idealHeight:680).background(Color(red:0.075,green:0.095,blue:0.12))
    }
}
