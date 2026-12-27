import SwiftUI
func number(_ x:Double,_ digits:Int=2)->String { String(format:"%.*f",digits,x).replacingOccurrences(of:".",with:",") }
func money(_ x:Int)->String { number(Double(x)/100)+" zł" }
func time(_ x:Int)->String { String(format:"%02d:%02d",x/60,x%60) }
let gold=Color(red:1,green:0.76,blue:0.16)
@main struct Taxi:App {
    var body: some Scene {
        Window("Symulator taksówkarza • PREVIEW 0.1",id:"taxi"){ Dashboard().preferredColorScheme(.dark) }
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
            Text("Tydzień zakończony").font(.title2.bold())
            Text("5 zmian  •  40 godzin  •  Wolne dni: \(g.off)  •  Zysk netto: "+money(g.revenue-g.cost))
            Button("Nowa gra"){g.reset()}.buttonStyle(.borderedProminent).tint(gold).foregroundColor(.black)
        } else if let s=g.shift {
            HStack {
                Text(s.name+"   "+time(g.clock)).font(.title2.bold())
                Spacer()
                Text("Praca  "+time(g.elapsed)+" / 08:00    •    Kursy dziś: \(g.log.filter{$0.day==g.day}.count)")
            }
            if let r=g.next {
                HStack {
                    Button("Wykonaj kurs  •  "+money(r.fare)){g.drive()}.buttonStyle(.borderedProminent).tint(gold).foregroundColor(.black).controlSize(.large)
                    Text("\(number(r.km,1)) km   •   \(r.wait) min oczekiwania + \(r.minutes) min jazdy")
                }
            } else { Text("Kolejny kurs nie zmieści się w limicie zmiany.").foregroundColor(gold) }
            Button("Zakończ zmianę  •  oczekiwanie do końca: \(480-g.elapsed) min"){g.finish()}
        } else {
            Text("Wybierz zmianę").font(.headline)
            HStack {
                choice(.morning,"Krótsze kursy, mniejsze zmęczenie")
                choice(.evening,"Dłuższe kursy, większe zmęczenie")
                Button("Dzień wolny (\(2-g.off))"){g.skip()}.disabled(g.off==2)
            }
        }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:16){
            HStack {
                Text("TAXI").font(.title.bold().italic()).foregroundColor(.black).padding(7).background(gold,in:RoundedRectangle(cornerRadius:6))
                Text(g.done ? "Podsumowanie tygodnia" : Game.days[g.day]).font(.title.bold())
                Spacer()
                Text("Ukończone zmiany  \(g.worked) / 5")
                Divider().frame(height:22)
                Text("Energia  \(Int(g.energy.rounded()))%")
                ProgressView(value:g.energy,total:100).frame(width:80).tint(gold)
            }
            VStack(alignment:.leading,spacing:12){actions}.frame(maxWidth:.infinity,minHeight:104,alignment:.leading).padding().background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:12))
            Text("W TYM TYGODNIU   /   "+time(g.totalMinutes)+" godz.").font(.caption.bold()).foregroundStyle(.secondary)
            HStack {
                metric("Kursy",String(g.log.count))
                metric("Dystans",number(g.distance,1)+" km")
                metric("Przychód",money(g.revenue))
                metric("Paliwo",money(g.cost))
                metric("Zysk netto",money(g.revenue-g.cost),true)
            }
            Divider()
            Text("Dziennik kursów").font(.headline)
            Table(Array(g.log.reversed())){
                TableColumn("Nr"){e in Text(String(e.id))}.width(40)
                TableColumn("Dzień"){e in Text(Game.days[e.day])}
                TableColumn("Koniec"){e in Text(time(e.end))}
                TableColumn("Czekanie"){e in Text("\(e.ride.wait) min")}
                TableColumn("Jazda"){e in Text("\(e.ride.minutes) min")}
                TableColumn("Dystans"){e in Text(number(e.ride.km,1)+" km")}
                TableColumn("Kwota"){e in Text(money(e.ride.fare))}
                TableColumn("Paliwo"){e in Text(money(e.ride.fuel))}
            }.frame(minHeight:165)
            Text("Własne auto   •   8 l/100 km   •   6,50 zł/l   •   Taryfa 7 zł + 2,60 zł/km   •   Parametry fikcyjne").foregroundStyle(.secondary)
        }.monospacedDigit().padding(24).frame(minWidth:870,idealWidth:940,minHeight:600,idealHeight:680).background(Color(red:0.075,green:0.095,blue:0.12))
    }
}
