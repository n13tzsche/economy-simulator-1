import SwiftUI
func number(_ x:Double,_ digits:Int=2)->String { String(format:"%.*f",digits,x) }
func money(_ x:Int)->String { number(Double(x)/100)+" PLN" }
func time(_ x:Int)->String { String(format:"%02d:%02d",x/60,x%60) }
let gold=Color(red:1,green:0.76,blue:0.16)

enum AppConfig {
    static var testMode: Bool {
        ProcessInfo.processInfo.arguments.contains("--test-mode") ||
        ProcessInfo.processInfo.environment["TAXI_TEST_MODE"] == "1"
    }
}

@main struct Taxi:App {
    var body: some Scene {
        Window("Taxi Simulator • 0.26 PREVIEW",id:"taxi"){ Dashboard().preferredColorScheme(.dark) }
            .defaultSize(width:1180,height:780)
    }
}

private struct PrimaryAction:ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.fontWeight(.semibold).foregroundStyle(.black)
            .padding(.horizontal,16).padding(.vertical,7)
            .background(gold.opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4),in:RoundedRectangle(cornerRadius:7))
    }
}

private struct EndDayAction:ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.fontWeight(.semibold).foregroundStyle(.white.opacity(isEnabled ? 1 : 0.45))
            .frame(maxWidth:.infinity)
            .padding(.horizontal,12).padding(.vertical,6)
            .background(Color.white.opacity(isEnabled ? (configuration.isPressed ? 0.22 : 0.14) : 0.06),in:RoundedRectangle(cornerRadius:7))
            .overlay(RoundedRectangle(cornerRadius:7).stroke(gold.opacity(isEnabled ? 0.55 : 0.2),lineWidth:1))
    }
}

private struct SkipAction:ButtonStyle {
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.fontWeight(.semibold).foregroundStyle(.black)
            .padding(.horizontal,12).padding(.vertical,4)
            .background(gold.opacity(configuration.isPressed ? 0.8 : 1),in:RoundedRectangle(cornerRadius:5))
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

    @State private var weekSim=WeekSimulation(testMode:AppConfig.testMode)
    @State private var simTask:Task<Void,Never>?
    @State private var cooldownActive=false
    @State private var cooldownTask:Task<Void,Never>?

    var busy:Bool { weekSim.isSimulating }
    var simLocked:Bool { busy || cooldownActive }
    var now:Double { ProcessInfo.processInfo.systemUptime }

