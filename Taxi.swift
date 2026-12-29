import SwiftUI
func number(_ x:Double,_ digits:Int=2)->String { String(format:"%.*f",digits,x) }
func money(_ x:Int)->String { number(Double(x)/100)+" PLN" }
func time(_ x:Int)->String { String(format:"%02d:%02d",x/60,x%60) }
let gold=Color(red:1,green:0.76,blue:0.16)
@main struct Taxi:App {
    var body: some Scene {
        Window("Taxi Simulator • 0.25 PREVIEW",id:"taxi"){ Dashboard().preferredColorScheme(.dark) }.defaultSize(width:1080,height:765)
    }
}
private struct PrimaryAction:ButtonStyle {
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.fontWeight(.semibold).foregroundStyle(.black)
            .padding(.horizontal,18).padding(.vertical,8)
            .background(gold.opacity(configuration.isPressed ? 0.8 : 1),in:RoundedRectangle(cornerRadius:7))
    }
}
struct Dashboard:View {
    @State var g=Game()
    @State private var showSource=false
    @State private var saveError:String?
    @State private var saved=false
    @State private var notice=""

    @State private var finalResult:Result?
    @State private var scores=[Score]()
    @State private var rankingLevel=Vehicle.easy
    @State private var history=0
    @State private var rankingError=false

    func restart(){
        g.reset()
        finalResult=nil
        notice=""
        saved=false
        saveError=nil
        scores=[]
        rankingError=false
        history=0
    }

    func saveResult(){
        guard let result=finalResult else { return }
        do {
            try result.save(in: Result.folder)
            saved=true
            do { scores=try Score.load(in:Result.folder) }
            catch { rankingError=true }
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
        if g.done && finalResult==nil {
            finalResult=Result(g)
            rankingLevel=g.vehicle
            history=1
            saveResult()
        }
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
            Text(value.vehicleCostGrosz.map { number(Double($0)/100) } ?? "–")
            Text(value.afterVehicleGrosz.map { number(Double($0)/100) } ?? "–")
            Text("\(Int(ceil(value.endEnergyPercent)))%")
            Text(number(value.endFatigue,1)+"%")
            if let costs=value.living {
                Text(number(Double(costs.housingGrosz)/100))
                Text(number(Double(costs.foodGrosz)/100))
                Text(number(Double(costs.entertainmentGrosz)/100))
                Text(number(Double(costs.totalLivingCostsGrosz)/100)).bold()
                Text(number(Double(costs.disposableBalanceGrosz)/100)).foregroundStyle(gold)
            }
        }
    }
    func report(_ mode:Int) -> some View {
        let monthly=g.months
        return ScrollView(.horizontal) {
            Grid(alignment:.trailing,horizontalSpacing:5,verticalSpacing:3){
                GridRow {
                    Text("Period").gridColumnAlignment(.leading)
                    Text("Rides")
                    Text("Hours")
                    Text("Km")
                    Text("Revenue")
                    Text("Fuel")
                    Text("Corp. fee")
                    Text("Taxi net")
                    Text("Car")
                    Text("After car")
                    Text("Energy")
                    Text("Fatigue")
                    Text("Housing")
                    Text("Food")
                    Text("Leisure")
                    Text("Living")
                    Text("Disposable")
                }.foregroundStyle(.secondary)
                if mode==1 {
                    ForEach(monthly.indices,id:\.self) { i in
                        row(String(Season.monthName(i+1).prefix(3)),monthly[i])
                    }
                } else if mode==2 {
                    ForEach(g.weeks.indices,id:\.self) { i in row("W\(i+1)",g.weeks[i]) }
                } else {
                    if !g.done { row("W\(g.week)",g.current) }
                    row(String(Season.monthName(g.monthIndex+1).prefix(3)),g.month)
                    row("Year",g.year).bold()
                }
            }.font(.system(size:11)).lineLimit(1).fixedSize()
        }.fixedSize(horizontal:false,vertical:true)
    }

    func meter(_ name:String,_ value:Double,_ tint:Color) -> some View {
        VStack(spacing:5) {
            HStack {
                Text(name)
                Spacer()
                Text(number(value)+"%").bold().foregroundStyle(tint)
            }
            ProgressView(value:value,total:100).tint(tint)
        }
    }

