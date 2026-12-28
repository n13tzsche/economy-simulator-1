import SwiftUI
func number(_ x:Double,_ digits:Int=2)->String { String(format:"%.*f",digits,x) }
func money(_ x:Int)->String { number(Double(x)/100)+" PLN" }
func time(_ x:Int)->String { String(format:"%02d:%02d",x/60,x%60) }
let gold=Color(red:1,green:0.76,blue:0.16)
@main struct Taxi:App {
    var body: some Scene {
        Window("Taxi Simulator • 0.15 PREVIEW",id:"taxi"){ Dashboard().preferredColorScheme(.dark) }
    }
}
private struct PrimaryAction:ButtonStyle {
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.fontWeight(.semibold).foregroundStyle(.black)
            .padding(.horizontal,12).padding(.vertical,5)
            .background(gold.opacity(configuration.isPressed ? 0.8 : 1),in:RoundedRectangle(cornerRadius:7))
    }
}
struct Dashboard:View {
    @State var g=Game()
    @State private var showSource=false
    @State private var saveError:String?
    @State private var saved=false
    @State private var notice=""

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
    func run(_ action:(inout Game)->Void){
        let count=g.traces.count
        action(&g)
        let exhausted=g.traces.dropFirst(count).filter{$0.reason == .exhausted}
        notice=exhausted.isEmpty ? "" : "Energy depleted. Shift ended: " +
            exhausted.map{Game.days[$0.day]+" after "+time($0.minutes)}.joined(separator:", ")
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
            Text("\(Int(ceil(value.endEnergyPercent)))%")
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
    func dayCard(_ index:Int) -> some View {
        let weather=g.shownWeather(index)
        let current=index==g.day
        return VStack(spacing:4) {
            Text(Game.days[index]).bold().foregroundColor(current ? gold : .white)
            Text(current ? "Today" : index<g.day ? "Past" : "Forecast")
                .font(.caption).foregroundStyle(.secondary)
            Label(weather.rawValue,systemImage:weather.symbol).font(.callout)
                .padding(.bottom,3)
            ForEach(Choice.allCases,id:\.self){ choice in
                let selected=g.plan[index]==choice
                Button { g.setPlan(choice,on:index) } label:{
                    Text(choice.rawValue).font(.callout).fontWeight(selected ? .semibold : .regular)
                        .frame(maxWidth:.infinity).padding(.vertical,3)
                        .foregroundColor(selected ? .black : .white)
                        .background(selected ? (current ? gold : Color.white.opacity(0.82)) : Color.white.opacity(0.055),
                                    in:RoundedRectangle(cornerRadius:5))
                }.buttonStyle(.plain)
                 .accessibilityLabel(Game.days[index]+" "+choice.rawValue)
                 .accessibilityValue(selected ? "Selected" : "")
                 .disabled(!g.canPlan(choice,on:index))
                 .opacity(selected || g.canPlan(choice,on:index) ? 1 : 0.35)
            }
        }.padding(6).frame(maxWidth:.infinity)
         .background(current ? gold.opacity(0.09) : .clear,in:RoundedRectangle(cornerRadius:8))
         .opacity(index<g.day ? 0.66 : 1)
    }
    var planner:some View {
        VStack(spacing:9) {
            HStack(spacing:5) {
                ForEach(0..<7,id:\.self){ index in dayCard(index) }
            }
            Divider()
            if let s=g.shift {
                HStack {
                    Text(s.name+"   "+time(g.clock)).bold()
                    Spacer()
                    Text("Shift  "+time(g.elapsed)+" / "+time(g.shiftLimit)+"    •    Rides today: \(g.log.filter{$0.week==g.week && $0.day==g.day}.count)")
                }
                HStack {
                    if let r=g.next {
                        Button("Take ride  •  "+money(r.fare)){run{$0.drive()}}
                            .buttonStyle(PrimaryAction())
                        Text("\(number(r.km,1)) km   •   \(r.wait) min waiting + \(r.minutes) min driving")
                    } else { Text(g.shiftLimit<Rules.limit ? "Not enough energy for another ride." : "There is not enough time for another ride.").foregroundColor(gold) }
                    Spacer()
                    Button("End shift  •  Wait \(g.shiftLimit-g.elapsed) min"){run{$0.finish()}}
                }
            }
            HStack {
                if g.shift==nil {
                    if let s=g.plan[g.day].shift {
                        Button("Start today's shift"){run{$0.startToday()}}
                            .buttonStyle(PrimaryAction())
                        Text(time(s.start*60)+" – "+time(s.start*60+s.availableMinutes(energy:g.energy)))
                    } else { Text("Today is a day off. Simulate day to rest.") }
                }
                Spacer()
                Button("Simulate day"){run{$0.simulateDay()}}
                Button("Simulate week"){run{$0.simulateWeek()}}
            }
        }
    }
    @ViewBuilder var actions:some View {
        if g.done {
            HStack {
                Text("Month complete").font(.title2.bold())
                Spacer()
                Text("Net profit  "+money(g.net)).foregroundColor(gold).bold()
                if saved {
                    Button("New game"){g.reset();notice="";saved=false;saveError=nil}
                } else {
                    Button("Retry save"){saveResult()}
                    Button("New game without saving"){g.reset();notice="";saveError=nil}
                }
            }
            if let error=saveError {
                Text("Could not save or verify result: "+error).foregroundColor(.orange)
            }
            if let result=Result(g) {
                Text(saved ? "Result saved and verified" : "Result file").font(.headline)
                Text(result.file(in:Result.folder).path).font(.callout).textSelection(.enabled)
            }
        } else { planner }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:10){
            HStack {
                Text("TAXI").font(.title.bold().italic()).foregroundColor(.black).padding(7).background(gold,in:RoundedRectangle(cornerRadius:6))
                Text(g.done ? "Monthly summary" : "Week \(g.week) of 4  ·  "+Game.days[g.day]).font(.title.bold())
                Spacer()
                Text(g.season.name).font(.headline)
                Text(g.done ? "\(g.finishedShifts) shifts" : "Planned  \(g.planned) / 5    ·    Worked  \(g.worked)")
                Divider().frame(height:22)
                Text("Energy  \(Int(ceil(g.energy)))%")
                ProgressView(value:g.energy,total:100).frame(width:48).tint(gold)
                Text("Long-term fatigue  "+number(g.fatigue,2))
            }
            VStack(alignment:.leading,spacing:12){actions}.frame(maxWidth:.infinity,minHeight:104,alignment:.leading).padding(10).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:12))
            if !notice.isEmpty { Text(notice).foregroundColor(gold).font(.callout) }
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
            }.frame(minHeight:78)
            HStack {
                Text("Own car   •   8 L/100 km at 6.50 PLN/L   •   Corporation fee: 10%   •   Fictional rates").foregroundStyle(.secondary)
                Spacer()
                Button("Weather info"){showSource.toggle()}
                    .popover(isPresented:$showSource){
                        VStack(alignment:.leading,spacing:10){
                            Text("Weather data").font(.headline)
                            Text("Gdańsk-Świbno, 2016–2025. Historical observations. Forecasts are simulated for this game. Game prices and travel times are fictional.")
                            Text(Weather.credits).font(.callout).foregroundStyle(.secondary)
                        }.fixedSize(horizontal:false,vertical:true).frame(width:380).padding()
                    }
            }
        }.monospacedDigit().padding(16).frame(minWidth:960,idealWidth:1020,minHeight:660,idealHeight:760).background(Color(red:0.075,green:0.095,blue:0.13))
    }
}