    func armCooldown(){
        guard weekSim.cooldownSeconds > 0 else { return }
        cooldownActive=true
        cooldownTask?.cancel()
        let delay=UInt64((weekSim.cooldownSeconds*1_000_000_000).rounded())
        cooldownTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds:delay)
            guard !Task.isCancelled else { return }
            cooldownActive=false
            cooldownTask=nil
        }
    }

    func cancelSimulation(){
        simTask?.cancel()
        simTask=nil
        cooldownTask?.cancel()
        cooldownTask=nil
        cooldownActive=false
        weekSim.cancel()
    }

    func restart(){
        cancelSimulation()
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
        guard !weekSim.isSimulating else { return }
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

    func startWeekSimulation(){
        switch weekSim.begin(canSimulate:!g.done,now:now) {
        case .ignored:
            return
        case .immediate:
            run{$0.simulateWeek()}
        case .waiting(let token):
            simTask?.cancel()
            simTask = Task { @MainActor in
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds:1_000_000_000)
                    guard !Task.isCancelled else { return }
                    if weekSim.tick(token:token,now:now) {
                        simTask=nil
                        armCooldown()
                        run{$0.simulateWeek()}
                        return
                    }
                }
            }
        }
    }

    func skipWeekSimulation(){
        guard weekSim.skip(now:now) else { return }
        simTask?.cancel()
        simTask=nil
        armCooldown()
        run{$0.simulateWeek()}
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

    var dailyReport:some View {
        let days=Array(g.dailySummaries.reversed())
        return Group {
            if days.isEmpty {
                VStack {
                    Spacer(minLength:0)
                    Text("No completed rides yet. Start a shift and complete rides to see daily totals.")
                        .font(.callout).foregroundStyle(.secondary)
                    Spacer(minLength:0)
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                ScrollView(.vertical) {
                    ScrollView(.horizontal) {
                        Grid(alignment:.trailing,horizontalSpacing:10,verticalSpacing:4) {
                            GridRow {
                                Text("Day").gridColumnAlignment(.leading)
                                Text("Rides")
                                Text("Ride time")
                                Text("Km")
                                Text("Revenue")
                                Text("Fuel")
                                Text("Corp. fee")
                                Text("Taxi net")
                            }.font(.caption.bold()).foregroundStyle(.secondary)
                            ForEach(days) { d in
                                GridRow {
                                    Text("W\(d.week) · \(Game.days[d.day].prefix(3))").gridColumnAlignment(.leading)
                                    Text(String(d.rides))
                                    Text(time(d.minutes))
                                        .help("Wait \(time(d.waitMinutes)) · Drive \(time(d.driveMinutes))")
                                    Text(number(Double(d.distanceTenthsKm)/10,1))
                                    Text(number(Double(d.revenueGrosz)/100))
                                    Text(number(Double(d.fuelGrosz)/100))
                                    Text(number(Double(d.feesGrosz)/100))
                                    Text(number(Double(d.netGrosz)/100)).bold().foregroundStyle(gold)
                                }.font(.system(size:11))
                            }
                        }.lineLimit(1).fixedSize().padding(.trailing,4)
                    }
                    .frame(maxWidth:.infinity,alignment:.leading)
                }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
            }
        }
    }

    func meter(_ name:String,_ value:Double,_ tint:Color,_ label:String?=nil) -> some View {
        VStack(spacing:3) {
            HStack(spacing:4) {
                Text(name).font(.caption)
                Spacer(minLength:2)
                Text(number(value)+"%").font(.caption.bold()).foregroundStyle(tint)
            }
            ProgressView(value:value,total:100).tint(tint)
        }
        .accessibilityLabel(label ?? name)
        .accessibilityValue(number(value)+"%")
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
        let enabled = !busy && (field == nil ? g.canSetHousing : g.canSetLifestyle)
        return Button {
            guard !busy else { return }
            guard let field else {g.setHousing(tier);return}
            var choice=g.lifestyle
            choice[keyPath:field]=tier
            g.setLifestyle(choice)
        } label: {
            Text(amount).bold().frame(maxWidth:.infinity,minHeight:20)
                .foregroundStyle(active ? Color.black : Color.white)
                .background(background,in:RoundedRectangle(cornerRadius:4))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(!enabled)
         .accessibilityLabel("\(title) \(tier.rawValue) \(amount) PLN \(unit)")
         .accessibilityValue(active ? "Selected":"")
         .help(tier.rawValue+" · "+hint)
    }

    func tierColumn(_ title:String, _ field:WritableKeyPath<Lifestyle,Tier>) -> some View {
        let food=field == \Lifestyle.food
        let selected=g.lifestyle[keyPath:field]
        return VStack(alignment:.leading,spacing:3) {
            HStack(spacing:4) {
                Text(title).bold()
                Spacer(minLength:2)
                Text(food ? "+\(Int(selected.foodPlan.energy))" : "\(Int(selected.entertainmentPlan.relief*100))%")
                    .foregroundStyle(.mint)
            }.font(.caption)
            HStack(spacing:4) {
                ForEach(Tier.allCases,id:\.self) { tier in
                    tierButton(title,field,tier)
                }
            }.font(.caption)
        }
    }

    var housingRow:some View {
        VStack(alignment:.leading,spacing:3) {
            HStack {
                Text("Housing · PLN/mo").bold()
                if !g.canSetHousing { Image(systemName:"lock.fill").font(.caption2) }
                Spacer()
                Text(number(100*g.housing.housingPlan.quality,g.housing == .standard ? 1:0)+"% sleep").foregroundStyle(.mint)
            }.font(.caption)
            HStack(spacing:4) {
                ForEach(Tier.allCases,id:\.self) { tier in
                    tierButton("Housing",nil,tier)
                }
            }.font(.caption)
        }
    }

    func player(width:CGFloat) -> some View {
        let compact = width < 380
        return VStack(alignment:.leading,spacing:6) {
            HStack {
                Label("Player",systemImage:"person.fill").font(.headline)
                Spacer()
                if !g.done {
                    Text(g.canSetLifestyle ? "Week \(g.week) · Edit" : "Week \(g.week) · Locked")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            HStack(spacing:10) {
                meter("Energy",g.energy,gold)
                meter(compact ? "Fatigue" : "Long-term fatigue",g.fatigue,.orange,"Long-term fatigue")
            }
            Divider()
            if !g.done {
                HStack {
                    Text("Est. sleep recovery").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Text("+"+number(Rules.sleepRecovery(g.fatigue,food:g.lifestyle.food,housing:g.housing)))
                        .font(.caption.bold()).foregroundStyle(.mint)
                }
                housingRow
                Text("Daily budget · PLN (sleep / relief)").font(.caption2.bold()).foregroundStyle(.secondary)
                HStack(spacing:8) {
                    tierColumn("Food", \.food)
                    tierColumn("Entertainment", \.entertainment)
                }
            } else {
                Text("Year complete").font(.headline)
                Text("\(g.finishedShifts) shifts   ·   "+time(g.totalMinutes)+" h").font(.callout)
            }
            Spacer(minLength:0)
            if let costs=g.month.living {
                Divider()
                HStack {
                    Text("Living · \(costs.closedDays)/\(g.monthDays)d").font(.caption.bold())
                    Spacer()
                    Text(money(costs.totalLivingCostsGrosz)+" / \(g.plannedCosts/100) PLN")
                        .font(.caption).foregroundStyle(.secondary)
                }
                HStack(spacing:12) {
                    HStack(spacing:4) {
                        Text("Month").font(.caption).foregroundStyle(.secondary)
                        Spacer(minLength:2)
                        Text(money(costs.disposableBalanceGrosz)).font(.caption.bold())
                    }
                    HStack(spacing:4) {
                        Text("Year").font(.caption).foregroundStyle(.secondary)
                        Spacer(minLength:2)
                        Text(money(g.year.living!.disposableBalanceGrosz)).font(.caption.bold()).foregroundStyle(gold)
                    }
                }
            }
        }
        .padding(.horizontal,compact ? 8 : 10).padding(.vertical,10)
        .frame(minWidth:width,maxWidth:width,maxHeight:.infinity,alignment:.topLeading)
        .background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:12))
    }

    func slot(_ index:Int,_ choice:Choice,_ width:CGFloat) -> some View {
        let selected=g.plan[index]==choice
        let enabled = !busy && g.canPlan(choice,on:index)
        return Button {
            guard !busy else { return }
            g.setPlan(choice,on:index)
        } label:{
            Image(systemName:selected ? "checkmark.circle.fill":"circle")
                .font(.system(size:14,weight:.medium))
                .foregroundColor(selected ? gold : .white.opacity(enabled ? 0.53 : 0.16))
                .frame(width:width,height:21)
                .background(selected ? gold.opacity(0.12) : .clear,in:RoundedRectangle(cornerRadius:5))
                .contentShape(Rectangle())
        }.buttonStyle(.plain)
         .accessibilityLabel(Game.days[index]+" "+choice.rawValue)
         .accessibilityValue(selected ? "Selected" : "")
         .disabled(!enabled)
    }

    func dayRow(_ i:Int, compact:Bool) -> some View {
        let weather=g.shownWeather(i)
        let current=i==g.day
        let slotW:CGFloat = compact ? 40 : 53
        return GridRow {
            HStack(spacing:3) {
                Text(String(Game.days[i].prefix(3))).fontWeight(current ? .bold : .regular)
                if current { Text("Today").font(.caption2.bold()) }
                if !g.editable(i) { Image(systemName:"lock.fill").font(.caption2) }
            }.frame(width:compact ? 72 : 76,alignment:.leading)
             .foregroundColor(current ? gold : .white).gridColumnAlignment(.leading)
            slot(i,.morning,slotW)
            slot(i,.evening,slotW)
            slot(i,.off,slotW)
            HStack(spacing:4) {
                Image(systemName:weather.symbol).frame(width:compact ? 14 : 18)
                Text(weather.rawValue)
            }.frame(width:compact ? 50 : 63,alignment:.leading).gridColumnAlignment(.leading)
             .help(i>g.day ? "Forecast" : "Actual weather")
            Text(g.shownDemand(i)).font(.caption.monospacedDigit())
                .foregroundColor(current ? gold : .secondary)
        }.font(compact ? .caption : .callout).lineLimit(1).opacity(i<g.day ? 0.72 : 1)
    }

    func planner(width:CGFloat) -> some View {
        let compact = width < 380
        return VStack(alignment:.leading,spacing:6){
            HStack {
                Label("Weekly Calendar",systemImage:"calendar").font(.headline)
                Spacer()
                Text("Planned \(g.planned)/5 · Worked \(g.worked)")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Grid(horizontalSpacing:compact ? 3 : 5,verticalSpacing:2) {
                GridRow {
                    Text("Day").gridColumnAlignment(.leading)
                    Text("Morning")
                    Text("Evening")
                    Text("Day off")
                    Text("Weather").gridColumnAlignment(.leading)
                    Text("Demand")
                }.font(compact ? .caption.bold() : .callout.bold()).foregroundStyle(.secondary)
                ForEach(0..<7,id:\.self){i in dayRow(i,compact:compact)}
            }
            Spacer(minLength:0)
            Divider()
            HStack(spacing:compact ? 6 : 8) {
                if weekSim.isSimulating {
                    Text(compact ? "Simulating \(weekSim.remainingSeconds)s" : "Simulating · \(weekSim.remainingSeconds) s")
                        .font(.caption.bold()).foregroundStyle(gold).lineLimit(1)
                }
                Spacer(minLength:0)
                Button("Simulate day"){run{$0.simulateDay()}}
                    .disabled(g.done || busy)
                Button("Simulate week"){startWeekSimulation()}
                    .disabled(g.done || simLocked)
            }.controlSize(.small)
        }
        .padding(.horizontal,compact ? 8 : 10).padding(.vertical,10)
        .frame(minWidth:width,maxWidth:width,maxHeight:.infinity,alignment:.topLeading)
        .background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:12))
    }

    var restTitle:String {
        if g.day < 6 { return "Rest & next day" }
        return g.week == 52 ? "Finish year" : "Rest & start next week"
    }

    var rides:some View {
        VStack(spacing:6) {
            HStack {
                Label("Rides",systemImage:"car.fill").font(.headline)
                Spacer()
                Text(g.vehicle.rawValue).font(.caption.bold()).foregroundStyle(.secondary)
            }
            VStack(spacing:4) {
                HStack(spacing:4) {
                    Text(g.vehicle.profile.model).font(.caption.bold())
                    Text("·").foregroundStyle(.secondary)
                    Text("\(g.vehicle.profile.tariff) fare (\(g.vehicle.profile.percent)%)")
                        .font(.caption.bold()).foregroundStyle(gold)
                }.lineLimit(1)
                Button {} label: {
                    Label("Change car / fare · Coming soon",systemImage:"lock.fill")
                        .font(.caption2)
                        .frame(maxWidth:.infinity)
                }
                .buttonStyle(.bordered).controlSize(.mini).disabled(true)
                .accessibilityLabel("Change car or fare, unavailable in 0.26 PREVIEW")
                .help("Mid-year car and fare changes are planned for a future version.")
            }
            .padding(.horizontal,8).padding(.vertical,5)
            .background(.white.opacity(0.05),in:RoundedRectangle(cornerRadius:7))
            Spacer(minLength:0)
            if g.shift != nil {
                let batch=g.seed
                ForEach(Array(g.offers.enumerated()),id:\.offset) { i,r in
                    let allowed = !busy && g.canDrive(i)
                    Button { run{$0.drive(i,batch:batch)} } label: {
                        HStack(spacing:6) {
                            VStack(alignment:.leading,spacing:1) {
                                Text("\(r.time) min · "+number(r.km,1)+" km").bold()
                                Text("Includes \(r.wait) min wait").font(.caption2).foregroundStyle(.secondary)
                            }
                            Spacer(minLength:0)
                            VStack(alignment:.trailing,spacing:1) {
                                Text(money(r.fare)).bold()
                                Text(g.canDrive(i) ? "Drive →" : "Won’t fit").font(.caption2.bold())
                                    .foregroundColor(allowed ? gold : .secondary)
                            }
                        }.font(.caption).padding(.horizontal,8).padding(.vertical,5)
                         .background(allowed ? gold.opacity(0.15) : Color.gray.opacity(0.1),in:RoundedRectangle(cornerRadius:7))
                         .overlay(RoundedRectangle(cornerRadius:7).stroke(allowed ? gold.opacity(0.45) : .clear,lineWidth:1))
                         .contentShape(Rectangle())
                    }.buttonStyle(.plain).disabled(!allowed)
                     .keyboardShortcut(!busy && i==g.firstAvailable ? KeyboardShortcut(.return,modifiers:.command) : nil)
                     .help(g.canDrive(i) ? "Drive this ride" : "Not enough remaining time or energy")
                }
                Button("End day · Wait \(g.shiftLimit-g.elapsed) min"){run{$0.finish()}}
                    .buttonStyle(EndDayAction())
                    .disabled(busy)
                    .help("End today's shift and wait remaining time")
            } else if let s=g.plan[g.day].shift {
                Text(s.name).font(.title3.bold())
                Text(time(s.start*60)+" – "+time(s.start*60+s.availableMinutes(energy:g.energy)))
                    .font(.callout).foregroundStyle(.secondary)
                Button("Start today's shift"){run{$0.startToday()}}
                    .buttonStyle(PrimaryAction())
                    .disabled(busy)
                    .keyboardShortcut(!busy ? KeyboardShortcut(.return,modifiers:.command) : nil)
                    .help("Start today's shift (⌘ Return)")
            } else {
                Text("Day off").font(.title3.bold())
                Button(restTitle){run{$0.simulateDay()}}
                    .buttonStyle(PrimaryAction())
                    .disabled(busy)
                    .keyboardShortcut(!busy ? KeyboardShortcut(.return,modifiers:.command) : nil)
                if g.day < 6 && g.plan[g.day...].allSatisfy({$0 == .off}) {
                    Button(g.week == 52 ? "Finish year" : "Finish week"){startWeekSimulation()}
                        .disabled(simLocked)
                    Text("Rest for all remaining days this week.").font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength:0)
        }.multilineTextAlignment(.center).padding(10)
         .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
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
            VStack(spacing:2) {
                if g.canSetVehicle {
                    HStack(spacing:5) {
                        ForEach(Vehicle.allCases,id:\.self) { option in
                            Button {
                                guard !busy else { return }
                                g.setVehicle(option)
                            } label: {
                                Text(option.rawValue+" · "+vehicleTerms(option))
                                    .font(.caption.bold()).padding(.vertical,5).padding(.horizontal,7)
                                    .foregroundColor(g.vehicle == option ? .black : .primary)
                                    .background(g.vehicle == option ? gold : Color.gray.opacity(0.25),in:RoundedRectangle(cornerRadius:5))
                            }.buttonStyle(.plain).disabled(busy)
                             .accessibilityValue(g.vehicle == option ? "Selected":"")
                        }
                    }
                } else {
                    Label(g.vehicle.rawValue+" · "+vehicleTerms(g.vehicle),systemImage:"lock.fill").bold()
                }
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
            }.frame(width:235,alignment:.trailing)
        }.frame(height:48)
    }

    func mapPanel(width:CGFloat) -> some View {
        VStack(alignment:.leading,spacing:6) {
            HStack {
                Label("Map",systemImage:"map").font(.headline)
                Spacer()
                Text("Static · Reserved").font(.caption).foregroundStyle(.secondary)
            }
            ZStack {
                Canvas { context, size in
                    let gridStep: CGFloat = 28
                    var grid = Path()
                    var x: CGFloat = gridStep
                    while x < size.width {
                        grid.move(to: CGPoint(x: x, y: 0))
                        grid.addLine(to: CGPoint(x: x, y: size.height))
                        x += gridStep
                    }
                    var y: CGFloat = gridStep
                    while y < size.height {
                        grid.move(to: CGPoint(x: 0, y: y))
                        grid.addLine(to: CGPoint(x: size.width, y: y))
                        y += gridStep
                    }
                    context.stroke(grid, with: .color(.white.opacity(0.05)), lineWidth: 1)

                    var roads = Path()
                    roads.move(to: CGPoint(x: 0, y: size.height * 0.32))
                    roads.addLine(to: CGPoint(x: size.width, y: size.height * 0.44))
                    roads.move(to: CGPoint(x: size.width * 0.28, y: 0))
                    roads.addLine(to: CGPoint(x: size.width * 0.42, y: size.height))
                    roads.move(to: CGPoint(x: size.width * 0.68, y: 0))
                    roads.addLine(to: CGPoint(x: size.width * 0.58, y: size.height))
                    context.stroke(roads, with: .color(gold.opacity(0.14)), lineWidth: 1.5)
                }
                .background(Color.black.opacity(0.24),in:RoundedRectangle(cornerRadius:8))
                .overlay(RoundedRectangle(cornerRadius:8).stroke(.white.opacity(0.08),lineWidth:1))

                VStack(spacing:6) {
                    if weekSim.isSimulating {
                        Label("Simulating · \(weekSim.remainingSeconds) s",systemImage:"clock")
                            .font(.callout.bold()).foregroundStyle(gold)
                        Button("Skip"){skipWeekSimulation()}
                            .buttonStyle(SkipAction())
                            .accessibilityLabel("Skip weekly simulation wait")
                            .help("Finish waiting and run the weekly simulation now")
                    } else {
                        Text("Map area reserved").font(.callout.bold())
                        Text("Static placeholder · No live map in 0.26 PREVIEW")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal,12).padding(.vertical,8)
                .background(Color(red:0.075,green:0.095,blue:0.13).opacity(0.88),in:RoundedRectangle(cornerRadius:8))
                .overlay(RoundedRectangle(cornerRadius:8).stroke(.white.opacity(0.10),lineWidth:1))
            }
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            HStack {
                Text(g.done ? "Year complete" : "\(Game.days[g.day]) · \(g.today.weather.rawValue)")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Text(g.done ? "\(g.log.count) rides" : "Demand \(g.todayDemand)%")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(10)
        .frame(minWidth:width,maxWidth:width,maxHeight:.infinity,alignment:.topLeading)
        .background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:12))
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
        GeometryReader { proxy in
            let pad:CGFloat = 12
            let gap:CGFloat = proxy.size.width < 1040 ? 8 : 10
            let contentWidth = max(936, proxy.size.width - pad * 2)
            let sideWidth = min(410, floor((contentWidth - gap * 2 - 248) / 2))

            VStack(alignment:.leading,spacing:6){
                header
                HStack(alignment:.top,spacing:gap) {
                    player(width:sideWidth)
                    if g.done {
                        VStack(alignment:.leading,spacing:10){actions}
                            .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading).padding(14)
                            .background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:12))
                    } else {
                        rides
                        planner(width:sideWidth)
                    }
                }.fixedSize(horizontal:false,vertical:true)
                if !notice.isEmpty { Text(notice).foregroundColor(gold).font(.caption) }
                report(0)
                Divider()
                HStack(alignment:.top,spacing:gap) {
                    VStack(alignment:.leading,spacing:6) {
                        HStack {
                            Picker("History",selection:$history) {
                                Text("Daily (\(g.dailySummaries.count))").tag(0)
                                Text("Months (\(g.months.count))").tag(1)
                                Text("Weeks (\(g.weeks.count))").tag(2)
                            }.labelsHidden().pickerStyle(.segmented).frame(width:310)
                            Spacer()
                            Text(history == 0 ? "PLN · Aggregated completed rides" : "PLN · Completed periods · Closing energy/fatigue")
                                .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        }
                        if history == 0 {
                            dailyReport
                        } else {
                            ScrollView(.vertical) { report(history) }
                                .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
                        }
                    }
                    .padding(10)
                    .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
                    .background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:12))

                    mapPanel(width:sideWidth)
                }
                .frame(maxWidth:.infinity,maxHeight:.infinity)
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
                }.font(.caption)
            }
            .padding(.horizontal,pad).padding(.vertical,8)
            .frame(width:proxy.size.width,height:proxy.size.height,alignment:.topLeading)
        }
        .monospacedDigit()
        .frame(minWidth:960,idealWidth:1180,minHeight:660,idealHeight:780)
        .background(Color(red:0.075,green:0.095,blue:0.13))
        .onDisappear { cancelSimulation() }
    }
}
