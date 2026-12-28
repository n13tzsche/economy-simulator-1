import SwiftUI
func number(_ x:Double,_ digits:Int=2)->String { String(format:"%.*f",digits,x) }
func money(_ x:Int)->String { number(Double(x)/100)+" PLN" }
func time(_ x:Int)->String { String(format:"%02d:%02d",x/60,x%60) }
let gold=Color(red:1,green:0.76,blue:0.16)
@main struct Taxi:App {
    var body: some Scene {
        Window("Taxi Simulator • 0.13 PREVIEW",id:"taxi"){ Dashboard().preferredColorScheme(.dark) }
    }
}
struct Dashboard:View {
    @State var g=Game()
    @State private var showSource=false
    @State private var saveError:String?
    @State private var saved=false

    func saveResult(){
        guard let result=Result(g) else { return }
        do {
            try result.save(in: Result.folder)
            saved=true
            saveError=nil
        } catch {
            saveError=error.localizedDescription
        }
    }
    func endDay(simulate:Bool){
        if simulate { g.simulate() } else { g.finish() }
        if g.done { saveResult() }
    }

    func row(_ label:String, _ value:Summary) -> some View {
        GridRow {
            Text(label)
            Text(String(value.rides))
            Text(time(value.minutes))
            Text(number(Double(value.distanceTenthsKm)/10,1))
            Text(number(Double(value.revenueGrosz)/100))
            Text(number(Double(value.fuelGrosz)/100))
            Text(number(Double(value.feesGrosz)/100))
            Text(number(Double(value.netGrosz)/100)).foregroundColor(gold)
            Text("\(Int(value.endEnergyPercent.rounded()))%")
        }
    }
    var report:some View {
        VStack(alignment:.leading,spacing:10){
            Text("WEEKLY RESULTS   /   PLN").font(.caption.bold()).foregroundStyle(.secondary)
            Grid(alignment:.trailing,horizontalSpacing:22,verticalSpacing:8){
                GridRow {
                    Text("Period").gridColumnAlignment(.leading)
                    Text("Rides")
                    Text("Hours")
                    Text("Km")
                    Text("Revenue")
                    Text("Fuel")
                    Text("Corp. fee")
                    Text("Net profit")
                    Text("Energy")
                }.foregroundStyle(.secondary)
                ForEach(g.weeks.indices,id:\.self){ i in
                    row("Week \(i+1)",g.weeks[i])
                }
                if !g.done { row("Week \(g.week) so far",g.current).bold() }
                Divider().gridCellUnsizedAxes(.horizontal)
                row(g.done ? "Month" : "Month so far",g.month).bold()
            }.font(.system(size:14))
        }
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
            HStack {
                Text("Month complete").font(.title2.bold())
                Spacer()
                Text("Net profit  "+money(g.net)).foregroundColor(gold).bold()
                if saved {
                    Button("New game"){g.reset();saved=false;saveError=nil}
                } else {
                    Button("Retry save"){saveResult()}
                    Button("New game without saving"){g.reset();saveError=nil}
                }
            }
            if let error=saveError {
                Text("Could not save or verify result: "+error).foregroundColor(.orange)
            }
            if let result=Result(g) {
                Text(saved ? "Result saved and verified" : "Result file").font(.headline)
                Text(result.file(in:Result.folder).path).font(.callout).textSelection(.enabled)
            }
        } else if let s=g.shift {
            HStack {
                Text(s.name+"   "+time(g.clock)).font(.title2.bold())
                Spacer()
                Text("Shift  "+time(g.elapsed)+" / 08:00    •    Rides today: \(g.log.filter{$0.week==g.week && $0.day==g.day}.count)")
            }
            if let r=g.next {
                HStack {
                    Button("Take ride  •  "+money(r.fare)){g.drive()}.buttonStyle(.borderedProminent).tint(gold).foregroundColor(.black).controlSize(.large)
                    Text("\(number(r.km,1)) km   •   \(r.wait) min waiting + \(r.minutes) min driving")
                }
            } else { Text("There is not enough time for another ride.").foregroundColor(gold) }
            HStack {
                Button("Simulate whole day"){endDay(simulate:true)}
                Button("End shift  •  Wait until shift ends: \(480-g.elapsed) min"){endDay(simulate:false)}
            }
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
                Text(g.done ? "Monthly summary" : "Week \(g.week) of 4  ·  "+Game.days[g.day]).font(.title.bold())
                Spacer()
                Text(g.season.name).font(.headline)
                if !g.done {
                    Label(g.today.weather.rawValue,systemImage:g.today.weather.symbol).foregroundStyle(.secondary)
                }
                Text(g.done ? "20 shifts" : "Shifts this week  \(g.worked) / 5")
                Divider().frame(height:22)
                Text("Energy  \(Int(g.energy.rounded()))%")
                ProgressView(value:g.energy,total:100).frame(width:80).tint(gold)
            }
            VStack(alignment:.leading,spacing:12){actions}.frame(maxWidth:.infinity,minHeight:104,alignment:.leading).padding().background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:12))
            report
            Divider()
            Text("Ride log").font(.headline)
            Table(Array(g.log.reversed())){
                TableColumn("#"){e in Text(String(e.id))}.width(40)
                TableColumn("Day"){e in Text("W\(e.week) · "+Game.days[e.day].prefix(3))}
                TableColumn("End"){e in Text(time(e.end))}
                TableColumn("Wait"){e in Text("\(e.ride.wait) min")}
                TableColumn("Drive"){e in Text("\(e.ride.minutes) min")}
                TableColumn("Distance"){e in Text(number(e.ride.km,1)+" km")}
                TableColumn("Fare"){e in Text(money(e.ride.fare))}
                TableColumn("Corp. fee"){e in Text(money(e.ride.fee))}
                TableColumn("Fuel"){e in Text(money(e.ride.fuel))}
            }.frame(minHeight:110)
            HStack {
                Text("Own car   •   8 L/100 km at 6.50 PLN/L   •   Corporation fee: 10%   •   Fictional rates").foregroundStyle(.secondary)
                Spacer()
                Button("Weather info"){showSource.toggle()}
                    .popover(isPresented:$showSource){
                        VStack(alignment:.leading,spacing:10){
                            Text("Weather data").font(.headline)
                            Text("Gdańsk-Świbno, 2016–2025. Historical observations, not a forecast. Game prices and travel times are fictional.")
                            Text(Weather.credits).font(.callout).foregroundStyle(.secondary)
                        }.fixedSize(horizontal:false,vertical:true).frame(width:380).padding()
                    }
            }
        }.monospacedDigit().padding(24).frame(minWidth:960,idealWidth:1020,minHeight:640,idealHeight:750).background(Color(red:0.075,green:0.095,blue:0.13))
    }
}
