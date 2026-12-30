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
        Window("Taxi Simulator • 0.35 PREVIEW",id:"taxi"){ Dashboard().preferredColorScheme(.dark) }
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
    @State private var session=ActiveGameSession()
    @State private var showSource=false
    @State private var showCarMarket=false
    @State private var selectedUpgradeCar:CarModel?
    @State private var showLoanRepayment=false
    @State private var loanPrepayInput=""
    @State private var showNewGameConfirm=false
    @State private var notice=""

    @State private var scores=[Score]()
    @State private var rankingLevel=Vehicle.easy
    @State private var rankingBoard=ScoreBoard.current
    @State private var history=0
    @State private var rankingError=false

    @State private var weekSim=WeekSimulation(testMode:AppConfig.testMode)
    @State private var simTask:Task<Void,Never>?
    @State private var cooldownActive=false
    @State private var cooldownTask:Task<Void,Never>?

    var g:Game { session.game }
    var finalResult:Result? { session.finalResult }
    var saved:Bool { session.finalResultSaved }
    var saveError:String? { session.finalResultSaveError }
    var busy:Bool { weekSim.isSimulating || session.isBlockedByStartup }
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

    func requestNewGame(){
        guard !weekSim.isSimulating else { return }
        if session.requiresConfirmationForNewGame {
            showNewGameConfirm=true
        } else {
            restart(confirmed:true)
        }
    }

    func restart(confirmed:Bool){
        cancelSimulation()
        guard session.startNewGame(confirmed:confirmed) else {
            showNewGameConfirm=false
            return
        }
        showNewGameConfirm=false
        showCarMarket=false
        selectedUpgradeCar=nil
        showLoanRepayment=false
        loanPrepayInput=""
        notice=""
        scores=[]
        rankingBoard = .current
        rankingError=false
        history=0
    }

    func reloadScores(){
        do {
            scores=try Score.load(in:session.resultsFolder)
            rankingError=false
        } catch {
            rankingError=true
        }
    }

    func saveResult(){
        let wasDone=g.done
        if session.retrySaveFinalResult() {
            if g.done && !wasDone {
                rankingLevel=g.vehicle
                rankingBoard = .current
                history=1
            }
            if session.finalResultSaved {
                reloadScores()
            }
        }
    }

    @discardableResult
    func mutateGame(_ action:(inout Game)->Void) -> Bool {
        guard !busy else { return false }
        return session.apply(action)
    }

    func run(_ action:(inout Game)->Void){
        guard !busy else { return }
        let wasDone=g.done
        let count=g.traces.count
        guard session.apply(action) else { return }
        let exhausted=g.traces.dropFirst(count).filter{$0.reason == .exhausted}
        notice=exhausted.isEmpty ? "" : "Energy depleted. Shift ended: " +
            exhausted.map{Game.days[$0.day]+" after "+time($0.minutes)}.joined(separator:", ")
        if g.done && !wasDone {
            rankingLevel=g.vehicle
            rankingBoard = .current
            history=1
            if session.finalResultSaved {
                reloadScores()
            }
        }
    }

    func startWeekSimulation(){
        guard !session.isBlockedByStartup else { return }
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
        guard !session.isBlockedByStartup, weekSim.skip(now:now) else { return }
        simTask?.cancel()
        simTask=nil
        armCooldown()
        run{$0.simulateWeek()}
    }

    func row(_ label:String, _ value:Summary, showEstimate:Bool = false, estimateGrosz:Int? = nil, taxTooltip:String? = nil) -> some View {
        GridRow {
            Text(label).gridColumnAlignment(.leading)
            Text(String(value.rides))
            Text(time(value.minutes))
            Text(number(Double(value.distanceTenthsKm)/10,1))
            Text(number(Double(value.revenueGrosz)/100))
            Text(number(Double(value.fuelGrosz)/100))
            Text(number(Double(value.feesGrosz)/100))
            Text(number(Double(value.netGrosz)/100)).foregroundColor(gold)
            Text(value.vehicleCostGrosz.map { number(Double($0)/100) } ?? "–")
            Text(value.afterVehicleGrosz.map { number(Double($0)/100) } ?? "–")
            Text(value.insuranceGrosz.map { number(Double($0)/100) } ?? "–")
            Text(value.serviceGrosz.map { number(Double($0)/100) } ?? "–")
                .foregroundStyle((value.serviceGrosz ?? 0) > 0 ? Color.orange : Color.primary)
            Text(value.serviceDays.map(String.init) ?? "–")
                .foregroundStyle((value.serviceDays ?? 0) > 0 ? Color.orange : Color.secondary)
            Group {
                if let tip = taxTooltip {
                    Text(value.taxGrosz.map { number(Double($0)/100) } ?? "–").help(tip)
                } else {
                    Text(value.taxGrosz.map { number(Double($0)/100) } ?? "–")
                }
            }
            if showEstimate {
                if let est = estimateGrosz {
                    Text(number(Double(est)/100)).foregroundStyle(.orange)
                        .help("Current month 12% tax preview — settled once at month end, not deducted from Disposable yet.")
                } else {
                    Text("–").foregroundStyle(.secondary)
                }
            }
            if let costs=value.living {
                Text(number(Double(costs.housingGrosz)/100))
                Text(number(Double(costs.foodGrosz)/100))
                Text(number(Double(costs.entertainmentGrosz)/100))
                Text(number(Double(costs.totalLivingCostsGrosz)/100)).bold()
                Text(value.carSaleRevenueGrosz.map { number(Double($0)/100) } ?? "–")
                    .foregroundStyle((value.carSaleRevenueGrosz ?? 0) > 0 ? Color.mint : Color.secondary)
                Text(value.carPurchaseExpenseGrosz.map { number(Double($0)/100) } ?? "–")
                    .foregroundStyle((value.carPurchaseExpenseGrosz ?? 0) > 0 ? Color.orange : Color.secondary)
                Text(value.loanPrepaymentGrosz.map { number(Double($0)/100) } ?? "–")
                    .foregroundStyle((value.loanPrepaymentGrosz ?? 0) > 0 ? Color.orange : Color.secondary)
                Text(value.endLoanBalanceGrosz.map { number(Double($0)/100) } ?? "–")
                    .foregroundStyle((value.endLoanBalanceGrosz ?? 0) > 0 ? Color.orange : Color.secondary)
                Text(number(Double(costs.disposableBalanceGrosz)/100)).foregroundStyle(gold)
            }
            Text("\(Int(ceil(value.endEnergyPercent)))%")
            Text(number(value.endFatigue,1)+"%")
            Text(value.endRating.map { number($0,2) } ?? "–")
                .foregroundStyle(value.endRating.map { $0 > Rules.neutralRating ? Color.mint : ($0 < Rules.neutralRating ? Color.orange : Color.primary) } ?? Color.secondary)
        }
    }

    func periodGrid(_ mode:Int) -> some View {
        let monthly=g.months
        let showEstimate = mode == 0 && !g.done
        return Grid(alignment:.trailing,horizontalSpacing:5,verticalSpacing:3){
            GridRow {
                Text("Period").gridColumnAlignment(.leading).id("col_start")
                Text("Rides")
                Text("Hours")
                Text("Km")
                Text("Revenue")
                Text("Fuel")
                Text("Corp. fee")
                Text("Taxi net")
                Text("Car")
                Text("After car")
                Text("Ins.").id("col_tax")
                Text("Svc").help("Vehicle service costs")
                Text("Svc d").help("Completed mandatory service days")
                Text("Tax")
                if showEstimate {
                    Text("Est. tax*")
                        .help("Current month 12% tax preview — settled once at month end, not deducted from Disposable yet.")
                }
                Text("Housing")
                Text("Food")
                Text("Leisure")
                Text("Living")
                Text("Car sale").help("Proceeds from sold car (dynamic mileage valuation, outside 12% income tax base)")
                Text("Car buy").help("Cash outlay for purchased car (outside 12% income tax base)")
                Text("Loan prepay").help("Voluntary loan principal prepayment (outside 12% income tax base)")
                Text("Loan bal.").help("Remaining loan principal balance at period close (0.00 when debt-free)")
                Text("Disposable")
                Text("Energy")
                Text("Fatigue")
                Text("Rating").id("col_end").help("Closing driver rating (1–5, neutral 4.2, max 4.8)")
            }.foregroundStyle(.secondary)
            if mode==1 {
                ForEach(monthly.indices,id:\.self) { i in
                    row(String(Season.monthName(i+1).prefix(3)),monthly[i])
                }
            } else if mode==2 {
                ForEach(g.weeks.indices,id:\.self) { i in
                    let isMonthEnd = (i == g.weeks.count - 1 && g.done) ||
                        (i + 1 < GameCalendar.monthsByWeek.count && GameCalendar.monthsByWeek[i] != GameCalendar.monthsByWeek[i + 1]) ||
                        (i + 1 == GameCalendar.monthsByWeek.count)
                    row("W\(i+1)",g.weeks[i],
                        taxTooltip: isMonthEnd ? "Month-end 12% income tax settled on the closing week of the month." : "Monthly tax settles once at month end.")
                }
            } else {
                if !g.done { row("W\(g.week)",g.current,showEstimate:showEstimate) }
                row(String(Season.monthName(g.monthIndex+1).prefix(3)),g.month,
                    showEstimate:showEstimate,
                    estimateGrosz:g.done ? nil : g.estimatedMonthTaxGrosz)
                row("Year",g.year,showEstimate:showEstimate).bold()
            }
        }.font(.system(size:11)).lineLimit(1).fixedSize()
    }

    func report(_ mode:Int) -> some View {
        ScrollView(.horizontal,showsIndicators:true) {
            periodGrid(mode).padding(.bottom,2)
        }
        .scrollIndicators(.visible)
        .fixedSize(horizontal:false,vertical:true)
    }

    func dailyReport(compact:Bool) -> some View {
        let days=Array(g.dailySummaries.reversed())
        return Group {
            if days.isEmpty {
                VStack {
                    Spacer(minLength:0)
                    Text("No completed rides yet. Start a shift and complete rides to see daily totals.")
                        .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    Spacer(minLength:0)
                }.frame(maxWidth:.infinity,maxHeight:.infinity).padding(.horizontal,8)
            } else {
                ScrollView([.vertical,.horizontal],showsIndicators:true) {
                    Grid(alignment:.trailing,horizontalSpacing:compact ? 5 : 7,verticalSpacing:4) {
                        GridRow {
                            Text("Day").gridColumnAlignment(.leading)
                            Text("Rides")
                            Text(compact ? "Time" : "Ride time")
                            Text("Km")
                            Text(compact ? "Rev." : "Revenue")
                            Text("Fuel")
                            Text(compact ? "Fee" : "Corp. fee")
                            Text("Net")
                        }.font(.caption.bold()).foregroundStyle(.secondary)
                        ForEach(days) { d in
                            GridRow {
                                Text("W\(d.week)·\(Game.days[d.day].prefix(3))").gridColumnAlignment(.leading)
                                Text(String(d.rides))
                                Text(time(d.minutes))
                                    .help("Wait \(time(d.waitMinutes)) · Drive \(time(d.driveMinutes))")
                                Text(number(Double(d.distanceTenthsKm)/10,1))
                                Text(number(Double(d.revenueGrosz)/100))
                                Text(number(Double(d.fuelGrosz)/100))
                                Text(number(Double(d.feesGrosz)/100))
                                Text(number(Double(d.netGrosz)/100)).bold().foregroundStyle(gold)
                            }.font(.system(size:compact ? 10.5 : 11))
                        }
                    }.lineLimit(1).fixedSize().padding(.trailing,6).padding(.bottom,6)
                }
                .scrollIndicators(.visible)
                .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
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
            guard let field else { mutateGame { $0.setHousing(tier) }; return }
            var choice=g.lifestyle
            choice[keyPath:field]=tier
            mutateGame { $0.setLifestyle(choice) }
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
            VStack(alignment:.leading,spacing:1) {
                HStack(spacing:4) {
                    Label("Rating",systemImage:"star.fill")
                        .font(.caption.bold())
                        .foregroundStyle(g.rating >= Rules.neutralRating ? gold : .orange)
                    Spacer(minLength:2)
                    Text("\(number(g.rating,2)) / 5")
                        .font(.caption.bold())
                        .foregroundStyle(g.rating > Rules.neutralRating ? Color.mint : (g.rating < Rules.neutralRating ? Color.orange : gold))
                }
                Text(compact ? "4.2 neutral (max 4.8) · wait mod" : "4.2 neutral (max 4.8) · adjusts occupancy & ride wait")
                    .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
            .accessibilityElement(children:.combine)
            .accessibilityLabel("Driver rating")
            .accessibilityValue("\(number(g.rating,2)) out of 5")
            .help("Driver rating (1–5, start & neutral 4.2, max achievable 4.8 here). Updates once after a shift with ≥1 completed ride from pre-sleep fatigue. Above 4.2 recovers 10% of missing occupancy per +0.1 (shorter waits); below 4.2 cuts occupancy by 1 pp per −0.1 even when Demand > 100% (longer waits). Days off and Service Days do not change rating directly.")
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
                Text(g.carHistory.count > 1
                     ? "Car \(number(g.activeCarOdometerKm,1)) / All \(number(g.odometerKm,1)) km · \(g.serviceRecords.count) svc" + (g.servicePending ? " · Pending" : "")
                     : "Odo \(number(g.odometerKm,1)) km · \(g.serviceRecords.count) svc" + (g.servicePending ? " · Pending" : ""))
                    .font(.caption).foregroundStyle(g.servicePending ? Color.orange : Color.secondary)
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
                HStack(spacing:8) {
                    if !g.done {
                        HStack(spacing:3) {
                            Text("Est. tax").font(.caption).foregroundStyle(.secondary)
                            Spacer(minLength:2)
                            Text(money(g.estimatedMonthTaxGrosz)).font(.caption.bold()).foregroundStyle(.orange)
                        }
                        .help("Current month 12% tax preview — settled once at month end, not deducted yet.")
                        HStack(spacing:3) {
                            Text("Tax YTD").font(.caption).foregroundStyle(.secondary)
                            Spacer(minLength:2)
                            Text(money(g.year.taxGrosz ?? 0)).font(.caption.bold())
                        }
                        .help("Settled 12% monthly income tax deducted from disposable balance.")
                    } else {
                        HStack(spacing:3) {
                            Text("Ins.").font(.caption).foregroundStyle(.secondary)
                            Spacer(minLength:2)
                            Text(money(g.year.insuranceGrosz ?? 0)).font(.caption.bold())
                        }
                        HStack(spacing:3) {
                            Text("Svc").font(.caption).foregroundStyle(.secondary)
                            Spacer(minLength:2)
                            Text(money(g.year.serviceGrosz ?? 0)).font(.caption.bold())
                                .foregroundStyle((g.year.serviceGrosz ?? 0) > 0 ? Color.orange : Color.primary)
                        }
                        HStack(spacing:3) {
                            Text("Tax").font(.caption).foregroundStyle(.secondary)
                            Spacer(minLength:2)
                            Text(money(g.year.taxGrosz ?? 0)).font(.caption.bold())
                        }
                    }
                }.lineLimit(1)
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
                if g.startingLoanPrincipalGrosz > 0 {
                    HStack(spacing:4) {
                        Text(compact ? "Loan bal." : "Loan balance")
                            .font(.caption2).foregroundStyle(.secondary)
                        Spacer(minLength:2)
                        Text(g.loanBalanceGrosz > 0
                             ? money(g.loanBalanceGrosz)
                             : "0.00 PLN (paid off)")
                            .font(.caption2.bold())
                            .foregroundStyle(g.loanBalanceGrosz > 0 ? Color.orange : Color.mint)
                            .minimumScaleFactor(0.82)
                    }.lineLimit(1)
                     .help("Actual loan principal balance (starting \(money(g.startingLoanPrincipalGrosz)), simplified \(Rules.loanInterestRatePercent)% interest, regular installment \(money(Vehicle.installmentGrosz))/mo capped at min(balance, installment)). Never included in disposable cash or rankings.")
                }
                HStack(spacing:4) {
                    Text(compact ? "Net car" : "Net car value")
                        .font(.caption2).foregroundStyle(.secondary)
                    Spacer(minLength:2)
                    Text(carAssetSummaryText)
                        .font(.caption2.bold())
                        .foregroundStyle(netCarValueColor)
                        .minimumScaleFactor(0.82)
                }.lineLimit(1)
                 .help("Net car value = dynamic mileage-based market value (80% at 0 km, −2 pp per 10,000 km, 40% floor) minus remaining loan balance. May be negative while loan balance exceeds market value. Shown separately and never added to disposable cash or rankings. Rental cars carry 0.00 PLN player equity.")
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
            mutateGame { $0.setPlan(choice,on:index) }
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
        let isService=g.plan[i] == .service
        let slotW:CGFloat = compact ? 40 : 53
        return GridRow {
            HStack(spacing:3) {
                Text(String(Game.days[i].prefix(3))).fontWeight(current ? .bold : .regular)
                if current { Text("Today").font(.caption2.bold()) }
                if !g.editable(i) { Image(systemName:"lock.fill").font(.caption2) }
            }.frame(width:compact ? 72 : 76,alignment:.leading)
             .foregroundColor(isService ? .orange : (current ? gold : .white)).gridColumnAlignment(.leading)
            if isService {
                Label(compact ? "Service" : "Service Day",systemImage:"wrench.and.screwdriver.fill")
                    .font(.caption2.bold())
                    .foregroundStyle(.orange)
                    .frame(width:slotW*3 + (compact ? 0 : 10),height:21)
                    .background(Color.orange.opacity(0.16),in:RoundedRectangle(cornerRadius:5))
                    .overlay(RoundedRectangle(cornerRadius:5).stroke(Color.orange.opacity(0.45),lineWidth:1))
                    .gridCellColumns(3)
                    .help("Mandatory Service Day (every 15,000 km) — no driving, rests like Day off.")
            } else {
                slot(i,.morning,slotW)
                slot(i,.evening,slotW)
                slot(i,.off,slotW)
            }
            HStack(spacing:4) {
                Image(systemName:weather.symbol).frame(width:compact ? 14 : 18)
                Text(weather.rawValue)
            }.frame(width:compact ? 50 : 63,alignment:.leading).gridColumnAlignment(.leading)
             .help(i>g.day ? "Forecast" : "Actual weather")
            Text(g.shownDemand(i)).font((compact ? Font.caption2 : Font.caption).monospacedDigit())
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

    var serviceTitle:String {
        if g.day < 6 { return "Complete service & next day" }
        return g.week == 52 ? "Complete service & finish year" : "Complete service & next week"
    }

    var serviceCostShort:String {
        g.activeServiceCostGrosz == 0 ? "0 PLN (incl.)" : "\(g.activeServiceCostGrosz/100) PLN"
    }

    var netCarValueColor:Color {
        switch g.activeFinancing {
        case .rental: return .secondary
        case .owned, .loan:
            if g.netCarValueGrosz < 0 { return .orange }
            if g.netCarValueGrosz > 0 { return .mint }
            return .secondary
        }
    }

    var carAssetSummaryText:String {
        switch g.activeFinancing {
        case .owned: return "\(money(g.netCarValueGrosz)) (\(number(g.activeCarResaleRatePercent,1))% · \(number(g.activeCarOdometerKm,1)) km)"
        case .rental: return "0.00 PLN (rental)"
        case .loan: return "\(money(g.netCarValueGrosz)) (mkt \(money(g.carMarketValueGrosz)))"
        }
    }

    func blockMessage(_ block: CarUpgradeBlock) -> String {
        switch block {
        case .notAnnual:
            return "Car market is available in annual career mode only."
        case .gameDone:
            return "Year complete — car market is closed."
        case .loanLocked:
            return "Active vehicle loan must be paid off first. Once loan balance reaches 0.00 PLN, active financing becomes Owned and standard owned-car rules apply."
        case .alreadyTopClass:
            return "You already own the top class (Toyota Camry · Premium 110%). Downgrades and re-buying are disabled in 0.35."
        case .servicePending:
            return "Mandatory Service Day is pending. Complete the service first — buying or selling a car cannot skip a pending service."
        case .notMonthStart:
            return "Car market actions are only available on the first day of a game month before starting a shift or closing the day."
        case .invalidTarget:
            return "Only upgrades to a strictly higher owned car class are allowed in 0.35."
        case .insufficientFunds(let shortfall):
            return "Insufficient cash — need \(money(shortfall)) more (no debt allowed)."
        }
    }

    func loanBlockMessage(_ block: LoanPrepaymentBlock) -> String {
        switch block {
        case .notAnnual:
            return "Loan prepayment is available in annual career mode only."
        case .gameDone:
            return "Year complete — loan prepayment is closed."
        case .noActiveLoan:
            return "No active vehicle loan to prepay."
        case .servicePending:
            return "Mandatory Service Day is pending. Complete the service first — loan prepayment is blocked while service is due."
        case .notMonthStart:
            return "Voluntary loan prepayment is only available on the first day of a game month before starting a shift or closing the day."
        case .noAvailableCash:
            return "No positive cash available for voluntary prepayment (disposable balance must be > 0.00 PLN)."
        case .nonPositiveAmount:
            return "Prepayment amount must be greater than 0.00 PLN (exact to the grosz)."
        case .exceedsAvailableCash(let available):
            return "Amount exceeds available disposable cash (\(money(available))). No overdraft allowed."
        case .exceedsLoanBalance(let balance):
            return "Amount exceeds remaining loan balance (\(money(balance)))."
        }
    }

    func openLoanRepayment(){
        guard !busy, !g.done else { return }
        let maxAmt = g.maxLoanPrepaymentGrosz
        loanPrepayInput = maxAmt > 0 ? number(Double(maxAmt)/100) : ""
        showLoanRepayment = true
    }

    func confirmLoanPrepayment(){
        guard showLoanRepayment, !busy,
              let amount = Rules.parsePLNToGrosz(loanPrepayInput) else { return }
        var ok = false
        let persisted = mutateGame { ok = $0.prepayLoan(amountGrosz: amount) }
        if persisted && ok {
            let paidOff = (g.loanBalanceGrosz == 0 && g.activeFinancing == .owned)
            showLoanRepayment = false
            loanPrepayInput = ""
            if paidOff {
                notice = "Loan paid off in full (−\(money(amount))) · Active financing is now Owned (0 PLN/mo installments from this month onward)."
            } else {
                notice = "Loan prepayment recorded (−\(money(amount))) · Remaining loan balance: \(money(g.loanBalanceGrosz)) · Next monthly installment: \(money(g.currentMonthLoanInstallmentCapGrosz))."
            }
        }
    }

    var loanRepaymentSheet:some View {
        let cash = g.disposableBalanceGrosz
        let balance = g.loanBalanceGrosz
        let marketVal = g.carMarketValueGrosz
        let netCarVal = g.netCarValueGrosz
        let rateText = number(g.activeCarResaleRatePercent, 1)
        let windowBlock = g.loanPrepaymentWindowBlock
        let generalBlock = g.loanPrepaymentBlock
        let maxAmt = g.maxLoanPrepaymentGrosz
        let parsedAmount = Rules.parsePLNToGrosz(loanPrepayInput)
        let amountError: String? = {
            if let wb = windowBlock { return loanBlockMessage(wb) }
            if loanPrepayInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return generalBlock.map(loanBlockMessage) ?? "Enter an amount in PLN (up to 2 decimal places)."
            }
            guard let amt = parsedAmount else {
                return "Invalid format — enter a positive amount in PLN with up to 2 decimal places (e.g. 1500.00)."
            }
            return g.loanPrepaymentBlock(amountGrosz: amt).map(loanBlockMessage)
        }()
        let canConfirm = !busy && windowBlock == nil && parsedAmount != nil && amountError == nil
        let validAmt = canConfirm ? parsedAmount! : 0
        let balanceAfter = max(0, balance - validAmt)
        let cashAfter = cash - validAmt
        let netCarAfter = marketVal - balanceAfter
        let willPayOff = canConfirm && balanceAfter == 0

        return VStack(alignment:.leading,spacing:8) {
            HStack {
                Label("Loan prepayment · 0.35 PREVIEW", systemImage:"banknote.fill").font(.headline)
                Spacer()
                Text("\(g.vehicle.rawValue) (\(g.activeFinancing.rawValue)) · \(Season.monthName(g.monthIndex+1)) W\(g.week) \(Game.days[g.day].prefix(3))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            HStack(alignment:.top,spacing:12) {
                VStack(alignment:.leading,spacing:2) {
                    Text("Active loan (\(g.activeCar.rawValue) · \(g.activeCar.tariff) \(g.activeCar.farePercent)%)").font(.caption2).foregroundStyle(.secondary)
                    Text("Remaining balance: \(money(balance))").font(.callout.bold()).foregroundStyle(balance > 0 ? Color.orange : Color.mint)
                    Text("Start \(money(g.startingLoanPrincipalGrosz)) · Inst. paid \(money(g.loanInstallmentPaidGrosz)) · Prepay \(money(g.loanPrepaymentPaidGrosz))")
                        .font(.caption2).foregroundStyle(.secondary)
                    Text("Regular installment: \(money(g.currentMonthLoanInstallmentCapGrosz))/mo (min(bal, 2,000) · \(Rules.loanInterestRatePercent)% simplified)")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment:.trailing,spacing:2) {
                    Text("Available cash").font(.caption2).foregroundStyle(.secondary)
                    Text(money(cash)).font(.callout.bold()).foregroundStyle(cash > 0 ? gold : .orange)
                    Text("Car market (\(rateText)% · \(number(g.activeCarOdometerKm,1)) km): \(money(marketVal))")
                        .font(.caption2).foregroundStyle(.secondary)
                    Text("Net car value: \(money(netCarVal))")
                        .font(.caption2.bold()).foregroundStyle(netCarVal < 0 ? Color.orange : Color.mint)
                }
            }
            .padding(8).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:8))

            if let block = generalBlock {
                HStack(alignment:.top,spacing:6) {
                    Image(systemName:"lock.fill").foregroundStyle(.orange)
                    Text(loanBlockMessage(block)).font(.caption).foregroundStyle(.orange)
                }
                .padding(7).frame(maxWidth:.infinity,alignment:.leading)
                .background(Color.orange.opacity(0.12),in:RoundedRectangle(cornerRadius:7))
                .overlay(RoundedRectangle(cornerRadius:7).stroke(Color.orange.opacity(0.35),lineWidth:1))
            }

            VStack(alignment:.leading,spacing:5) {
                HStack {
                    Text("Voluntary principal prepayment (PLN, exact to grosz)").font(.caption.bold()).foregroundStyle(.secondary)
                    Spacer()
                    Text("Max now: \(money(maxAmt))").font(.caption.bold()).foregroundStyle(maxAmt > 0 ? gold : .secondary)
                }
                HStack(spacing:8) {
                    TextField("e.g. 2500.00", text: $loanPrepayInput)
                        .textFieldStyle(.roundedBorder)
                        .disabled(busy || generalBlock != nil)
                    Button("25%") { loanPrepayInput = number(Double(max(1, maxAmt / 4)) / 100) }
                        .disabled(busy || maxAmt <= 0)
                    Button("50%") { loanPrepayInput = number(Double(max(1, maxAmt / 2)) / 100) }
                        .disabled(busy || maxAmt <= 0)
                    Button(cash >= balance && balance > 0 ? "Pay off full" : "Max cash") {
                        loanPrepayInput = number(Double(maxAmt) / 100)
                    }
                    .disabled(busy || maxAmt <= 0)
                }.controlSize(.small)

                if let err = amountError, generalBlock == nil {
                    Text(err).font(.caption2.bold()).foregroundStyle(.orange)
                }
            }

            if canConfirm {
                VStack(alignment:.leading,spacing:3) {
                    Text("Preview: Prepay −\(money(validAmt)) · Cash after \(money(cashAfter)) · Loan balance after \(money(balanceAfter)) · Net car value after \(money(netCarAfter))")
                        .font(.caption.bold()).foregroundStyle(gold)
                    if willPayOff {
                        Text("Full payoff! Active financing switches permanently to Owned (0.00 PLN/mo installments from this month onward, no fictitious sale/purchase, odometer/service/tariff/rating/RNG & \(g.vehicle.rawValue) leaderboard kept).")
                            .font(.caption2.bold()).foregroundStyle(.mint)
                    } else if balanceAfter < Vehicle.installmentGrosz {
                        Text("Remaining balance is below 2,000.00 PLN — this month's final regular installment will be capped at \(money(balanceAfter)).")
                            .font(.caption2.bold()).foregroundStyle(.mint)
                    }
                }
                .padding(7).frame(maxWidth:.infinity,alignment:.leading)
                .background(gold.opacity(0.10),in:RoundedRectangle(cornerRadius:7))
                .overlay(RoundedRectangle(cornerRadius:7).stroke(gold.opacity(0.35),lineWidth:1))
            }

            Text("Rules: Voluntary principal prepayment is allowed on month day 1 before starting a shift or closing the day (never on Service Day / servicePending, never after year end). Exact to the grosz (> 0, ≤ available cash, ≤ loan balance), booked outside the 12% monthly income tax base without double deduction. Regular monthly installments keep 0.33 parity (2,000 PLN/mo, simplified 0% interest, last installment min(balance, installment)). After full payoff, standard Owned rules apply (Camry is currently top class). No new loans or refinancing.")
                .font(.caption2).foregroundStyle(.secondary)

            if let saveErr = session.activeSaveError {
                Text("Could not save changes (previous state preserved): " + saveErr)
                    .font(.caption.bold()).foregroundStyle(.orange)
            }

            HStack {
                Button("Cancel") {
                    loanPrepayInput = ""
                    showLoanRepayment = false
                }
                .keyboardShortcut(.cancelAction)
                Spacer()
                Button(willPayOff ? "Confirm full payoff" : "Confirm prepayment") {
                    confirmLoanPrepayment()
                }
                .buttonStyle(PrimaryAction())
                .disabled(!canConfirm)
            }
        }
        .padding(14)
        .frame(width:610)
        .background(Color(red:0.09,green:0.11,blue:0.15))
        .preferredColorScheme(.dark)
        .monospacedDigit()
    }

    func openCarMarket(){
        guard !busy, !g.done else { return }
        selectedUpgradeCar = g.carMarketOptions.first(where: { g.canUpgradeCar(to: $0) })
            ?? g.carMarketOptions.first
        showCarMarket = true
    }

    func confirmCarUpgrade(){
        guard showCarMarket, !busy, let target = selectedUpgradeCar else { return }
        let wasRental = (g.activeFinancing == .rental)
        var ok = false
        let persisted = mutateGame { ok = $0.upgradeCar(to: target) }
        if persisted && ok {
            selectedUpgradeCar = nil
            showCarMarket = false
            if wasRental {
                notice = "Rental ended · Bought \(target.rawValue) (\(target.tariff) \(target.farePercent)%) for cash · Own car active (odometer 0.0 km)."
            } else {
                notice = "Car upgraded to \(target.rawValue) (\(target.tariff) \(target.farePercent)%) · Active odometer reset to 0.0 km."
            }
        }
    }

    var carMarketSheet:some View {
        let cash = g.disposableBalanceGrosz
        let current = g.activeCar
        let isRental = g.activeFinancing == .rental
        let isOwned = g.activeFinancing == .owned
        let activeOdo = g.activeCarOdometerTenthsKm
        let saleProceeds = isOwned ? current.resaleValueGrosz(atOdometerTenthsKm: activeOdo) : 0
        let saleRateText = number(g.activeCarResaleRatePercent, 1)
        let globalBlock = g.carMarketBlock
        let options = g.carMarketOptions
        let selected = selectedUpgradeCar.flatMap { options.contains($0) ? $0 : nil }
        let selectedBlock = selected.flatMap { g.carUpgradeBlock(to: $0) }
        let canConfirm = !busy && selected != nil && selectedBlock == nil

        return VStack(alignment:.leading,spacing:8) {
            HStack {
                Label(isRental ? "Car market · End rental & buy (0.35 PREVIEW)" : "Car market · Upgrade (0.35 PREVIEW)", systemImage:"car.2.fill").font(.headline)
                Spacer()
                Text("\(g.vehicle.rawValue) (\(g.activeFinancing.rawValue)) · \(Season.monthName(g.monthIndex+1)) W\(g.week) \(Game.days[g.day].prefix(3))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            HStack(spacing:12) {
                VStack(alignment:.leading,spacing:2) {
                    Text("Current car (\(g.activeFinancing.rawValue))").font(.caption2).foregroundStyle(.secondary)
                    Text("\(current.rawValue) · \(current.tariff) (\(current.farePercent)%)").font(.callout.bold())
                    Text("Car odo \(number(g.activeCarOdometerKm,1)) km · Career \(number(g.odometerKm,1)) km")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment:.trailing,spacing:2) {
                    Text("Available cash").font(.caption2).foregroundStyle(.secondary)
                    Text(money(cash)).font(.callout.bold()).foregroundStyle(gold)
                    Text(isOwned
                         ? "Trade-in (\(saleRateText)% · \(number(g.activeCarOdometerKm,1)) km): \(money(saleProceeds))"
                         : (isRental ? "Rental return · No trade-in (0.00 PLN)" : "Loan bal. \(money(g.loanBalanceGrosz)) · Net \(money(g.netCarValueGrosz))"))
                        .font(.caption2).foregroundStyle(isOwned ? Color.mint : Color.orange)
                }
            }
            .padding(8).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:8))

            if let block = globalBlock {
                HStack(alignment:.top,spacing:6) {
                    Image(systemName:"lock.fill").foregroundStyle(.orange)
                    Text(blockMessage(block)).font(.caption).foregroundStyle(.orange)
                }
                .padding(7).frame(maxWidth:.infinity,alignment:.leading)
                .background(Color.orange.opacity(0.12),in:RoundedRectangle(cornerRadius:7))
                .overlay(RoundedRectangle(cornerRadius:7).stroke(Color.orange.opacity(0.35),lineWidth:1))
            }

            VStack(alignment:.leading,spacing:5) {
                Text(isRental
                     ? "End rental & buy a new car at full catalog price (cash only, no trade-in, permanent ownership)"
                     : (isOwned
                        ? "Available higher classes (atomic trade-in: sell current → buy new, cash only)"
                        : "Car market locked while loan is active"))
                    .font(.caption.bold()).foregroundStyle(.secondary)
                if options.isEmpty {
                    Text(isOwned
                         ? "No higher class available above Toyota Camry (Premium 110%)."
                         : "No car market actions available while loan is active.")
                        .font(.caption).foregroundStyle(.secondary).padding(.vertical,4)
                } else {
                    ForEach(options, id:\.self) { option in
                        let catalog = option.catalogPriceGrosz
                        let netRequired = g.carMarketRequiredCashGrosz(for: option)
                        let cashAfter = cash + saleProceeds - catalog
                        let block = g.carUpgradeBlock(to: option)
                        let isSelected = selected == option
                        let affordable = cashAfter >= 0

                        Button {
                            selectedUpgradeCar = option
                        } label: {
                            VStack(alignment:.leading,spacing:3) {
                                HStack {
                                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(isSelected ? gold : .secondary)
                                    Text("\(option.rawValue) · \(option.tariff) fare (\(option.farePercent)%)")
                                        .font(.callout.bold())
                                    Spacer()
                                    Text("Price \(money(catalog))").font(.callout.bold())
                                }
                                HStack(spacing:8) {
                                    if isOwned {
                                        Text("Trade-in (\(saleRateText)%): +\(money(saleProceeds))")
                                            .foregroundStyle(.mint)
                                        Text("Net cash: \(money(netRequired))")
                                            .bold().foregroundStyle(affordable ? gold : .orange)
                                        Spacer(minLength:4)
                                        Text(cashAfter >= 0
                                             ? "Cash after: \(money(cashAfter))"
                                             : "Short by \(money(-cashAfter))")
                                            .foregroundStyle(cashAfter >= 0 ? Color.secondary : Color.orange)
                                    } else {
                                        Text("No trade-in (rental return: 0.00 PLN)")
                                            .foregroundStyle(.secondary)
                                        Text("Full price: \(money(catalog))")
                                            .bold().foregroundStyle(affordable ? gold : .orange)
                                        Spacer(minLength:4)
                                        Text(cashAfter >= 0
                                             ? "Cash after: \(money(cashAfter))"
                                             : "Short by \(money(-cashAfter))")
                                            .foregroundStyle(cashAfter >= 0 ? Color.secondary : Color.orange)
                                    }
                                }.font(.caption).lineLimit(1)
                                HStack(spacing:10) {
                                    Text(isRental ? "Financing: 0 PLN (no 70/shift)" : "Financing: 0 PLN (cash owned)")
                                    Text("Ins: \(option.ownedMonthlyInsuranceGrosz/100) PLN/mo")
                                    Text("Svc: \(option.ownedServiceCostGrosz/100) PLN / 15k km")
                                    Text("New car odo: 0.0 km")
                                }.font(.caption2).foregroundStyle(.secondary)
                                if let b = block, globalBlock == nil {
                                    Text(blockMessage(b)).font(.caption2.bold()).foregroundStyle(.orange)
                                }
                            }
                            .padding(8)
                            .frame(maxWidth:.infinity,alignment:.leading)
                            .background(isSelected ? gold.opacity(0.14) : Color.white.opacity(0.05),in:RoundedRectangle(cornerRadius:8))
                            .overlay(RoundedRectangle(cornerRadius:8).stroke(isSelected ? gold.opacity(0.7) : Color.white.opacity(0.12),lineWidth:1))
                            .contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }
            }

            VStack(alignment:.leading,spacing:2) {
                Text(isRental
                     ? "Rules: Ending rental returns the rented Corolla with 0.00 PLN proceeds (no sale, deposit or penalty) and buys the chosen new car at 100% catalog price in cash (no debt). Ownership is permanent (no return to rental), starting difficulty Medium stays unchanged for rankings, and future upgrades to higher classes follow dynamic mileage trade-in rules (80%→40%). Capital flows stay outside the 12% monthly income tax base; active odometer and service counter reset to 0 while career odometer, rental history, rating, energy, fatigue and RNG remain unchanged."
                     : "Rules: Resale value depends continuously on active car odometer (80% at 0 km, −2 pp per 10,000 km, 40% floor; service does not restore value). Sell and buy are booked atomically (no standalone sale, no downgrade, no re-buy, no debt). Capital flows stay outside the 12% monthly income tax base. Previous car history, career odometer, rating, energy, fatigue and RNG remain unchanged.")
                    .font(.caption2).foregroundStyle(.secondary)
            }

            if let target = selected, globalBlock == nil, selectedBlock == nil {
                let cashAfter = cash + saleProceeds - target.catalogPriceGrosz
                let netRequired = g.carMarketRequiredCashGrosz(for: target)
                if isRental {
                    Text("Confirm purchase: return rental \(current.rawValue) (0.00 PLN) and buy \(target.rawValue) (−\(money(target.catalogPriceGrosz))) · Cash after: \(money(cashAfter)) · Permanent ownership (\(g.vehicle.rawValue) ranking kept)")
                        .font(.caption.bold()).foregroundStyle(gold)
                } else {
                    Text("Confirm atomic trade: sell \(current.rawValue) (\(saleRateText)% at \(number(g.activeCarOdometerKm,1)) km, +\(money(saleProceeds))) and buy \(target.rawValue) (−\(money(target.catalogPriceGrosz))) · Net −\(money(netRequired)) · Cash after: \(money(cashAfter))")
                        .font(.caption.bold()).foregroundStyle(gold)
                }
            }

            if let saveErr = session.activeSaveError {
                Text("Could not save changes (previous state preserved): " + saveErr)
                    .font(.caption.bold()).foregroundStyle(.orange)
            }

            HStack {
                Button("Cancel") {
                    selectedUpgradeCar = nil
                    showCarMarket = false
                }
                .keyboardShortcut(.cancelAction)
                Spacer()
                Button(isRental ? "Confirm purchase" : "Confirm trade") {
                    confirmCarUpgrade()
                }
                .buttonStyle(PrimaryAction())
                .disabled(!canConfirm)
            }
        }
        .padding(14)
        .frame(width:610)
        .background(Color(red:0.09,green:0.11,blue:0.15))
        .preferredColorScheme(.dark)
        .monospacedDigit()
    }

    var nextServiceDayText:String {
        if g.isServiceToday { return "Today (\(Game.days[g.day].prefix(3)))" }
        if g.servicePending {
            if g.done { return "Pending after year end" }
            if g.day + 1 < 7 { return "Tomorrow (\(Game.days[g.day + 1].prefix(3)))" }
            if g.week < g.lifestyles.count { return "Tomorrow (W\(g.week + 1)·Mon)" }
            return "After year end"
        }
        return "in \(number(g.remainingToServiceKm,1)) km"
    }

    var rides:some View {
        let isRental = g.activeFinancing == .rental
        let isLoan = g.activeFinancing == .loan
        let buttonTitle: String = isRental
            ? (g.hasAffordableUpgradeNow ? "Buy car · Ready" : "Buy car")
            : (g.hasAffordableUpgradeNow ? "Change car · Ready" : "Change car")
        let buttonIcon: String = isRental
            ? (g.hasAffordableUpgradeNow ? "cart.fill" : (g.carMarketBlock == nil ? "car.2" : "lock.fill"))
            : (g.hasAffordableUpgradeNow ? "arrow.up.circle.fill" : (g.carMarketBlock == nil ? "car.2" : "lock.fill"))
        let buttonHelp: String = g.carMarketBlock.map(blockMessage) ?? (isRental
            ? "Open car market to end rental and buy a new Yaris, Corolla or Camry for cash on month day 1 (no trade-in)."
            : "Open car market to upgrade to a higher class (cash trade-in on month day 1).")
        let loanButtonTitle: String = g.hasLoanPrepaymentAvailableNow ? "Repay loan · Ready" : "Repay loan"
        let loanButtonIcon: String = g.hasLoanPrepaymentAvailableNow ? "banknote.fill" : "lock.fill"
        let loanButtonHelp: String = g.loanPrepaymentBlock.map(loanBlockMessage)
            ?? "Open loan prepayment dialog on month day 1 (up to \(money(g.maxLoanPrepaymentGrosz)) available)."

        return VStack(spacing:5) {
            HStack {
                Label("Rides",systemImage:"car.fill").font(.headline)
                Spacer()
                Text("\(g.vehicle.rawValue) · \(g.activeFinancing.rawValue)")
                    .font(.caption.bold())
                    .foregroundStyle(g.activeFinancing != g.vehicle.startingFinancing ? Color.mint : Color.secondary)
                    .lineLimit(1).minimumScaleFactor(0.85)
            }
            VStack(spacing:3) {
                HStack(spacing:4) {
                    Text(g.activeCar.rawValue).font(.caption.bold())
                    Text("·").foregroundStyle(.secondary)
                    Text("\(g.activeCar.tariff) fare (\(g.activeCar.farePercent)%)")
                        .font(.caption.bold()).foregroundStyle(gold)
                }.lineLimit(1)
                HStack(spacing:4) {
                    Text(g.carHistory.count > 1
                         ? "Car \(number(g.activeCarOdometerKm,1)) · All \(number(g.odometerKm,1)) km"
                         : "Odo \(number(g.activeCarOdometerKm,1)) km")
                        .font(.caption2.bold()).minimumScaleFactor(0.85)
                    Spacer(minLength:2)
                    Text("Wear \(number(g.wearPercent,1))%")
                        .font(.caption2.bold())
                        .foregroundStyle(g.wearPercent >= 90 || g.servicePending ? Color.orange : Color.mint)
                }.lineLimit(1)
                 .help("Active car odometer: \(number(g.activeCarOdometerKm,1)) km · Total career odometer: \(number(g.odometerKm,1)) km")
                ProgressView(value:g.wearPercent,total:100)
                    .tint(g.wearPercent >= 90 || g.servicePending ? .orange : gold)
                    .controlSize(.mini)
                    .accessibilityLabel("Periodic wear")
                    .accessibilityValue(number(g.wearPercent,1)+"%")
                HStack(spacing:4) {
                    Text(g.isServiceToday || g.servicePending
                         ? "Service: \(nextServiceDayText)"
                         : "To svc: \(number(g.remainingToServiceKm,1)) km")
                        .font(.caption2)
                        .fontWeight(g.isServiceToday || g.servicePending ? .bold : .regular)
                        .foregroundStyle(g.isServiceToday || g.servicePending ? Color.orange : Color.secondary)
                    Spacer(minLength:2)
                    Text(serviceCostShort).font(.caption2).foregroundStyle(.secondary)
                }.lineLimit(1)
                 .help("Mandatory service every 15,000 km since previous service. Cost charged once on Service Day.")
                if isLoan {
                    HStack(spacing:4) {
                        Text("Loan \(money(g.loanBalanceGrosz))")
                            .font(.caption2.bold()).foregroundStyle(.orange)
                        Spacer(minLength:2)
                        Text("Net \(money(g.netCarValueGrosz))")
                            .font(.caption2.bold()).foregroundStyle(netCarValueColor)
                    }.lineLimit(1).minimumScaleFactor(0.82)
                     .help("Remaining loan balance and net car value (dynamic market value minus loan balance).")
                    HStack(spacing:4) {
                        Button { openLoanRepayment() } label: {
                            Label(loanButtonTitle, systemImage: loanButtonIcon)
                                .font(.caption2.weight(g.hasLoanPrepaymentAvailableNow ? .semibold : .regular))
                                .foregroundStyle(g.hasLoanPrepaymentAvailableNow ? gold : .primary)
                                .frame(maxWidth:.infinity)
                        }
                        .buttonStyle(.bordered).controlSize(.mini).disabled(busy || g.done)
                        .accessibilityLabel("Repay loan")
                        .help(loanButtonHelp)
                        Button { openCarMarket() } label: {
                            Label("Car market", systemImage: buttonIcon)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.bordered).controlSize(.mini).disabled(busy || g.done)
                        .accessibilityLabel("Car market")
                        .help(buttonHelp)
                    }
                } else {
                    Button { openCarMarket() } label: {
                        Label(buttonTitle, systemImage: buttonIcon)
                            .font(.caption2.weight(g.hasAffordableUpgradeNow ? .semibold : .regular))
                            .foregroundStyle(g.hasAffordableUpgradeNow ? gold : .primary)
                            .frame(maxWidth:.infinity)
                    }
                    .buttonStyle(.bordered).controlSize(.mini).disabled(busy || g.done)
                    .accessibilityLabel(isRental ? "Buy car" : "Change car")
                    .help(buttonHelp)
                }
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
                        }.font(.caption).padding(.horizontal,8).padding(.vertical,4)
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
            } else if g.isServiceToday {
                Label("Service Day",systemImage:"wrench.and.screwdriver.fill")
                    .font(.title3.bold()).foregroundStyle(.orange)
                Text(g.activeServiceCostGrosz > 0
                     ? "Mandatory · \(money(g.activeServiceCostGrosz)) · No driving"
                     : "Mandatory · Included in rental (0 PLN) · No driving")
                    .font(.caption.bold()).foregroundStyle(.orange.opacity(0.9))
                Text("Rest & fatigue relief as Day off · Resets 15,000 km counter")
                    .font(.caption2).foregroundStyle(.secondary)
                Button(serviceTitle){run{$0.completeServiceDay()}}
                    .buttonStyle(PrimaryAction())
                    .disabled(busy)
                    .keyboardShortcut(!busy ? KeyboardShortcut(.return,modifiers:.command) : nil)
                    .help("Complete mandatory Service Day without driving (⌘ Return)")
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
         .background((g.isServiceToday ? Color.orange : gold).opacity(0.065),in:RoundedRectangle(cornerRadius:12))
    }

    func financingTerms(_ financing:VehicleFinancing) -> String {
        switch financing {
        case .owned: return "Own car"
        case .rental: return "Rent \(Vehicle.rentalGrosz/100)/shift"
        case .loan: return "Loan \(Vehicle.installmentGrosz/100)/mo"
        }
    }

    func vehicleTerms(_ option:Vehicle) -> String {
        financingTerms(option.startingFinancing)
    }

    func vehicleHelp(_ option:Vehicle) -> String {
        switch option {
        case .easy: return "Start: Own Yaris Basic (100%) · No financing · Insurance 200 PLN/mo (Corolla 250, Camry 300) · Service 600 PLN (900/1200) · Post-start rules depend only on active financing & car"
        case .medium: return "Start: Rental Corolla Comfort (105%) · \(Vehicle.rentalGrosz/100) PLN/shift · Insurance & service included (0 separate) · Can end rental and buy Yaris/Corolla/Camry for cash at month start"
        case .hard: return "Start: Loan Camry Premium (110%) · 95,000 PLN principal (0% simplified), \(Vehicle.installmentGrosz/100) PLN/mo installment, voluntary prepayments on month day 1 · Insurance \(Vehicle.hardInsuranceGrosz/100) PLN/mo · Service \(Vehicle.hardServiceGrosz/100) PLN · Switches to Owned on full payoff"
        }
    }

    var activeVehicleHelp:String {
        switch g.activeFinancing {
        case .owned:
            return "Starting level: \(g.vehicle.rawValue) (ranking) · Active financing: Owned (0 PLN/mo) · \(g.activeCar.rawValue) (\(g.activeCar.tariff) \(g.activeCar.farePercent)%) · Insurance \(g.activeMonthlyInsuranceGrosz/100) PLN/mo · Service \(g.activeServiceCostGrosz/100) PLN"
        case .rental:
            return "Starting level: \(g.vehicle.rawValue) (ranking) · Active financing: Rental (\(Vehicle.rentalGrosz/100) PLN/shift) · \(g.activeCar.rawValue) (\(g.activeCar.tariff) \(g.activeCar.farePercent)%) · Insurance & service included (0 PLN)"
        case .loan:
            return "Starting level: \(g.vehicle.rawValue) (ranking) · Active financing: Loan · Balance \(money(g.loanBalanceGrosz)) · Installment \(money(g.currentMonthLoanInstallmentCapGrosz))/mo (\(Rules.loanInterestRatePercent)% simplified) · \(g.activeCar.rawValue) (\(g.activeCar.tariff) \(g.activeCar.farePercent)%) · Insurance \(g.activeMonthlyInsuranceGrosz/100) PLN/mo · Service \(g.activeServiceCostGrosz/100) PLN"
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
                                mutateGame { $0.setVehicle(option) }
                            } label: {
                                Text(option.rawValue+" · "+vehicleTerms(option))
                                    .font(.caption.bold()).padding(.vertical,5).padding(.horizontal,7)
                                    .foregroundColor(g.vehicle == option ? .black : .primary)
                                    .background(g.vehicle == option ? gold : Color.gray.opacity(0.25),in:RoundedRectangle(cornerRadius:5))
                            }.buttonStyle(.plain).disabled(busy)
                             .accessibilityValue(g.vehicle == option ? "Selected":"")
                             .help(vehicleHelp(option))
                        }
                    }
                } else {
                    Label(g.activeFinancing == .loan
                          ? "\(g.vehicle.rawValue) · Loan · Bal \(money(g.loanBalanceGrosz))"
                          : (g.activeCar != g.vehicle.startingCar || g.activeFinancing != g.vehicle.startingFinancing
                             ? "\(g.vehicle.rawValue) · \(financingTerms(g.activeFinancing)) · \(g.activeCar.rawValue)"
                             : "\(g.vehicle.rawValue) · \(financingTerms(g.activeFinancing))"),
                          systemImage:"lock.fill").bold().lineLimit(1)
                        .help(activeVehicleHelp)
                }
                if g.done {
                    Text("Year · Car \(money(g.year.vehicleCostGrosz ?? 0)) · Ins \(money(g.year.insuranceGrosz ?? 0)) · Svc \(money(g.year.serviceGrosz ?? 0)) (\(g.year.serviceDays ?? 0)d) · Tax \(money(g.year.taxGrosz ?? 0))")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                } else {
                    let plannedCarStr = g.plannedVehicleGrosz % 100 == 0
                        ? String(g.plannedVehicleGrosz / 100)
                        : number(Double(g.plannedVehicleGrosz) / 100)
                    Text("Car/mo \(number(Double(g.month.vehicleCostGrosz ?? 0)/100))/\(plannedCarStr) · Ins \(number(Double(g.month.insuranceGrosz ?? 0)/100))/\(g.plannedInsuranceGrosz/100) · Svc \(number(Double(g.month.serviceGrosz ?? 0)/100)) · Est. tax \(money(g.estimatedMonthTaxGrosz))")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }.frame(maxWidth:.infinity)
            VStack(alignment:.trailing,spacing:1) {
                if !g.done {
                    let baseOcc = Double(min(100, g.todayDemand))
                    let effOcc = g.todayEffectiveOccupancy
                    let occColor: Color = effOcc > baseOcc + 1e-9 ? .mint : (effOcc < baseOcc - 1e-9 ? .orange : .secondary)
                    Text("Demand \(g.todayDemand)%"+(g.todaySurge>0 ? " · Surge +\(g.todaySurge)%" : ""))
                        .font(.caption.bold()).foregroundStyle(gold).lineLimit(1)
                    Text("Effective occupancy \(number(effOcc,1))%")
                        .font(.caption.bold()).foregroundStyle(occColor).lineLimit(1)
                        .help("Effective occupancy modifies ride wait time: roundHalfUp(baseWait × 100 / O). Rating 4.2 is neutral (O = min(100, Demand)). Above 4.2 recovers 10% of missing occupancy per +0.1; below 4.2 cuts occupancy by 1 pp per −0.1 even on high-demand days. Raw Demand remains the sole source of surge.")
                }
                if let s=g.shift {
                    let ridesToday = g.log.filter{$0.week==g.week && $0.day==g.day}.count
                    Text("\(s.name) \(time(g.clock)) · \(time(g.elapsed))/\(time(g.shiftLimit)) · \(ridesToday) rides")
                        .font(.caption.bold()).lineLimit(1)
                } else if !g.done && g.isServiceToday {
                    HStack(spacing:6) {
                        Label("Service Day",systemImage:"wrench.and.screwdriver.fill").foregroundStyle(.orange)
                        Label(g.today.weather.rawValue,systemImage:g.today.weather.symbol).foregroundStyle(.secondary)
                    }.font(.caption.bold()).lineLimit(1)
                } else if !g.done {
                    Label("Weather: \(g.today.weather.rawValue)",systemImage:g.today.weather.symbol)
                        .font(.caption.bold()).lineLimit(1)
                } else {
                    Text("Final rating \(number(g.rating,2)) / 5")
                        .font(.caption.bold()).foregroundStyle(gold)
                }
            }.frame(width:260,alignment:.trailing)
        }.frame(height:52)
    }

    var mapPanel:some View {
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
                    roads.move(to: CGPoint(x: 0, y: size.height * 0.30))
                    roads.addLine(to: CGPoint(x: size.width, y: size.height * 0.44))
                    roads.move(to: CGPoint(x: 0, y: size.height * 0.72))
                    roads.addLine(to: CGPoint(x: size.width, y: size.height * 0.62))
                    roads.move(to: CGPoint(x: size.width * 0.24, y: 0))
                    roads.addLine(to: CGPoint(x: size.width * 0.36, y: size.height))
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
                        Text("Static placeholder · No live map in 0.35 PREVIEW")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal,14).padding(.vertical,9)
                .background(Color(red:0.075,green:0.095,blue:0.13).opacity(0.88),in:RoundedRectangle(cornerRadius:8))
                .overlay(RoundedRectangle(cornerRadius:8).stroke(.white.opacity(0.10),lineWidth:1))
            }
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            HStack {
                Text(g.done ? "Year complete" : "\(Game.days[g.day]) · \(g.today.weather.rawValue)")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Text(g.done
                     ? "\(g.log.count) rides · \(number(g.odometerKm,1)) km · Rating \(number(g.rating,2))/5"
                     : (g.carHistory.count > 1
                        ? "Demand \(g.todayDemand)% · Eff. occ \(number(g.todayEffectiveOccupancy,1))% · Car \(number(g.activeCarOdometerKm,1)) / All \(number(g.odometerKm,1)) km"
                        : "Demand \(g.todayDemand)% · Eff. occ \(number(g.todayEffectiveOccupancy,1))% · Odo \(number(g.odometerKm,1)) km"))
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .padding(10)
        .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        .background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:12))
    }

    func summaryPanel(width:CGFloat) -> some View {
        let compact = width < 380
        return ScrollViewReader { scrollProxy in
            VStack(alignment:.leading,spacing:5) {
                Picker("Summaries",selection:$history) {
                    Text("Daily (\(g.dailySummaries.count))").tag(0)
                    Text("Months (\(g.months.count))").tag(1)
                    Text("Weeks (\(g.weeks.count))").tag(2)
                }.labelsHidden().pickerStyle(.segmented).frame(maxWidth:.infinity)
                HStack(spacing:4) {
                    Text(history == 0
                         ? "Completed rides by day (PLN)"
                         : history == 1
                         ? "Completed months (PLN)"
                         : "Weeks · Tax at month end")
                        .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    Spacer(minLength:2)
                    if history != 0 && ((history == 1 && !g.months.isEmpty) || (history == 2 && !g.weeks.isEmpty)) {
                        HStack(spacing:3) {
                            Button("◀") { scrollProxy.scrollTo("col_start", anchor: .leading) }
                                .help("Scroll to Period & Revenue")
                            Button("Ins/Svc/Tax") { scrollProxy.scrollTo("col_tax", anchor: .center) }
                                .help("Scroll to Insurance, Service & Tax columns")
                            Button("▶") { scrollProxy.scrollTo("col_end", anchor: .trailing) }
                                .help("Scroll to Living, Disposable & Fatigue")
                        }
                        .buttonStyle(.bordered).controlSize(.mini).font(.caption2)
                    }
                }
                if history == 0 {
                    dailyReport(compact:compact)
                } else if (history == 1 && g.months.isEmpty) || (history == 2 && g.weeks.isEmpty) {
                    VStack {
                        Spacer(minLength:0)
                        Text(history == 1 ? "No completed months yet." : "No completed weeks yet.")
                            .font(.callout).foregroundStyle(.secondary)
                        Spacer(minLength:0)
                    }.frame(maxWidth:.infinity,maxHeight:.infinity)
                } else {
                    ScrollView([.vertical,.horizontal],showsIndicators:true) {
                        periodGrid(history).padding(.trailing,6).padding(.bottom,6)
                    }
                    .scrollIndicators(.visible)
                    .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
                }
            }
            .padding(10)
            .frame(minWidth:width,maxWidth:width,maxHeight:.infinity,alignment:.topLeading)
            .background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:12))
        }
    }

    @ViewBuilder var actions:some View {
        if g.done {
            HStack {
                Text("Year complete").font(.title2.bold())
                Spacer()

                if saved {
                    Button("New game"){restart(confirmed:true)}
                } else {
                    Button("Retry save"){saveResult()}
                    Button("New game without saving"){restart(confirmed:true)}
                }
            }
            if let error=saveError {
                Text("Could not save or verify result: "+error).foregroundColor(.orange)
            }
            if let result=finalResult {
                let saleTotal = g.year.carSaleRevenueGrosz ?? 0
                let buyTotal = g.year.carPurchaseExpenseGrosz ?? 0
                Text("\(g.vehicle.rawValue) (\(g.activeFinancing.rawValue)) · Cash \(money(g.disposableBalanceGrosz)) · Net car value: \(carAssetSummaryText) · \(g.activeCar.rawValue) (\(g.activeCar.tariff))")
                    .font(.caption.bold()).foregroundStyle(gold)
                if g.startingLoanPrincipalGrosz > 0 {
                    Text("Loan: Start \(money(g.startingLoanPrincipalGrosz)) · Inst. \(money(g.loanInstallmentPaidGrosz)) · Prepay \(money(g.loanPrepaymentPaidGrosz)) (\(g.loanTransactions.count)×) · End bal. \(money(g.loanBalanceGrosz))")
                        .font(.caption).foregroundStyle(g.loanBalanceGrosz == 0 ? Color.mint : Color.orange)
                }
                if saleTotal > 0 || buyTotal > 0 {
                    Text("Car transactions (\(g.carTransactions.count/2)): Sale +\(money(saleTotal)) · Buy −\(money(buyTotal)) · Car odo \(number(g.activeCarOdometerKm,1)) km · Career odo \(number(g.odometerKm,1)) km")
                        .font(.caption).foregroundStyle(.mint)
                }
                Text("Odometer \(number(g.odometerKm,1)) km · Services \(g.serviceRecords.count) (\(money(g.year.serviceGrosz ?? 0))) · Rating \(number(g.rating,2)) / 5" + (g.servicePending ? " · Service pending" : ""))
                    .font(.caption.bold())
                    .foregroundStyle(g.servicePending ? Color.orange : Color.secondary)
                Text(saved ? "Result saved and verified" : "Result file").font(.headline)
                Text(result.file(in:session.resultsFolder).path).font(.caption).textSelection(.enabled)
            }
            if saved {
                VStack(alignment:.leading,spacing:4) {
                    HStack(spacing:6) {
                        Text("Local top 10").bold()
                        Spacer()
                        Picker("Level",selection:$rankingLevel) {
                            ForEach(Vehicle.allCases,id:\.self) { level in Text(level.rawValue).tag(level) }
                        }.labelsHidden().pickerStyle(.segmented).controlSize(.small).frame(width:165)
                    }
                    Picker("Rules",selection:$rankingBoard) {
                        ForEach(ScoreBoard.allCases,id:\.self) { board in Text(board.rawValue).tag(board) }
                    }.labelsHidden().pickerStyle(.segmented).controlSize(.small).frame(maxWidth:.infinity)
                }
                let leaders=Score.top(scores,for:rankingLevel,board:rankingBoard)
                if rankingError { Text("Could not read local results.") }
                else if leaders.isEmpty { Text("No completed \(rankingBoard.rawValue) years for this level.").font(.caption).foregroundStyle(.secondary) }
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

    var activePhaseLabel:String {
        if let s = g.shift {
            let todayRides = g.log.filter { $0.week == g.week && $0.day == g.day }.count
            return "Mid-shift (\(s.name) \(time(g.clock)) · \(todayRides) rides)"
        }
        if g.isServiceToday { return "Mandatory Service Day" }
        if g.plan[g.day] == .off { return "Day off" }
        return "Before \(g.plan[g.day].rawValue.lowercased()) shift"
    }

    @ViewBuilder var startupOverlay:some View {
        switch session.startupState {
        case .ready:
            EmptyView()
        case .resumePrompt(let save):
            ZStack {
                Color.black.opacity(0.68).ignoresSafeArea()
                VStack(alignment:.leading,spacing:10) {
                    HStack {
                        Label("Active game found · 0.35 PREVIEW", systemImage:"arrow.clockwise.circle.fill")
                            .font(.headline).foregroundStyle(gold)
                        Spacer()
                        Text(save.savedAt, format:.dateTime.year().month().day().hour().minute())
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Divider()
                    VStack(alignment:.leading,spacing:4) {
                        Text("\(g.vehicle.rawValue) (\(g.activeFinancing.rawValue)) · \(g.activeCar.rawValue) (\(g.activeCar.tariff) \(g.activeCar.farePercent)%)")
                            .font(.callout.bold())
                        Text("\(Season.monthName(g.monthIndex+1)) · Week \(g.week)/52 · \(Game.days[g.day]) · \(activePhaseLabel)")
                            .font(.caption.bold()).foregroundStyle(gold)
                        Text("Cash \(money(g.disposableBalanceGrosz)) · Energy \(Int(ceil(g.energy)))% · Fatigue \(number(g.fatigue,1))% · Rating \(number(g.rating,2))/5 · Odo \(number(g.odometerKm,1)) km")
                            .font(.caption).foregroundStyle(.secondary)
                        if g.startingLoanPrincipalGrosz > 0 {
                            Text("Loan balance \(money(g.loanBalanceGrosz)) · Net car value \(money(g.netCarValueGrosz))")
                                .font(.caption).foregroundStyle(.orange)
                        }
                    }
                    .padding(10).frame(maxWidth:.infinity,alignment:.leading)
                    .background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:8))
                    Text("Resume continues from the exact saved state (calendar, offers, RNG, car & finances) without extra draws. Starting a new game overwrites only the active save; completed annual reports and leaderboards are untouched.")
                        .font(.caption2).foregroundStyle(.secondary)
                    if let activeErr = session.activeSaveError {
                        Text("Save error (previous files preserved): " + activeErr)
                            .font(.caption.bold()).foregroundStyle(.orange)
                    }
                    HStack {
                        Button("New game…") { showNewGameConfirm = true }
                        Spacer()
                        Button("Resume") {
                            _ = session.resume()
                        }
                        .buttonStyle(PrimaryAction())
                        .keyboardShortcut(.defaultAction)
                    }
                }
                .padding(16)
                .frame(width:520)
                .background(Color(red:0.09,green:0.11,blue:0.15),in:RoundedRectangle(cornerRadius:12))
                .overlay(RoundedRectangle(cornerRadius:12).stroke(gold.opacity(0.35),lineWidth:1))
            }
        case .corruptSave(let error, let hasValidBackup):
            ZStack {
                Color.black.opacity(0.75).ignoresSafeArea()
                VStack(alignment:.leading,spacing:10) {
                    Label("Active save cannot be loaded", systemImage:"exclamationmark.triangle.fill")
                        .font(.headline).foregroundStyle(.orange)
                    Divider()
                    Text(error.localizedDescription)
                        .font(.callout.bold()).foregroundStyle(.orange)
                    Text(session.store.fileURL.path)
                        .font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                    Text("No silent reset was performed and the file was left untouched. Completed annual reports and leaderboards are stored separately and were not modified.")
                        .font(.caption).foregroundStyle(.secondary)
                    if let activeErr = session.activeSaveError {
                        Text(activeErr).font(.caption).foregroundStyle(.orange)
                    }
                    HStack {
                        Button("Retry load") { _ = session.retryLoad() }
                        if hasValidBackup {
                            Button("Restore last valid backup") {
                                if session.restoreBackup() {
                                    notice = "Restored last valid active game backup."
                                }
                            }
                            .buttonStyle(PrimaryAction())
                        }
                        Spacer()
                        Button("New game…") { showNewGameConfirm = true }
                    }
                }
                .padding(16)
                .frame(width:540)
                .background(Color(red:0.09,green:0.11,blue:0.15),in:RoundedRectangle(cornerRadius:12))
                .overlay(RoundedRectangle(cornerRadius:12).stroke(Color.orange.opacity(0.5),lineWidth:1))
            }
        }
    }

    var body:some View {
        ZStack {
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
                if let finalErr = session.finalResultSaveError, !g.done {
                    HStack(spacing:8) {
                        Text("Could not publish annual report (previous state & active save preserved): " + finalErr)
                            .foregroundColor(.orange).font(.caption.bold())
                        Spacer(minLength:4)
                        if session.hasPendingFinalRetry {
                            Button("Retry save") { saveResult() }
                                .controlSize(.small)
                        }
                    }
                }
                if let activeErr = session.activeSaveError {
                    HStack(spacing:8) {
                        Text("Autosave error (previous state & files preserved): " + activeErr)
                            .foregroundColor(.orange).font(.caption.bold())
                        if g.done && saved && session.store.hasAnySaveFile {
                            Spacer(minLength:4)
                            Button("Retry cleanup") { saveResult() }
                                .controlSize(.small)
                        }
                    }
                }
                if !notice.isEmpty { Text(notice).foregroundColor(gold).font(.caption) }
                VStack(alignment:.leading,spacing:2) {
                    HStack {
                        Text("Live totals (PLN) · Disposable = Taxi net − Car − Ins. − Service − Tax − Living + Car sale − Car buy − Loan prepay")
                            .font(.caption2).foregroundStyle(.secondary)
                        Spacer()
                        if !g.done {
                            Text("*Est. tax: current month 12% preview (not deducted until month end)")
                                .font(.caption2).foregroundStyle(.orange.opacity(0.9))
                        }
                    }.lineLimit(1)
                    report(0)
                }
                Divider()
                HStack(alignment:.top,spacing:gap) {
                    mapPanel
                    summaryPanel(width:sideWidth)
                }
                .frame(maxWidth:.infinity,maxHeight:.infinity)
                HStack {
                    Text("8 L/100 km · 6.50 PLN/L · Fee 10% · Tax 12%/mo (ex. car/prepay) · Ins 200/250/300 · Svc 15k · Market 80→40% · Loan 0% · Fictional")
                        .foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.82)
                    Spacer()
                    if !g.done {
                        Button("New game") { requestNewGame() }
                            .disabled(busy)
                            .help("Start a new game (asks for confirmation before overwriting the active saved game)")
                    }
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
        startupOverlay
        }
        .monospacedDigit()
        .frame(minWidth:960,idealWidth:1180,minHeight:660,idealHeight:780)
        .background(Color(red:0.075,green:0.095,blue:0.13))
        .sheet(isPresented:$showCarMarket) { carMarketSheet }
        .sheet(isPresented:$showLoanRepayment) { loanRepaymentSheet }
        .alert("Overwrite active saved game?", isPresented:$showNewGameConfirm) {
            Button("Cancel", role:.cancel) {}
            Button("Overwrite & start new game", role:.destructive) {
                restart(confirmed:true)
            }
        } message: {
            if case .corruptSave = session.startupState {
                Text("This will replace the unreadable active save file with a fresh January game. Completed annual reports and leaderboards will not be affected.")
            } else {
                Text("This will permanently overwrite your active saved game (\(Season.monthName(g.monthIndex+1)) · W\(g.week) · \(Game.days[g.day]), Cash \(money(g.disposableBalanceGrosz))). Completed annual reports and leaderboards will not be affected.")
            }
        }
        .onAppear {
            if session.recoveredCompletedResult != nil && notice.isEmpty {
                notice = "Previous completed year was already saved to rankings. Started a new game."
            }
        }
        .onDisappear { cancelSimulation() }
    }
}