    func tierButton(_ title:String, _ field:WritableKeyPath<Lifestyle,Tier>?, _ tier:Tier) -> some View {
        let food=field == \Lifestyle.food
        let selected=field.map {g.lifestyle[keyPath:$0]} ?? g.housing
        let price=field == nil ? tier.housingPlan.grosz : (food ? tier.foodPlan.grosz : tier.entertainmentPlan.grosz)
        let unit=field == nil ? "per game month":"per day"
        let hint=field == nil ? "Sleep quality affects overnight energy and fatigue relief. Choose before each month starts." : (food ? "Base energy restored after work":"Fatigue relief after work and on days off")
        let active = selected == tier
        let amount = String(price/100)
        let background:Color = active ? gold : Color.white.opacity(0.10)
        return Button {
            guard let field else {g.setHousing(tier);return}
            var choice=g.lifestyle
            choice[keyPath:field]=tier
            g.setLifestyle(choice)
        } label: {
            Text(amount).bold().frame(maxWidth:.infinity,minHeight:19)
                .foregroundStyle(active ? Color.black : Color.white)
                .background(background,in:RoundedRectangle(cornerRadius:4))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(field == nil ? !g.canSetHousing : !g.canSetLifestyle)
         .accessibilityLabel("\(title) \(tier.rawValue) \(amount) PLN \(unit)")
         .accessibilityValue(active ? "Selected":"")
         .help(tier.rawValue+" · "+hint)
    }

    func tierRow(_ title:String, _ field:WritableKeyPath<Lifestyle,Tier>) -> some View {
        let food=field == \Lifestyle.food
        let selected=g.lifestyle[keyPath:field]
        return VStack(spacing:2) {
            HStack {
                Text(title).bold()
                Spacer()
                Text(food ? "+\(Int(selected.foodPlan.energy)) base sleep" :
                        "\(Int(selected.entertainmentPlan.relief*100))% relief")
                    .foregroundStyle(.mint)
            }.font(.caption)
            HStack(spacing:4) {
                ForEach(Tier.allCases,id:\.self) { tier in
                    tierButton(title,field,tier)
                }
            }.font(.callout)
        }
    }

    var housingRow:some View {
        VStack(spacing:2) {
            HStack {
                Text("Housing · PLN/mo").bold()
                if !g.canSetHousing { Image(systemName:"lock.fill") }
                Spacer()
                Text(number(100*g.housing.housingPlan.quality,g.housing == .standard ? 1:0)+"% sleep").foregroundStyle(.mint)
            }.font(.caption)
            HStack(spacing:4) {
                ForEach(Tier.allCases,id:\.self) { tier in
                    tierButton("Housing",nil,tier)
                }
            }.font(.callout)
        }
    }

    var player:some View {
        VStack(alignment:.leading,spacing:2) {
            HStack {
                Label("Player",systemImage:"person.fill").font(.headline)
                Spacer()
                if !g.done { Text(g.canSetLifestyle ? "Week \(g.week) · Edit" : "Week \(g.week) · Locked").font(.caption) }
            }
            meter("Energy",g.energy,gold)
            meter("Long-term fatigue",g.fatigue,.orange)
            Divider()
            if !g.done {
                HStack {
                    Text("Est. sleep recovery").font(.callout)
                    Spacer()
                    Text("+"+number(Rules.sleepRecovery(g.fatigue,food:g.lifestyle.food,housing:g.housing))).bold().foregroundStyle(.mint)
                }
                housingRow
                Text("Daily budget · PLN").font(.caption.bold()).foregroundStyle(.secondary)
                tierRow("Food", \.food)
                tierRow("Entertainment", \.entertainment)
            } else {
                Text("Year complete").font(.headline)
                Text("\(g.finishedShifts) shifts   ·   "+time(g.totalMinutes)+" h")
            }
            Spacer(minLength:0)
            if let costs=g.month.living {
                Divider()
                Text("Living costs · \(costs.closedDays)/\(g.monthDays) days").font(.callout.bold())
                Text(money(costs.totalLivingCostsGrosz)+" of "+String(g.plannedCosts/100)+" PLN planned").font(.caption)
                HStack {
                    Text("Month").font(.callout)
                    Spacer()
                    Text(money(costs.disposableBalanceGrosz)).bold()
                }
                HStack {
                    Text("Year")
                    Spacer()
                    Text(money(g.year.living!.disposableBalanceGrosz)).bold().foregroundStyle(gold)
                }
            }
        }.padding(.horizontal,12).padding(.vertical,8).frame(width:216,alignment:.topLeading)
         .background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:12))
    }

    func slot(_ index:Int,_ choice:Choice) -> some View {
        let selected=g.plan[index]==choice
        let enabled=g.canPlan(choice,on:index)
        return Button {g.setPlan(choice,on:index)} label:{
            Image(systemName:selected ? "checkmark.circle.fill":"circle")
                .font(.system(size:14,weight:.medium))
                .foregroundColor(selected ? gold : .white.opacity(enabled ? 0.53 : 0.16))
                .frame(width:53,height:21)
                .background(selected ? gold.opacity(0.12) : .clear,in:RoundedRectangle(cornerRadius:5))
                .contentShape(Rectangle())
        }.buttonStyle(.plain)
         .accessibilityLabel(Game.days[index]+" "+choice.rawValue)
         .accessibilityValue(selected ? "Selected" : "")
         .disabled(!enabled)
    }

    func dayRow(_ i:Int) -> some View {
        let weather=g.shownWeather(i)
        let current=i==g.day
        return GridRow {
            HStack(spacing:4) {
                Text(String(Game.days[i].prefix(3))).fontWeight(current ? .bold : .regular)
                if current { Text("Today").font(.caption2.bold()) }
                if !g.editable(i) { Image(systemName:"lock.fill").font(.caption2) }
            }.frame(width:76,alignment:.leading).foregroundColor(current ? gold : .white).gridColumnAlignment(.leading)
            slot(i,.morning)
            slot(i,.evening)
            slot(i,.off)
            HStack(spacing:5) {
                Image(systemName:weather.symbol).frame(width:18)
                Text(weather.rawValue)
            }.frame(width:63,alignment:.leading).gridColumnAlignment(.leading)
             .help(i>g.day ? "Forecast" : "Actual weather")
            Text(g.shownDemand(i)).font(.caption.monospacedDigit())
                .foregroundColor(current ? gold : .secondary)
        }.lineLimit(1).opacity(i<g.day ? 0.72 : 1)
    }

    var planner:some View {
        VStack(spacing:6){
            HStack {
                Label("Work",systemImage:"calendar").font(.headline)
                Spacer()
                Text("Planned  \(g.planned) / 5    ·    Worked  \(g.worked)").foregroundStyle(.secondary)
            }
            Grid(horizontalSpacing:5,verticalSpacing:2) {
                GridRow {
                    Text("Day")
                    Text("Morning")
                    Text("Evening")
                    Text("Day off")
                    Text("Weather")
                    Text("Demand")
                }.font(.callout.bold()).foregroundStyle(.secondary)
                ForEach(0..<7,id:\.self){i in dayRow(i)}
            }
            Divider()
            HStack {
                Spacer()
                Button("Simulate day"){run{$0.simulateDay()}}
                Button("Simulate week"){run{$0.simulateWeek()}}
            }.controlSize(.small)
        }.padding(.horizontal,10).padding(.vertical,10).frame(width:410)
         .background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:12))
    }

    var restTitle:String {
        if g.day < 6 { return "Rest & next day" }
        return g.week == 52 ? "Finish year" : "Rest & start next week"
    }

    var rides:some View {
        VStack(spacing:7) {
            Label("Rides",systemImage:"car.fill").font(.headline)
            Spacer(minLength:0)
            if g.shift != nil {
                let batch=g.seed
                ForEach(Array(g.offers.enumerated()),id:\.offset) { i,r in
                    let allowed=g.canDrive(i)
                    Button { run{$0.drive(i,batch:batch)} } label: {
                        HStack(spacing:6) {
                            VStack(alignment:.leading,spacing:2) {
                                Text("\(r.time) min total · "+number(r.km,1)+" km").bold()
                                Text("Includes \(r.wait) min wait").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer(minLength:0)
                            VStack(alignment:.trailing,spacing:2) {
                                Text(money(r.fare)).bold()
                                Text(allowed ? "Drive →" : "Won’t fit").font(.caption.bold())
                                    .foregroundColor(allowed ? gold : .secondary)
                            }
                        }.font(.callout).padding(.horizontal,9).padding(.vertical,6)
                         .background(allowed ? gold.opacity(0.13) : Color.gray.opacity(0.1),in:RoundedRectangle(cornerRadius:7))
                         .contentShape(Rectangle())
                    }.buttonStyle(.plain).disabled(!allowed)
                     .keyboardShortcut(i==g.firstAvailable ? KeyboardShortcut(.return,modifiers:.command) : nil)
                     .help(allowed ? "Drive this ride" : "Not enough remaining time or energy")
                }
                Button("End shift  ·  Wait \(g.shiftLimit-g.elapsed) min"){run{$0.finish()}}
            } else if let s=g.plan[g.day].shift {
                Text(s.name).font(.title3.bold())
                Text(time(s.start*60)+" – "+time(s.start*60+s.availableMinutes(energy:g.energy)))
                Button("Start today's shift"){run{$0.startToday()}}
                    .buttonStyle(PrimaryAction()).keyboardShortcut(.return,modifiers:.command)
                    .help("Start today's shift (⌘ Return)")
            } else {
                Text("Day off").font(.title3.bold())
                Button(restTitle){run{$0.simulateDay()}}
                    .buttonStyle(PrimaryAction()).keyboardShortcut(.return,modifiers:.command)
                if g.day < 6 && g.plan[g.day...].allSatisfy({$0 == .off}) {
                    Button(g.week == 52 ? "Finish year" : "Finish week"){run{$0.simulateWeek()}}
                    Text("Rest for all remaining days this week.").font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength:0)
        }.multilineTextAlignment(.center).padding(10)
         .frame(maxWidth:.infinity,minHeight:266)
         .background(gold.opacity(0.055),in:RoundedRectangle(cornerRadius:12))
    }

    func vehicleTerms(_ option:Vehicle) -> String {
        switch option {
        case .easy: return "Own car"
        case .medium: return "Rent \(Vehicle.rentalGrosz/100)/shift"
        case .hard: return "Loan \(Vehicle.installmentGrosz/100)/mo"
        }
    }

    var header:some View {
        HStack {
            HStack(spacing:9) {
                Text("TAXI").font(.title2.bold().italic()).foregroundColor(.black).padding(6).background(gold,in:RoundedRectangle(cornerRadius:6))
                VStack(alignment:.leading,spacing:2) {
                    Text(g.done ? "Year summary" : Game.days[g.day]).font(.title3.bold())
                    Text(Season.monthName(g.monthIndex+1)+"  \(g.monthIndex+1)/12 · W\(g.week)/52").font(.caption.bold())
                    Text("Game calendar · 4/4/5 weeks").font(.caption2).foregroundStyle(.secondary)
                }
            }.frame(width:225,alignment:.leading)
            VStack(spacing:1) {
                if g.canSetVehicle {
                    HStack(spacing:5) {
                        ForEach(Vehicle.allCases,id:\.self) { option in
                            Button { g.setVehicle(option) } label: {
                                Text(option.rawValue+" · "+vehicleTerms(option))
                                    .font(.caption.bold()).padding(.vertical,5).padding(.horizontal,7)
                                    .foregroundColor(g.vehicle == option ? .black : .primary)
                                    .background(g.vehicle == option ? gold : Color.gray.opacity(0.25),in:RoundedRectangle(cornerRadius:5))
                            }.buttonStyle(.plain).accessibilityValue(g.vehicle == option ? "Selected":"")
                        }
                    }
                } else {
                    Label(g.vehicle.rawValue+" · "+vehicleTerms(g.vehicle),systemImage:"lock.fill").bold()
                }
                Text(g.vehicle.profile.model+" · "+g.vehicle.profile.tariff+" fare")
                    .font(.callout.bold()).foregroundStyle(gold)
                Text("Car / month · "+money(g.month.vehicleCostGrosz ?? 0)+" accrued · "+money(g.plannedVehicleGrosz)+" planned")
                    .font(.caption).foregroundStyle(.secondary)
            }.frame(maxWidth:.infinity)
            VStack(alignment:.trailing,spacing:1) {
                if !g.done {
                    Text("Demand \(g.todayDemand)%"+(g.todaySurge>0 ? "  ·  Surge +\(g.todaySurge)%" : ""))
                        .font(.caption.bold()).foregroundStyle(gold)
                }
                if let s=g.shift {
                    Text(s.name+"   "+time(g.clock)).bold()
                    Text(time(g.elapsed)+" / "+time(g.shiftLimit)+"   ·   Rides today: \(g.log.filter{$0.week==g.week && $0.day==g.day}.count)").font(.callout)
                } else if !g.done {
                    Text("Today's weather").foregroundStyle(.secondary).font(.callout)
                    Label(g.today.weather.rawValue,systemImage:g.today.weather.symbol).bold()
                }
            }.frame(width:250,alignment:.trailing)
        }.frame(height:52)
    }
    @ViewBuilder var actions:some View {
        if g.done {
            HStack {
                Text("Year complete").font(.title2.bold())
                Spacer()

                if saved {
                    Button("New game"){restart()}
                } else {
                    Button("Retry save"){saveResult()}
                    Button("New game without saving"){restart()}
                }
            }
            if let error=saveError {
                Text("Could not save or verify result: "+error).foregroundColor(.orange)
            }
            if let result=finalResult {
                Text(saved ? "Result saved and verified" : "Result file").font(.headline)
                Text(result.file(in:Result.folder).path).font(.caption).textSelection(.enabled)
            }
            if saved {
                HStack {
                    Text("Local top 10 · Year balance").bold()
                    Picker("Level",selection:$rankingLevel) {
                        ForEach(Vehicle.allCases,id:\.self) { level in Text(level.rawValue).tag(level) }
                    }.labelsHidden().pickerStyle(.segmented).frame(width:235)
                }
                let leaders=Score.top(scores,for:rankingLevel)
                if rankingError { Text("Could not read local results.") }
                else if leaders.isEmpty { Text("No completed years for this level.") }
                LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:3) {
                    ForEach(Array(leaders.enumerated()),id:\.element.id) { index,score in
                        HStack {
                            Text("#\(index+1)")
                            Text(score.date,format:.dateTime.year().month().day())
                            Spacer()
                            Text(money(score.balance)).bold()
                        }.font(.caption).foregroundColor(score.id==g.id ? gold : .primary)
                            .padding(.horizontal,4)
                    }
                }
            }
        }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:7){
            header
            HStack(alignment:.top,spacing:10) {
                player
                if g.done {
                    VStack(alignment:.leading,spacing:10){actions}
                        .frame(maxWidth:.infinity,alignment:.leading).padding(14)
                        .background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:12))
                } else {
                    rides
                    planner
                }
            }.fixedSize(horizontal:false,vertical:true)
            if !notice.isEmpty { Text(notice).foregroundColor(gold).font(.callout) }
            report(0)
            Divider()
            HStack {
                Picker("History",selection:$history) {
                    Text("Ride log").tag(0)
                    Text("Months (\(g.months.count))").tag(1)
                    Text("Weeks (\(g.weeks.count))").tag(2)
                }.labelsHidden().pickerStyle(.segmented).frame(width:310)
                Spacer()
                Text("PLN · Completed periods · Energy and fatigue at close").font(.caption).foregroundStyle(.secondary)
            }
            if history != 0 {
                ScrollView(.vertical) { report(history) }.frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
            Table(Array(g.log.reversed())){
                TableColumn("#"){e in Text(String(e.id))}.width(40)
                TableColumn("Day"){e in Text("W\(e.week) · "+Game.days[e.day].prefix(3))}.width(64)
                TableColumn("End"){e in Text(time(e.end))}.width(64)
                TableColumn("Wait"){e in Text("\(e.ride.wait) min")}.width(64)
                TableColumn("Drive"){e in Text("\(e.ride.minutes) min")}.width(64)
                TableColumn("Distance"){e in Text(number(e.ride.km,1)+" km")}.width(min:78,ideal:96)
                TableColumn("Fare"){e in Text(money(e.ride.fare))}.width(min:78,ideal:96)
                TableColumn("Corp. fee"){e in Text(money(e.ride.fee))}.width(min:78,ideal:96)
                TableColumn("Fuel"){e in Text(money(e.ride.fuel))}.width(min:78,ideal:96)
            }.frame(minHeight:60)
            }
            HStack {
                Text("8 L/100 km at 6.50 PLN/L   •   Corporation fee: 10%   •   Fictional rates").foregroundStyle(.secondary)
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
        }.monospacedDigit().padding(.horizontal,16).padding(.vertical,10).frame(minWidth:960,idealWidth:1080,minHeight:660,idealHeight:765).background(Color(red:0.075,green:0.095,blue:0.13))
    }
}
