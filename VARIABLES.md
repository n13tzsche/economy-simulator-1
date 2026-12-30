# Rejestr zmiennych • Taxi 0.38

Jeden wiersz oznacza pole, profil albo regułę, także wpisaną wprost w funkcję. Typ przy funkcji oznacza wynik lub typ zmienianego stanu. Nazwy argumentów po init wskazują wejścia. Parametry obejmują fikcyjne ustawienia gry i syntetyczne rozkłady. Jedynymi pomiarami są wagi IMGW. RNG opisuje mechanizm losowania. Wartości po ukośniku dla Shift oznaczają rano / wieczór. Zakresy obustronnie domknięte poza zapisem ..<. Div oznacza dzielenie całkowite. Punkty energii i zmęczenia mają zakres 0…100.

Stałe obowiązują od uruchomienia do zmiany kodu. Pochodne są obliczane przy odczycie. Reset tworzy nową grę. Ride powstaje przy ofercie, Entry przy wykonaniu, ShiftTrace przy zamknięciu zmiany, Summary przy zestawieniu okresu, Result po ostatniej niedzieli. Pola kopii dziedziczą zakres źródła. Sumy pustych zbiorów wynoszą zero.

Pomijamy lokalne liczniki, kolory, Weather.symbol, formatowanie, stan okien, komunikaty i dane testowe, bo nie sterują modelem. Po zmianie deklaracji, literału, wzoru lub zapisu popraw odpowiedni wiersz, wersję, liczniki i testy w tej samej iteracji.


## Ekonomia

| Plik | Nazwa | Rodzaj | Typ | Jednostka | Wartość, moment i wpływ |
|---|---|---|---|---|---|
| Model.swift | `Rules.price` | PARAMETR | `Double` | PLN/l | 6,50 → paliwo |
| Model.swift | `Rules.consumption` | PARAMETR | `Double` | l/100km | 8 → koszt dystansu |
| Model.swift | `Rules.base` | PARAMETR | `Double` | PLN | 7 → opłata początkowa |
| Model.swift | `Rules.rate` | PARAMETR | `Double` | PLN/km | 2,60 → składnik dystansowy |
| Model.swift | `Shift.farePercent(day:)` | PARAMETR | `Int` | % | pt/sob (4,5) 100, poza nimi start poranny 95, inny 90 → oferta |
| Model.swift | `Ride.fullFare` | POCHODNA | `Int` | gr | round((base + km × rate) × 100) |
| Model.swift | `Ride.fare` | POCHODNA | `Int` | gr | fullFare × farePercent dnia, potem × conditions.farePercent, × carModel.farePercent, na końcu × (100 + surgePercent). Każdy etap (kwota × procent + 50) div 100 |
| Model.swift | `Ride.fee` | PARAMETR | `Int` | gr | prowizja 10% ceny końcowej, (fare + 5) div 10 |
| Model.swift | `Ride.fuel` | POCHODNA | `Int` | gr | round(km × consumption × price), przeliczenia na grosze i na 100 km znoszą się |
| Model.swift | `Rules.taxRatePercent` | PARAMETR | `Int` | % | 12 → fikcyjny miesięczny podatek od dodatniego dochodu kierowcy (po paliwie, prowizji, koszcie auta, ubezpieczeniu i serwisie, przed kosztami życia) |
| Model.swift | `Rules.incomeTax(base:)` | POCHODNA | `Int` | gr | dla podstawy > 0: (base × taxRatePercent + 50) div 100 (half-up), inaczej 0; naliczany raz na koniec każdego z 12 miesięcy bez przenoszenia strat |

## Koszty życia

Parametry fikcyjne. Rozliczenie przy zamknięciu każdego dnia, także wolnego. Źródłem są Game.completed, Game.day oraz Game.lifestyles w Model.swift. Wartości w kolejności Basic / Standard / Premium. Nie ma dodatkowego licznika ani salda przenoszonego na kolejną grę. Wszystkie kwoty naliczone zaczynają się od zera. W trakcie zmiany saldo uwzględnia bieżące kursy.

| Plik | Nazwa | Rodzaj | Typ | Jednostka | Wartość, moment i wpływ |
|---|---|---|---|---|---|
| Model.swift | `Rules.billingPeriodDays` | PARAMETR | `Int` | dni | 28 dni dla kontroli 0.24 i domyślnych argumentów. W grze okres wyznacza monthDays |
| Model.swift | `Tier.housingPlan` | PARAMETR | `(grosz:Int, quality:Double)` | gr/okres, mnożnik | Basic (150000,0.75), Standard (225000,0.875), Premium (300000,1). Jakość dotyczy obu efektów snu po pracy |
| Model.swift | `Game.housing` | POCHODNA | `Tier` | klasa | housingHistory[monthIndex], Premium po resecie, wybór na początku miesiąca |
| Model.swift | `Game.canSetHousing` | POCHODNA | `Bool` | dostęp | week == monthStart + 1 i canSetLifestyle. Blokada do następnego miesiąca od pierwszej zmiany lub zamkniętego dnia |
| Results.swift | `Result.housing` | STAN | `Tier?` | klasa | kopia Game.housing po finale, nil do 0.20 włącznie |
| Model.swift | `Tier` | SYSTEMOWE | `String` | poziom | Basic, Standard lub Premium, niezależnie dla każdej kategorii |
| Model.swift | `Tier.foodPlan` | PARAMETR | `(grosz:Int, energy:Double)` | gr/dzień, pkt/noc | (6000,40) / (8000,50) / (10000,60), baza snu po pracy |
| Model.swift | `Tier.entertainmentPlan` | PARAMETR | `(grosz:Int, relief:Double)` | gr/dzień, mnożnik | (0,0.8) / (2000,1) / (4000,1.2), ulga po pracy i w wolne |
| Model.swift | `Lifestyle.food` | STAN | `Tier` | poziom | domyślnie Standard, wybór tygodniowy → foodPlan |
| Model.swift | `Lifestyle.entertainment` | STAN | `Tier` | poziom | domyślnie Standard, wybór tygodniowy → entertainmentPlan |
| Model.swift | `Game.lifestyles` | STAN | `[Lifestyle]` | 52 tygodnie | start i reset Standard, setLifestyle aktualizuje bieżący tydzień i kolejne, wcześniejsze bez zmian |
| Model.swift | `Game.lifestyle` | POCHODNA | `Lifestyle` | tydzień | lifestyles[week − 1], do naliczania kosztów i odpoczynku |
| Model.swift | `Game.canSetLifestyle` | POCHODNA | `Bool` | blokada | gra trwa, poniedziałek przed rozpoczęciem zmiany lub rozliczeniem wolnego |
| Model.swift | `Game.plannedCosts` | POCHODNA | `Int` | gr | bieżący miesiąc wg housing i lifestyles, 28 lub 35 dni, domyślnie 580000 lub 650000 |
| Results.swift | `LivingCosts.closedDays` | POCHODNA | `Int` | dni | dzień tygodnia 0…7, suma w miesiącu 0…28 lub 35 i roku 0…364 |
| Results.swift | `LivingCosts.housingGrosz` | POCHODNA | `Int` | gr | GameCalendar.accrual od ceny miesięcznej, także dni wolne. Suma za rok obejmuje 12 czynszów |
| Results.swift | `LivingCosts.foodGrosz` | POCHODNA | `Int` | gr | suma foodPlan.grosz × liczba zamkniętych dni danego tygodnia |
| Results.swift | `LivingCosts.entertainmentGrosz` | POCHODNA | `Int` | gr | suma entertainmentPlan.grosz × liczba zamkniętych dni danego tygodnia |
| Results.swift | `LivingCosts.totalLivingCostsGrosz` | POCHODNA | `Int` | gr | suma trzech kategorii, 0…173000 za tydzień, 0…790000 za miesiąc, 0…8696000 za rok |
| Results.swift | `LivingCosts.disposableBalanceGrosz` | POCHODNA | `Int` | gr | Summary.netGrosz − vehicleCostGrosz − insuranceGrosz − serviceGrosz − taxGrosz − totalLivingCostsGrosz + carSaleRevenueGrosz − carPurchaseExpenseGrosz − loanPrepaymentGrosz (w 0.31–0.33 bez nadpłat kredytu, w 0.29–0.30 bez przepływów kapitałowych, w 0.28 bez serwisu, do 0.26 bez ubezpieczenia, serwisu i podatku, do 0.21 od netGrosz), może być ujemne, bez wpływu na pracę i sen |
| Results.swift | `Summary.living` | POCHODNA | `LivingCosts?` | okres | zestawienie tygodnia, miesiąca lub roku przy odczycie i zapisie, nil w starszym JSON 0.17 |

## Czas i kalendarz

| Plik | Nazwa | Rodzaj | Typ | Jednostka | Wartość, moment i wpływ |
|---|---|---|---|---|---|
| Model.swift | `Rules.limit` | PARAMETR | `Int` | min | 480 → sufit pracy łącznie z oczekiwaniem |
| Model.swift | `Shift.start` | PARAMETR | `Int` | h | 7 / 16 → początek zegara i identyfikacja taryfy |
| Model.swift | `Game.days` | SYSTEMOWE | `[String]` | dni | Monday…Sunday, indeks 0…6 |
| Model.swift | `Game.closeDay()` | PARAMETR | `Int` | dni | 7 → zamknięcie tygodnia po niedzieli; na tygodniu kończącym miesiąc (W4, W8, W13…W52) rozlicza jednorazowo miesięczny podatek `Rules.incomeTax` od pełnej podstawy miesiąca (po koszcie auta, ubezpieczeniu i serwisie), a dla kredytu przełącza `activeFinancing = .owned` gdy ostatnia rata zeruje saldo lub aktualizuje `monthlyLoanInstallmentCapGrosz` na kolejny miesiąc; zeruje worked, off i serviced, ustawia nowy plan (oraz `plan[0] = .service`, gdy `servicePending` i gra trwa) |
| Model.swift | `Game.done` | POCHODNA | `Bool` | — | weeks.count == lifestyles.count, po 52 tygodniach (4 w kontroli) blokuje dalsze działania |
| Model.swift | `Game.week` | POCHODNA | `Int` | tydz. | min(weeks.count + 1, 52) |
| Model.swift | `Game.day` | POCHODNA | `Int` | dzień | worked + off + serviced, chwilowo 7 przy zamykaniu, po finale 0 |
| Model.swift | `Game.elapsed` | STAN | `Int` | min | 0 → czas jazdy i czekania do shiftLimit, reset przy końcu zmiany |
| Model.swift | `Game.idle` | STAN | `Int` | min | 0 → suma pozostałych minut dopisanych przez finish bez kursu |
| Model.swift | `Game.clock` | POCHODNA | `Int` | min | start × 60 + elapsed od północy, bez zmiany 0 |
| Model.swift | `Game.totalMinutes` | POCHODNA | `Int` | min | suma traces.minutes + elapsed, 0…124800 |
| Model.swift | `Shift.availableMinutes(energy:)` | POCHODNA | `Int` | min | min(limit, ceil(energia × limit / fatigue zmiany)) |
| Model.swift | `Game.shiftLimit` | POCHODNA | `Int` | min | bez zmiany 0, inaczej availableMinutes dla startEnergy |

## Pogoda i prognoza

| Plik | Nazwa | Rodzaj | Typ | Jednostka | Wartość, moment i wpływ |
|---|---|---|---|---|---|
| Weather.swift | `Weather.counts` | DANE ZEWNĘTRZNE | `[(dry:Int,rain:Int,snow:Int)]` | dni | wagi od stycznia do grudnia, patrz tabela IMGW |
| Weather.swift | `Weather.credits` | SYSTEMOWE | `String` | tekst | dwie formuły źródłowe IMGW w informacji o pogodzie |
| Weather.swift | `Weather` | SYSTEMOWE | `String` | klasa | dry/rain/snow → Dry/Rain/Snow |
| Weather.swift | `Season.monthNumber` | SYSTEMOWE | `Int` | miesiąc | 1 dla roku (styczeń), los 1…12 lub wskazany miesiąc w kontroli |
| Weather.swift | `Season.name` | POCHODNA | `String` | tekst | angielska nazwa pod indeksem monthNumber − 1 |
| Weather.swift | `Season.days` | STAN | `[Conditions]` | dni | 364 niezależne losowania wg miesiąca gry ze zwracaniem przy starcie, stałe przez grę |
| Weather.swift | `Conditions.weather` | ROZKŁAD / RNG | `Weather` | klasa | start, los 0..<suma wag, kolejno przedziały dry, rain, snow |
| Weather.swift | `Conditions.farePercent` | PARAMETR | `Int` | % | start, dry wg Conditions.dry, rain 105…115, snow 115…130 jednostajnie na dzień → fare |
| Weather.swift | `Conditions.dry` | PARAMETR | `Conditions` | % | Dry i 100 → neutralny wariant |
| Weather.swift | `Conditions.drivingMinutes(_:)` | PARAMETR | `Int` | min | przy ofercie Dry/Rain/Snow odpowiednio 100/110/120%, (bazowe min × procent + 99) div 100 |
| Weather.swift | `Forecast.accuracy` | PARAMETR | `[Int]` | % | pon.–niedz. 100/90/85/80/75/70/65, indeks dnia modulo 7 |
| Weather.swift | `Forecast.generate(for:seed:)` | ROZKŁAD / RNG | `[Weather]` | dni | start, los 0…99 poniżej accuracy daje trafienie, inaczej wagi bez klasy faktycznej, przy zerowej sumie wynik faktyczny |
| Model.swift | `Game.season` | STAN | `Season` | miesiąc | warunki roku generowane przy starcie, 28 dni tylko w kontroli |
| Model.swift | `Game.forecast` | STAN | `[Weather]` | dni | wynik Forecast.generate dla sezonu, stały przez 364 dni |
| Model.swift | `Game.today` | POCHODNA | `Conditions` | dzień | season.days[weeks.count × 7 + day], po finale indeks 363 |
| Model.swift | `Game.shownWeather(_:)` | POCHODNA | `Weather` | klasa | (week − 1) × 7 + indeks, do dziś i po finale faktyczna, później prognoza |

## Losowość i RNG

| Plik | Nazwa | Rodzaj | Typ | Jednostka | Wartość, moment i wpływ |
|---|---|---|---|---|---|
| Model.swift | `Game.seed` | ROZKŁAD / RNG | `UInt64` | ziarno | start 1…UInt64.max losowo lub podane, zmienia się przy draw |
| Model.swift | `Game.draw(_:)` | ROZKŁAD / RNG | `Int` | los | przy ofercie czas bazowy potem czekanie, seed ← seed × 6364136223846793005 + 1 modulo 2⁶⁴, dolny kraniec + (seed >> 32) modulo liczebność |
| Model.swift | `Game.init.forecastSeed` | ROZKŁAD / RNG | `UInt64` | ziarno | start, pełny zakres losowo lub podane → osobny generator prognozy |
| Weather.swift | `Season.init.seed` | ROZKŁAD / RNG | `UInt64` | ziarno | start, pełny zakres losowo lub podane → generator pogody wg miesiąca |
| Weather.swift | `WeatherRandom.state` | ROZKŁAD / RNG | `UInt64` | stan | początkowo ziarno danego strumienia, każdy next dodaje 0x9E3779B97F4A7C15 modulo 2⁶⁴ |
| Weather.swift | `WeatherRandom.next()` | ROZKŁAD / RNG | `UInt64` | los | SplitMix64, kolejne XOR z przesunięciem w prawo 30/27/31, po pierwszych dwóch mnożenie modulo 2⁶⁴ przez 0xBF58476D1CE4E5B9 i 0x94D049BB133111EB |

## Gracz i regeneracja

| Plik | Nazwa | Rodzaj | Typ | Jednostka | Wartość, moment i wpływ |
|---|---|---|---|---|---|
| Model.swift | `Shift.fatigue` | PARAMETR | `Double` | pkt/zmianę | 42 / 65 → zużycie energii, także za czekanie |
| Model.swift | `Game.startEnergy` | STAN | `Double` | pkt | 100, kopia energy przy starcie zmiany → limit i zużycie |
| Model.swift | `Game.energy` | STAN | `Double` | pkt | 100, po advance max(0, startEnergy − Shift.fatigue × elapsed / limit), po śnie min(100, endEnergy + sleepRecovery) |
| Model.swift | `Game.fatigue` | STAN | `Double` | pkt | 0, po pracy max(0, beforeSleep − nightRelief), stałe podczas jazdy |
| Model.swift | `Rules.fatigueGain(_:)` | PARAMETR | `Double` | pkt | koniec pracy, spent = startEnergy − endEnergy, przyrost = spent/10 + 0.15 × max(0, spent − 50) |
| Model.swift | `Rules.beforeSleep(fatigue:spent:)` | POCHODNA | `Double` | pkt | koniec pracy, ogranicz fatigue + fatigueGain do 0…100 → podstawa snu |
| Model.swift | `Rules.sleepRecovery(_:food:housing:)` | PARAMETR | `Double` | pkt | raz po pracy, ogranicz housingPlan.quality × foodPlan.energy × (1 − fatigueBeforeSleep / 100) do 0…foodPlan.energy. Szacunek używa Game.fatigue |
| Model.swift | `Rules.nightRelief(_:entertainment:housing:)` | PARAMETR | `Double` | pkt | raz po pracy, endEnergy ≥50 daje 5, ≥25 i <50 daje 2,5, niżej 1,25. Wynik × entertainmentPlan.relief × housingPlan.quality |
| Model.swift | `Game.simulateDay()` | PARAMETR | `Double` | pkt | wolne → energy = 100 i fatigue = max(0, fatigue − 10 × entertainmentPlan.relief), bez snu |

## Plan pracy

| Plik | Nazwa | Rodzaj | Typ | Jednostka | Wartość, moment i wpływ |
|---|---|---|---|---|---|
| Model.swift | `Choice` | SYSTEMOWE | `String` | opcja | morning / evening / off / service → Morning, Evening, Day off, Service |
| Model.swift | `Choice.shift` | POCHODNA | `Shift?` | profil | odpowiedni Shift albo nil dla off i service |
| Model.swift | `Shift.name` | SYSTEMOWE | `String` | tekst | Morning / Evening → nazwa zmiany |
| Model.swift | `Shift.morning` | PARAMETR | `Shift` | profil | stały zestaw pierwszych wartości pól Shift |
| Model.swift | `Shift.evening` | PARAMETR | `Shift` | profil | stały zestaw drugich wartości pól Shift |
| Model.swift | `Game.defaultPlan` | PARAMETR | `[Choice]` | tydzień | pięć poranków i dwa dni wolne → początek tygodnia |
| Model.swift | `Game.plan` | STAN | `[Choice]` | dni | defaultPlan → zmiana przez setPlan, siedem pozycji; obowiązkowy Service Day wpisuje `.service` z blokadą edycji |
| Model.swift | `Game.completed` | STAN | `[Choice]` | dni | puste → dopisz rzeczywistą decyzję przy closeDay (w tym `.service`), do 364 |
| Model.swift | `Game.planned` | POCHODNA | `Int` | zmiany | liczba pozycji plan ze zmianą roboczą (`shift != nil`), 0…5, obejmuje minione, wyklucza `.off` i `.service` |
| Model.swift | `Game.editable(_:)` | POCHODNA | `Bool` | — | w trakcie gry poprawny indeks niebędący `.service`, przyszły albo dziś przed startem |
| Model.swift | `Game.canPlan(_:on:)` | PARAMETR | `Bool` | — | `choice != .service`, editable i (wolne lub już zmiana robocza lub planned < 5), startToday wymaga ponadto worked < 5 i `!isServiceToday` |
| Model.swift | `Game.shift` | STAN | `Shift?` | profil | nil → plan[day].shift przy starcie → nil po finish |
| Model.swift | `Game.worked` | STAN | `Int` | zmiany | 0…5, +1 po pracy, reset tygodniowy |
| Model.swift | `Game.off` | STAN | `Int` | dni | 0…7, +1 po odpoczynku, reset tygodniowy |
| Model.swift | `Game.finishedShifts` | POCHODNA | `Int` | zmiany | completed ze zmianą roboczą (`shift != nil`), 0…260, bez `.off` i `.service` |

## Kursy i księgowość

| Plik | Nazwa | Rodzaj | Typ | Jednostka | Wartość, moment i wpływ |
|---|---|---|---|---|---|
| Model.swift | `Shift.duration` | PARAMETR | `ClosedRange<Int>` | min | 10…23 / 24…44 → draw przed pogodą |
| Model.swift | `Shift.wait` | PARAMETR | `ClosedRange<Int>` | min | 2…6 / 4…10 → draw niezależnie od pogody |
| Model.swift | `Shift.speed` | PARAMETR | `Int` | km/h | 26 / 35 → dystans |
| Model.swift | `Game.offers` | STAN | `[Ride]` | kursy | puste poza zmianą, podczas pracy stała trójka do wyboru lub zakończenia zmiany |
| Model.swift | `Game.offer()` | PARAMETR | `Void` | liczba ofert | 3 kursy po starcie i po przejeździe przy dodatniej energii, po dwa losowania na kurs. Brak wykonalnych → finish |
| Model.swift | `Game.firstAvailable` | POCHODNA | `Int?` | indeks | pierwszy indeks 0…2 spełniający canDrive albo nil, używany przez symulację i skrót |
| Model.swift | `Game.next` | POCHODNA | `Ride?` | oferta | offers pod firstAvailable lub nil |
| Model.swift | `Game.drive(_:batch:)` | POCHODNA | `Void` | wybór | indeks Int 0…2 i batch UInt64 równy Game.seed po losowaniu zestawu. Przy kliknięciu ignoruje nieaktualny zestaw i niewykonalny indeks |
| Model.swift | `Game.canDrive(_:)` | POCHODNA | `Bool` | warunek | aktywna zmiana i poprawny indeks, end = elapsed + ride.time, wymaga end ≤ limit i end × Shift.fatigue ≤ startEnergy × limit, bez zaokrąglenia budżetu |
| Model.swift | `Ride.minutes` | POCHODNA | `Int` | min | drivingMinutes dla losu duration |
| Model.swift | `Ride.wait` | POCHODNA | `Int` | min | w roku gry `Demand.wait` dla losu z `Shift.wait` i `todayEffectiveOccupancy`; w kontroli 0.24 dla `todayDemand` |
| Model.swift | `Ride.tenths` | POCHODNA | `Int` | 0,1km | round(bazowe min × speed / 6), niezależne od pogody |
| Model.swift | `Ride.farePercent` | POCHODNA | `Int` | % | Shift.farePercent dla dnia kursu |
| Model.swift | `Ride.conditions` | STAN | `Conditions` | dzień | domyślnie .dry, w ofercie kopia today |
| Model.swift | `Ride.km` | POCHODNA | `Double` | km | tenths / 10 |
| Model.swift | `Ride.time` | POCHODNA | `Int` | min | minutes + wait → zegar i energia |
| Model.swift | `Game.log` | STAN | `[Entry]` | kursy | puste → dopisz po drive, bez niezrealizowanych ofert |
| Model.swift | `Entry.id` | SYSTEMOWE | `Int` | numer | log.count + 1 przed dopisaniem |
| Model.swift | `Entry.week` | STAN | `Int` | tydz. | Game.week |
| Model.swift | `Entry.day` | STAN | `Int` | dzień | Game.day |
| Model.swift | `Entry.end` | STAN | `Int` | min | Game.clock po advance |
| Model.swift | `Entry.ride` | STAN | `Ride` | kurs | kopia wybranego kursu z offers |
| Model.swift | `Game.revenue` | POCHODNA | `Int` | gr | suma fare z log |
| Model.swift | `Game.cost` | POCHODNA | `Int` | gr | suma fuel z log |
| Model.swift | `Game.fees` | POCHODNA | `Int` | gr | suma fee z log |
| Model.swift | `Game.net` | POCHODNA | `Int` | gr | revenue − cost − fees |
| Model.swift | `Game.distance` | POCHODNA | `Double` | km | suma tenths z log / 10 |

## Wyniki i zapis

| Plik | Nazwa | Rodzaj | Typ | Jednostka | Wartość, moment i wpływ |
|---|---|---|---|---|---|
| Model.swift | `Game.id` | SYSTEMOWE | `UUID` | klucz | nowy UUID przy starcie i resecie → nazwa pliku |
| Model.swift | `Game.weeks` | STAN | `[Summary]` | tygodnie | puste → dopisz current po niedzieli, do 52 |
| Model.swift | `Game.traces` | STAN | `[ShiftTrace]` | zmiany | puste → dopisz po finish, do 260 |
| Model.swift | `Game.current` | POCHODNA | `Summary` | tydzień | log i traces bieżącego tygodnia, minuty zmian + elapsed, aktualne wskaźniki |
| Model.swift | `Game.month` | POCHODNA | `Summary` | miesiąc | zamknięte tygodnie od monthStart oraz current podczas gry, po finale grudzień |
| Results.swift | `ShiftTrace.Reason` | SYSTEMOWE | `String` | kod | limit lub exhausted |
| Results.swift | `ShiftTrace.week` | STAN | `Int` | tydz. | Game.week |
| Results.swift | `ShiftTrace.day` | STAN | `Int` | dzień | Game.day |
| Results.swift | `ShiftTrace.shift` | STAN | `Choice` | profil | plan[day] poza off |
| Results.swift | `ShiftTrace.minutes` | STAN | `Int` | min | elapsed przed resetem |
| Results.swift | `ShiftTrace.rides` | POCHODNA | `Int` | kursy | liczba ostatnich wpisów log z tego tygodnia i dnia |
| Results.swift | `ShiftTrace.startEnergy` | STAN | `Double` | pkt | Game.startEnergy |
| Results.swift | `ShiftTrace.endEnergy` | STAN | `Double` | pkt | energy przed snem |
| Results.swift | `ShiftTrace.energyAfterSleep` | STAN | `Double` | pkt | energy po śnie |
| Results.swift | `ShiftTrace.startFatigue` | STAN | `Double` | pkt | Game.fatigue przed przyrostem |
| Results.swift | `ShiftTrace.fatigueBeforeSleep` | STAN | `Double` | pkt | wynik Rules.beforeSleep |
| Results.swift | `ShiftTrace.fatigueAfterSleep` | STAN | `Double` | pkt | Game.fatigue po uldze |
| Results.swift | `ShiftTrace.reason` | POCHODNA | `Reason` | kod | exhausted dla endEnergy = 0, inaczej limit |
| Results.swift | `Summary.rides` | POCHODNA | `Int` | kursy | liczba wpisów okresu |
| Results.swift | `Summary.minutes` | POCHODNA | `Int` | min | czas z current lub month |
| Results.swift | `Summary.distanceTenthsKm` | POCHODNA | `Int` | 0,1km | suma tenths |
| Results.swift | `Summary.revenueGrosz` | POCHODNA | `Int` | gr | suma fare |
| Results.swift | `Summary.fuelGrosz` | POCHODNA | `Int` | gr | suma fuel |
| Results.swift | `Summary.feesGrosz` | POCHODNA | `Int` | gr | suma fee |
| Model.swift | `Vehicle` | PARAMETR | `String` | wariant | Niezmienny startowy poziom trudności (ranking, auto i finansowanie startowe): Easy, Medium, Hard |
| Model.swift | `Vehicle.profile.model` | PARAMETR | `String` | model | Model startowy wariantu: Easy / Medium / Hard → Toyota Yaris / Toyota Corolla / Toyota Camry |
| Model.swift | `Vehicle.profile.tariff` | PARAMETR | `String` | klasa | Taryfa startowa wariantu: Basic / Comfort / Premium |
| Model.swift | `Vehicle.profile.percent` | PARAMETR | `Int` | % | Mnożnik startowy 100 / 105 / 110 od kwoty po pogodzie, przed prowizją |
| Model.swift | `Ride.vehicle` | STAN | `Vehicle` | wariant | Kopia startowego `Game.vehicle` przy tworzeniu oferty, domyślnie Easy (taryfę kursu wyznacza `Ride.carModel`) |
| Results.swift | `Result.vehicleModel` | STAN | `String?` | model | Końcowy aktywny model auta (`activeCar.rawValue`, do 0.30 `vehicle.profile.model`), przed 0.23 nil |
| Results.swift | `Result.tariff` | STAN | `String?` | klasa | Końcowa aktywna taryfa (`activeCar.tariff`, do 0.30 `vehicle.profile.tariff`), przed 0.23 nil |
| Model.swift | `Vehicle.rentalGrosz` | PARAMETR | `Int` | gr/zmianę | 7000 za zamkniętą zmianę w najmie (`.rental`), również krótką lub bez kursów; 0 po przejściu na własność |
| Model.swift | `Vehicle.installmentGrosz` | PARAMETR | `Int` | gr/okres | 200000 za miesiąc gry w kredycie (`.loan`), także bez pracy |
| Model.swift | `Vehicle.easyInsuranceGrosz` | PARAMETR | `Int` | gr/okres | 20000 (200 PLN/mies.) ubezpieczenia startowego własnego Yaris Easy, także bez pracy |
| Model.swift | `Vehicle.hardInsuranceGrosz` | PARAMETR | `Int` | gr/okres | 30000 (300 PLN/mies.) ubezpieczenia własnego Camry na kredyt Hard, także bez pracy |
| Model.swift | `Vehicle.monthlyInsuranceGrosz` | POCHODNA | `Int` | gr/okres | Ubezpieczenie dla auta i finansowania startowego: Easy 20000, Medium 0, Hard 30000 (bieżące wg `activeFinancing`) |
| Model.swift | `Vehicle.insuranceCost(days:period:offset:)` | POCHODNA | `Int` | gr | `startingFinancing.insuranceCost` dla auta startowego (28/35 dni) |
| Model.swift | `Vehicle.cost(days:shifts:period:offset:)` | POCHODNA | `Int` | gr | Deleguje do `startingFinancing.cost`: Easy 0, Medium rentalGrosz × zmiany, Hard rata kredytu |
| Model.swift | `Game.vehicle` | STAN | `Vehicle` | wariant | Niezmienny startowy poziom trudności (start i reset Easy, blokada po starcie roku; wyznacza kategorię rankingu także po zakupie auta w Medium) |
| Model.swift | `Game.canSetVehicle` | POCHODNA | `Bool` | blokada | Początkowo true, `completed.isEmpty && carTransactions.isEmpty && loanTransactions.isEmpty && canSetLifestyle` |
| Model.swift | `Game.plannedVehicleGrosz` | POCHODNA | `Int` | gr/okres | `activeFinancing.cost` dla bieżącego miesiąca (zamknięte zmiany + reszta planu bez Service Day + 5/tyg., z limitem `currentMonthLoanInstallmentCapGrosz` dla `.loan`; 0 dla `.owned`) |
| Model.swift | `Game.plannedInsuranceGrosz` | POCHODNA | `Int` | gr/okres | `activeMonthlyInsuranceGrosz` dla roku gry (własne: Yaris 20000, Corolla 25000, Camry 30000; najem 0; kredyt Camry 30000), 0 w kontroli 28 dni |
| Model.swift | `Game.currentMonthTaxableGrosz` | POCHODNA | `Int` | gr | podstawa opodatkowania bieżącego miesiąca: `month.netGrosz − vehicleCostGrosz − insuranceGrosz − serviceGrosz` (wyklucza przepływy kapitałowe rynku aut) |
| Model.swift | `Game.estimatedMonthTaxGrosz` | POCHODNA | `Int` | gr | prognoza 12% podatku otwartego miesiąca (`Rules.incomeTax` od `currentMonthTaxableGrosz`); 0 po finale lub w kontroli; niepomniejszająca salda przed końcem miesiąca |
| Results.swift | `Summary.vehicleCostGrosz` | POCHODNA | `Int?` | gr | `effectiveFinancing.cost` dla zamkniętych dni i liczby śladów zmian okresu (0 po przejściu Medium na własność). Od 0.22, wcześniej nil |
| Results.swift | `Summary.afterVehicleGrosz` | POCHODNA | `Int?` | gr | netGrosz − vehicleCostGrosz. Do 0.21 nil |
| Results.swift | `Summary.insuranceGrosz` | POCHODNA | `Int?` | gr | `effectiveFinancing.insuranceCost(for:)` dla aktywnego auta i finansowania okresu od 0.28 (własne: 20000/25000/30000 miesięcznie, najem 0, kredyt 30000); nil przed 0.28 i w kontroli 0.24 |
| Results.swift | `Summary.taxGrosz` | POCHODNA | `Int?` | gr | faktycznie rozliczony 12% podatek miesięczny od 0.28 (bez przepływów kapitałowych rynku aut; 0 w tygodniach niekończących miesiąca i w bieżącym otwartym miesiącu; suma 12 miesięcznych obliczeń w roku); nil przed 0.28 i w kontroli 0.24 |
| Results.swift | `Result.vehicle` | STAN | `Vehicle?` | wariant | Kopia niezmiennego startowego `Game.vehicle` po 364 dniach (kategoria rankingu, także gdy Medium przejdzie na własność). Do 0.21 nil |
| Results.swift | `Summary.netGrosz` | POCHODNA | `Int` | gr | revenueGrosz − fuelGrosz − feesGrosz |
| Results.swift | `Summary.endEnergyPercent` | POCHODNA | `Double` | pkt | bieżąca energia na moment zestawienia |
| Results.swift | `Summary.minimumEnergyPercent` | POCHODNA | `Double` | pkt | minimum z bieżącej energii i endEnergy zmian okresu |
| Results.swift | `Summary.endFatigue` | POCHODNA | `Double` | pkt | bieżące zmęczenie na moment zestawienia |
| Results.swift | `Result.version` | SYSTEMOWE | `String` | wersja | 0.38 dla roku (parytet modelu 0.34–0.38), 0.24 w kontroli 28 dni |
| Results.swift | `Result.weeklyLifestyles` | STAN | `[Lifestyle]?` | tygodnie | kopia Game.lifestyles po zakończeniu roku, nil dla starszych zapisów |
| Results.swift | `Result.shifts` | STAN | `[ShiftTrace]` | zmiany | Game.traces |
| Results.swift | `Result.forecast` | STAN | `[Weather]` | dni | Game.forecast |
| Results.swift | `Result.completedSchedule` | STAN | `[Choice]` | dni | Game.completed |
| Results.swift | `Result.season` | STAN | `Season` | miesiąc | Game.season |
| Results.swift | `Result.id` | SYSTEMOWE | `UUID` | klucz | Game.id |
| Results.swift | `Result.weeks` | STAN | `[Summary]` | tygodnie | Game.weeks |
| Results.swift | `Result.month` | STAN | `Summary` | miesiąc | ostatni miesiąc Game.month, w 0.25 grudzień |
| Results.swift | `Result.folder` | SYSTEMOWE | `URL` | katalog | Application Support/Economy Simulator 1/Results w profilu użytkownika lub ścieżka ze zmiennej środowiskowej `TAXI_RESULTS_DIR` do izolowanych testów |
| Results.swift | `Result.file(in:)` | SYSTEMOWE | `URL` | plik | folder + id.uuidString + .json, przy zapisie bez nadpisania, odczyt i sprawdzenie równości |

## Weather.counts • Gdańsk-Świbno 2016–2025

Źródłem pochodzenia danych jest Instytut Meteorologii i Gospodarki Wodnej – Państwowy Instytut Badawczy
    Dane Instytutu Meteorologii i Gospodarki Wodnej – Państwowego Instytutu Badawczego zostały przetworzone

Klasyfikacja i źródło w README. Liczebności obserwacji, łącznie 3651 dni.

| Miesiąc | Dry | Rain | Snow |
|---|---|---|---|
| 1 | 160 | 73 | 77 |
| 2 | 146 | 88 | 49 |
| 3 | 197 | 78 | 35 |
| 4 | 211 | 74 | 15 |
| 5 | 205 | 103 | 2 |
| 6 | 189 | 111 | 0 |
| 7 | 164 | 146 | 0 |
| 8 | 179 | 131 | 0 |
| 9 | 183 | 117 | 0 |
| 10 | 156 | 149 | 3 |
| 11 | 177 | 105 | 18 |
| 12 | 146 | 115 | 49 |

## Popyt i dopłata

Zakresy są fikcyjne. Wspólny algorytm SplitMix64 korzysta z osobnego stanu dla popytu. D oznacza dzienny popyt w procentach.

| Plik | Nazwa | Rodzaj | Typ | Jednostka | Wartość, moment i wpływ |
|---|---|---|---|---|---|
| Weather.swift | `Demand.ranges` | PARAMETR | `[ClosedRange<Int>]` | % | Pon. 60…100, wt.–czw. i niedz. 70…110, pt.–sob. 85…125, indeks dnia 0…6. Źródło losowań i zakresów w planie |
| Weather.swift | `Demand.init.seed` | ROZKŁAD / RNG | `UInt64` | ziarno | Start lub reset, los z pełnego zakresu lub podane ziarno, niezależna instancja WeatherRandom |
| Weather.swift | `Demand.days` | ROZKŁAD / RNG | `[Int]` | % | Przy starcie jeden jednostajny los na każdy z 364 dni, także wolnych. Stałe dla wszystkich zmian i ofert |
| Weather.swift | `Demand.surgeEnabled` | SYSTEMOWE | `Bool` | flaga | true w grze, false w kontroli bez dopłat, ustalone przy inicjalizacji |
| Weather.swift | `Demand.neutral` | SYSTEMOWE | `Demand` | kontrola | Testy zgodności z 0.23, wszystkie dni 100%, dopłaty wyłączone, brak wyboru w UI |
| Weather.swift | `Demand.wait(_:at:)` | POCHODNA | `Int` | min | Przy ofercie D ≥ 100 zachowuje bazę, inaczej max(1, (baza × 100 + D div 2) div D). Wpływa na czas i wykonalność |
| Weather.swift | `Demand.surge(on:)` | POCHODNA | `Int` | % | max(0, D − 100), zakres 0…25, zero przy wyłączonej dopłacie |
| Model.swift | `Game.demand` | STAN | `Demand` | okres | Ustalony przy tworzeniu gry. Edycja grafiku i jazda nie zmieniają losowań |
| Model.swift | `Game.todayDemand` | POCHODNA | `Int` | % | days pod indeksem liczby zamkniętych dni, maksymalnie 363. Oczekiwanie i nagłówek |
| Model.swift | `Game.todaySurge` | POCHODNA | `Int` | % | Dopłata dla tego samego dnia przy generowaniu ofert i w nagłówku |
| Model.swift | `Game.shownDemand(_:)` | POCHODNA | `String` | % | Plan pokazuje D do dziś włącznie, potem tylko granice z ranges |
| Model.swift | `Ride.surgePercent` | STAN | `Int` | % | Kopia todaySurge przy ofercie, domyślnie 0. Ostatni krok ceny przed prowizją |
| Results.swift | `Result.dailyDemandPercent` | STAN | `[Int]?` | % | Kopia days przy zamknięciu okresu, nil do 0.23 włącznie |

## Rok gry i rozliczenia

| Plik | Nazwa | Rodzaj | Typ | Jednostka | Wartość, moment i wpływ |
|---|---|---|---|---|---|
| Model.swift | `GameCalendar.lengths` | PARAMETR | `[Int]` | tyg./mies. | Od stycznia do grudnia cztery powtórzenia 4/4/5 |
| Model.swift | `GameCalendar.monthsByWeek` | POCHODNA | `[Int]` | indeks | 52 pozycje, numer miesiąca 0…11 powtórzony wg lengths, również do pogody i prognozy |
| Model.swift | `GameCalendar.days` | POCHODNA | `Int` | dni | monthsByWeek.count × 7 = 364 |
| Model.swift | `GameCalendar.accrual(_:offset:days:period:)` | POCHODNA | `Int` | gr | C(offset + days) − C(offset), gdzie C(n) = (amount × n + period div 2) div period. Kwota czynszu lub raty, okres i przesunięcie w dniach |
| Model.swift | `Game.annual` | POCHODNA | `Bool` | tryb | season.days.count == GameCalendar.days, rozróżnia grę i kontrolę przy resecie i zapisie |
| Model.swift | `Game.monthIndex` | POCHODNA | `Int` | indeks | monthsByWeek[week − 1], 0…11 |
| Model.swift | `Game.monthStart` | POCHODNA | `Int` | tygodnie | Suma lengths przed monthIndex, 0…47 |
| Model.swift | `Game.monthDays` | POCHODNA | `Int` | dni | lengths[monthIndex] × 7, 28 lub 35 |
| Model.swift | `Game.housingHistory` | STAN | `[Tier]` | miesiące | 12 × Premium przy starcie, edycja aktualnego miesiąca i następnych bez zmian w historii |
| Model.swift | `Game.year` | POCHODNA | `Summary` | rok | Wszystkie weeks oraz current do końca gry, bez ponownego naliczania kosztów lub odpoczynku |
| Model.swift | `Game.months` | POCHODNA | `[Summary]` | miesiące | 0…12 pełnych grup weeks zgodnie z lengths |
| Model.swift | `Game.init.yearSeed` | ROZKŁAD / RNG | `UInt64` | ziarno | Los 1…UInt64.max lub podane, inicjuje Game.seed przy starcie roku |
| Model.swift | `Game.init.weatherSeed` | ROZKŁAD / RNG | `UInt64` | ziarno | Pełny zakres lub podane, inicjuje Season.init.seed niezależnie od prognozy |
| Model.swift | `Game.init.demandSeed` | ROZKŁAD / RNG | `UInt64` | ziarno | Pełny zakres lub podane, inicjuje Demand.init.seed na cały rok |
| Weather.swift | `Season.init.annual` | SYSTEMOWE | `Bool` | tryb | true w grze, false w kontroli. Steruje długością i doborem wag dziennych |
| Weather.swift | `Season.monthName(_:)` | POCHODNA | `String` | tekst | Angielska nazwa dla numeru 1…12 |
| Weather.swift | `Demand.init.count` | SYSTEMOWE | `Int` | dni | GameCalendar.days dla roku, domyślnie 28 w kontroli |
| Results.swift | `LivingCosts.init(parts:)` | POCHODNA | `LivingCosts` | okres | Sumy zamkniętych dni, kwot i sald z części okresu |
| Results.swift | `Summary.init(parts:)` | POCHODNA | `Summary` | okres | Sumy czasu, kursów, odległości i kwot. Energia i zmęczenie z ostatniej części, minimum energii z minimów |
| Results.swift | `Result.monthlyHousing` | STAN | `[Tier]?` | miesiące | Kopia 12 wyborów na końcu roku, wcześniej nil |
| Results.swift | `Result.months` | STAN | `[Summary]?` | miesiące | 12 podsumowań od stycznia do grudnia przy zamknięciu roku, wcześniej nil |
| Results.swift | `Result.year` | STAN | `Summary?` | rok | Końcowe Game.year, wcześniej nil |
| Results.swift | `Result.completedAt` | SYSTEMOWE | `Date?` | czas | Lokalny moment utworzenia wyniku po ostatnim dniu, w JSON sekundy od 2001-01-01 UTC, wcześniej nil |

## Ranking lokalny

| Plik | Nazwa | Rodzaj | Typ | Jednostka | Wartość, moment i wpływ |
|---|---|---|---|---|---|
| Results.swift | `ScoreBoard` | SYSTEMOWE | `String` | tablica | `current` (`"0.34–0.38"`), `v033` (`"0.33"`), `v032` (`"0.32"`), `v031` (`"0.31"`), `v030` (`"0.30"`), `v029` (`"0.29"`), `v028` (`"0.28"`) i `legacy` (`"0.25–0.26"`), rozdziela rankingi po zmianach zasad bez mieszania wyników |
| Results.swift | `ScoreBoard.versions` | SYSTEMOWE | `Set<String>` | wersje | `current`: `{"0.34", "0.35", "0.36", "0.37", "0.38"}`, `v033`: `{"0.33"}`, `v032`: `{"0.32"}`, `v031`: `{"0.31"}`, `v030`: `{"0.30"}`, `v029`: `{"0.29"}`, `v028`: `{"0.28"}`, `legacy`: `{"0.25", "0.26"}` |
| Results.swift | `Score.id` | SYSTEMOWE | `UUID` | klucz | Result.id, jeden wpis na grę, przy remisie rosnący tekst UUID |
| Results.swift | `Score.level` | STAN | `Vehicle` | klasa | Startowy poziom trudności `Result.vehicle`, oddzielne listy Easy, Medium, Hard (niezmienny po zakupie auta ani spłacie kredytu) |
| Results.swift | `Score.board` | STAN | `ScoreBoard` | tablica | tablica rankingu przypisana do wersji wyniku (`current` dla 0.34–0.38, `v033` dla 0.33, `v032` dla 0.32, `v031` dla 0.31, `v030` dla 0.30, `v029` dla 0.29, `v028` dla 0.28, `legacy` dla 0.25–0.26) |
| Results.swift | `Score.date` | STAN | `Date` | czas | Result.completedAt, w interfejsie data lokalna |
| Results.swift | `Score.balance` | POCHODNA | `Int` | gr | `Result.year.living.disposableBalanceGrosz` po wszystkich przepływach gotówkowych (bez wartości auta i bez salda długu), również ujemne |
| Results.swift | `Score.ownedCarValueGrosz` | STAN | `Int?` | gr | Oddzielna wycena posiadanego auta bez długu: w 0.33–0.38 dla `activeFinancing == .owned` (dynamiczna), w 0.32 dla Easy (dynamiczna), w 0.31 dla Easy (stałe 80%), 0 dla najmu/kredytu, `nil` dla 0.30 i starszych; nie wpływa na sortowanie rankingu |
| Results.swift | `Score.activeCarModel` | STAN | `CarModel?` | model | Końcowy aktywny model auta w 0.38, 0.37, 0.36, 0.35, 0.34, 0.33, 0.32 i 0.31 (`nil` dla tablic 0.30 i starszych) |
| Results.swift | `Score.activeFinancing` | STAN | `VehicleFinancing?` | forma | Końcowa forma finansowania/posiadania w 0.38, 0.37, 0.36, 0.35, 0.34 i 0.33 (`Owned`/`Rental`/`Loan`); `nil` dla tablic 0.32 i starszych |
| Results.swift | `Score.loanBalanceGrosz` | STAN | `Int?` | gr | Końcowe saldo zadłużenia kredytu w 0.34–0.38 (`≥ 0`; `nil` dla tablic 0.33 i starszych); nie wpływa na sortowanie rankingu |
| Results.swift | `Score.netCarValueGrosz` | STAN | `Int?` | gr | Końcowa wartość auta netto (`carMarketValueGrosz − loanBalanceGrosz`, może być ujemna) w 0.34–0.38 (`nil` dla tablic 0.33 i starszych); nie wpływa na sortowanie rankingu |
| Results.swift | `Score.currentVersions` | SYSTEMOWE | `Set<String>` | wersje | `{"0.34", "0.35", "0.36", "0.37", "0.38"}`, zestaw wersji bieżącego rankingu z pełnym parytetem modelu 0.34–0.38 |
| Results.swift | `Score.v033Versions` | SYSTEMOWE | `Set<String>` | wersje | `{"0.33"}`, zestaw wersji rankingu 0.33 z wykupem najmu Medium (bez spłaty kredytu) |
| Results.swift | `Score.v032Versions` | SYSTEMOWE | `Set<String>` | wersje | `{"0.32"}`, zestaw wersji rankingu 0.32 z dynamiczną wyceną pojazdu (bez przejścia najem→własność) |
| Results.swift | `Score.v031Versions` | SYSTEMOWE | `Set<String>` | wersje | `{"0.31"}`, zestaw wersji rankingu 0.31 ze stałą wyceną odsprzedaży 80% |
| Results.swift | `Score.v030Versions` | SYSTEMOWE | `Set<String>` | wersje | `{"0.30"}`, zestaw wersji rankingu 0.30 z oceną kierowcy bez rynku aut |
| Results.swift | `Score.v029Versions` | SYSTEMOWE | `Set<String>` | wersje | `{"0.29"}`, zestaw wersji rankingu 0.29 z przebiegiem, zużyciem i obowiązkowym serwisem bez reputacji |
| Results.swift | `Score.v028Versions` | SYSTEMOWE | `Set<String>` | wersje | `{"0.28"}`, zestaw wersji rankingu 0.28 z ubezpieczeniem i 12% podatkiem bez serwisu i reputacji |
| Results.swift | `Score.legacyVersions` | SYSTEMOWE | `Set<String>` | wersje | `{"0.25", "0.26"}`, zestaw wersji archiwalnego rankingu bez ubezpieczenia, serwisu, podatku i reputacji |
| Results.swift | `Score.init(_:)` | POCHODNA | `Score?` | wpis | Pełny rok `0.34`/`0.35`/`0.36`/`0.37`/`0.38` (chronologiczny replay salda kredytu, nadpłat, rat z limitem `min(saldo, rata)`, przejścia `.loan→.owned` i `.rental→.owned`, rynku aut per `activeFinancing`, wartości auta netto, odometrów, serwisów, oceny, podatków i salda), `0.33`, `0.32`, `0.31`, `0.30`, `0.29`, `0.28` albo archiwalny `0.25`/`0.26`. Inaczej nil |
| Results.swift | `Score.load(in:board:)` | POCHODNA | `[Score]` | wpisy | Po zapisie odczyt lokalnych JSON wg nazwy pliku (opcjonalny filtr tablicy), pierwszy poprawny wpis UUID, saldo malejąco, remis wg id |
| Results.swift | `Score.top(_:for:board:)` | PARAMETR | `[Score]` | wpisy | Pierwsze 10 wyników wybranej klasy i tablicy (`current` domyślnie, `v033`, `v032`, `v031`, `v030`, `v029`, `v028` lub `legacy`) po sortowaniu |

## Podsumowanie dzienne

Zwarty widok zagregowany rzeczywiście wykonanych kursów zastępujący w UI pełną listę kursów. Obliczany wyłącznie z istniejącego `Game.log`, bez wpływu na model, RNG, rozliczenia ani format JSON.

| Plik | Nazwa | Rodzaj | Typ | Jednostka | Wartość, moment i wpływ |
|---|---|---|---|---|---|
| Model.swift | `Game.dailySummaries` | POCHODNA | `[DailySummary]` | dni | Grupowanie `Game.log` wg `(week, day)` w kolejności chronologicznej; obejmuje wyłącznie dni z co najmniej jednym kursem |
| Results.swift | `DailySummary.week` | STAN | `Int` | tydz. | Numer tygodnia (1…52) zagregowanego dnia |
| Results.swift | `DailySummary.day` | STAN | `Int` | dzień | Indeks dnia tygodnia (0…6) zagregowanego dnia |
| Results.swift | `DailySummary.id` | POCHODNA | `Int` | dzień roku | `(week − 1) × 7 + day`, unikalny klucz wiersza 0…363 |
| Results.swift | `DailySummary.rides` | POCHODNA | `Int` | kursy | Liczba wykonanych kursów dnia (`entries.count`) |
| Results.swift | `DailySummary.waitMinutes` | POCHODNA | `Int` | min | Suma `ride.wait` wykonanych kursów dnia |
| Results.swift | `DailySummary.driveMinutes` | POCHODNA | `Int` | min | Suma `ride.minutes` wykonanych kursów dnia |
| Results.swift | `DailySummary.minutes` | POCHODNA | `Int` | min | `waitMinutes + driveMinutes`, łączny czas wykonanych kursów dnia (bez bezczynności po zakończeniu zmiany) |
| Results.swift | `DailySummary.distanceTenthsKm` | POCHODNA | `Int` | 0,1km | Suma `ride.tenths` wykonanych kursów dnia |
| Results.swift | `DailySummary.revenueGrosz` | POCHODNA | `Int` | gr | Suma `ride.fare` wykonanych kursów dnia |
| Results.swift | `DailySummary.fuelGrosz` | POCHODNA | `Int` | gr | Suma `ride.fuel` wykonanych kursów dnia |
| Results.swift | `DailySummary.feesGrosz` | POCHODNA | `Int` | gr | Suma `ride.fee` wykonanych kursów dnia |
| Results.swift | `DailySummary.netGrosz` | POCHODNA | `Int` | gr | `revenueGrosz − fuelGrosz − feesGrosz`, wynik netto taxi za dany dzień |

## Symulacja tygodnia (UI)

Stan oczekiwania przy symulacji tygodnia w interfejsie (15 s z przyciskiem Skip w statycznym obszarze Map, stałe i wyłączone przyciski symulacji pod kalendarzem, 0 s w trybie testowym) z blokadą podwójnego wykonania i krótkim wygaszaniem po zakończeniu oczekiwania. Nie wprowadza żadnych opóźnień do `Game.simulateWeek()` ani testów modelu.

| Plik | Nazwa | Rodzaj | Typ | Jednostka | Wartość, moment i wpływ |
|---|---|---|---|---|---|
| Model.swift | `WeekSimulation.StartOutcome` | SYSTEMOWE | `enum` | wynik | `ignored` (trwa symulacja, aktywny cooldown lub koniec gry), `immediate` (tryb 0 s), `waiting(UInt64)` (oczekiwanie z tokenem) |
| Model.swift | `WeekSimulation.defaultDurationSeconds` | PARAMETR | `Int` | s | 15 → domyślny czas wyświetlania `Simulating` przed wykonaniem tygodnia w UI |
| Model.swift | `WeekSimulation.defaultCooldownSeconds` | PARAMETR | `Double` | s | 0,6 → domyślna krótka blokada UI po zakończeniu oczekiwania (naturalnym lub przez `Skip`), chroniąca `Simulate week` i `Finish week` przed przypadkowym ponownym kliknięciem |
| Model.swift | `WeekSimulation.durationSeconds` | PARAMETR | `Int` | s | `max(0, czas)`, 15 w trybie normalnym, 0 w trybie testowym (`testMode: true`) |
| Model.swift | `WeekSimulation.cooldownSeconds` | PARAMETR | `Double` | s | `max(0, blokada)`, 0,6 w trybie normalnym, 0 w trybie testowym (`testMode: true`) |
| Model.swift | `WeekSimulation.activeToken` | STAN | `UInt64?` | token | `nil` w spoczynku, unikalny token podczas oczekiwania; atomowe czyszczenie uniemożliwia podwójne naliczenie tygodnia |
| Model.swift | `WeekSimulation.remainingSeconds` | STAN | `Int` | s | 0…`durationSeconds`, pozostałe sekundy oczekiwania wyświetlane przy `Simulating` |
| Model.swift | `WeekSimulation.blockedUntil` | STAN | `Double?` | s | Znacznik `systemUptime` końca blokady po `Skip` lub wygaśnięciu timera (`now + cooldownSeconds`); `nil` po resecie i w trybie testowym |
| Model.swift | `WeekSimulation.nextToken` | STAN | `UInt64` | token | Start 0, rośnie o 1 przy każdym `begin` z oczekiwaniem |
| Model.swift | `WeekSimulation.isSimulating` | POCHODNA | `Bool` | flaga | `activeToken != nil`, blokuje akcje gry i ponowne uruchomienie podczas oczekiwania |
| Model.swift | `WeekSimulation.isCoolingDown(now:)` | POCHODNA | `Bool` | flaga | `blockedUntil != nil && now < blockedUntil`, blokuje natychmiastowe ponowne uruchomienie `Simulate week` / `Finish week` po zakończeniu oczekiwania |
| Model.swift | `WeekSimulation.begin(canSimulate:now:)` | POCHODNA | `StartOutcome` | wynik | Zwraca `ignored` przy aktywnej symulacji, aktywnym cooldownie lub końcu gry, `immediate` dla 0 s, inaczej `waiting(token)` |
| Model.swift | `WeekSimulation.tick(token:now:)` | POCHODNA | `Bool` | wykonanie | Dla zgodnego tokenu zmniejsza `remainingSeconds` o 1; po dojściu do 0 czyści `activeToken`, ustawia `blockedUntil` (gdy `cooldownSeconds > 0`) i zwraca `true` dokładnie raz |
| Model.swift | `WeekSimulation.skip(now:)` | POCHODNA | `Bool` | wykonanie | Kończy wyłącznie oczekiwanie; czyści `activeToken`, ustawia `blockedUntil` (gdy `cooldownSeconds > 0`) i zwraca `true` raz, unieważniając późniejsze `tick`/`complete` |
| Model.swift | `WeekSimulation.complete(token:now:)` | POCHODNA | `Bool` | wykonanie | Naturalne zakończenie dla zgodnego tokenu; czyści `activeToken`, ustawia `blockedUntil` (gdy `cooldownSeconds > 0`) i zwraca `true` raz |
| Model.swift | `WeekSimulation.cancel()` | POCHODNA | `Void` | reset | Anuluje aktywne oczekiwanie i czyści `blockedUntil` bez naliczania tygodnia (np. restart lub zamknięcie widoku) |
| Taxi.swift | `AppConfig.testMode` | SYSTEMOWE | `Bool` | flaga | `true` dla argumentu `--test-mode` lub `TAXI_TEST_MODE=1`; uruchamia `WeekSimulation` z zerowym oczekiwaniem i zerowym cooldownem |

## Przebieg, zużycie i serwis

Fikcyjne parametry wersji próbnej 0.29 PREVIEW do odbioru L0 (nie stanowią danych rynkowych). Wszystkie trzy auta startują od 0 km. Brak dodatkowych losowań RNG. Zużycie okresowe ma charakter informacyjny (nie zmienia spalania, taryf ani energii). W dniu przekroczenia progu kierowca kończy bieżącą zmianę bez nowych ograniczeń, a kolejny dzień kalendarzowy jest obowiązkowym dniem serwisu bez możliwości obejścia.

| Plik | Nazwa | Rodzaj | Typ | Jednostka | Wartość, moment i wpływ |
|---|---|---|---|---|---|
| Model.swift | `Rules.serviceIntervalTenthsKm` | PARAMETR | `Int` | 0,1km | 150000 (15 000,0 km) → próg dystansu od poprzedniego serwisu wyzwalający obowiązkowy Service Day |
| Model.swift | `Rules.isServiceDue(distanceTenthsKm:)` | POCHODNA | `Bool` | flaga | `distanceTenthsKm >= serviceIntervalTenthsKm` (false dla 149999, true dla 150000 i wyżej) |
| Model.swift | `Rules.remainingToServiceTenthsKm(distanceTenthsKm:)` | POCHODNA | `Int` | 0,1km | `max(0, serviceIntervalTenthsKm − distanceTenthsKm)`, dystans pozostały do progu serwisu |
| Model.swift | `Rules.wearPercent(distanceTenthsKm:)` | POCHODNA | `Double` | % | `min(100, max(0, distanceTenthsKm × 100 / serviceIntervalTenthsKm))`, zużycie okresowe 0…100% wyświetlane w UI |
| Model.swift | `Vehicle.easyServiceGrosz` | PARAMETR | `Int` | gr/serwis | 60000 (600 PLN) → jednorazowy koszt serwisu Toyota Yaris (Easy) w dniu serwisu |
| Model.swift | `Vehicle.mediumServiceGrosz` | PARAMETR | `Int` | gr/serwis | 0 → serwis Toyota Corolla (Medium) wliczony w cenę najmu (bez dodatkowej opłaty i bez 70 PLN najmu w dzień serwisu) |
| Model.swift | `Vehicle.hardServiceGrosz` | PARAMETR | `Int` | gr/serwis | 120000 (1200 PLN) → jednorazowy koszt serwisu Toyota Camry (Hard) w dniu serwisu |
| Model.swift | `Vehicle.serviceCostGrosz` | POCHODNA | `Int` | gr/serwis | Easy 60000, Medium 0, Hard 120000 → koszt pojedynczego serwisu księgowany jako koszt działalności |
| Model.swift | `Game.odometerTenthsKm` | STAN | `Int` | 0,1km | 0 na start i reset; przy każdym `drive` rośnie o `ride.tenths` faktycznie wykonanych kursów, nigdy nie resetuje się przy zmianie auta (łączny przebieg kariery równy sumie `log.ride.tenths`) |
| Model.swift | `Game.distanceSinceServiceTenthsKm` | STAN | `Int` | 0,1km | 0 na start, reset, po zamknięciu Service Day oraz po zakupie nowego auta; rośnie o `ride.tenths` wykonanych kursów od ostatniego serwisu na bieżącym aucie |
| Model.swift | `Game.servicePending` | STAN | `Bool` | flaga | false na start i reset; true po osiągnięciu 150000 w roku gry aż do zamknięcia Service Day; po przekroczeniu progu w ostatnim dniu roku pozostaje true bez dnia 365 |
| Model.swift | `Game.serviceRecords` | STAN | `[ServiceRecord]` | serwisy | pusta na start i reset; chronologiczna lista rekordów wykonanych serwisów w roku |
| Model.swift | `Game.odometerKm` | POCHODNA | `Double` | km | `odometerTenthsKm / 10`, odometr w kilometrach do wyświetlenia |
| Model.swift | `Game.distanceSinceServiceKm` | POCHODNA | `Double` | km | `distanceSinceServiceTenthsKm / 10`, przebieg od ostatniego serwisu w km |
| Model.swift | `Game.remainingToServiceTenthsKm` | POCHODNA | `Int` | 0,1km | `Rules.remainingToServiceTenthsKm(distanceSinceServiceTenthsKm)` |
| Model.swift | `Game.remainingToServiceKm` | POCHODNA | `Double` | km | `remainingToServiceTenthsKm / 10`, pozostałe km do kolejnego serwisu |
| Model.swift | `Game.wearPercent` | POCHODNA | `Double` | % | `Rules.wearPercent(distanceSinceServiceTenthsKm)`, zużycie okresowe 0…100% |
| Model.swift | `Game.isServiceToday` | POCHODNA | `Bool` | flaga | `!done && plan[day] == .service`, blokuje start zmiany i jazdę w dniu serwisu |
| Model.swift | `Game.serviced` | STAN | `Int` | dni | liczba zamkniętych dni serwisowych w bieżącym tygodniu, reset tygodniowy razem z `worked` i `off` |
| Model.swift | `Game.completeServiceDay()` | PARAMETR | `Void` | serwis | w obowiązkowym dniu serwisu bez jazdy i bez RNG: dopisuje `ServiceRecord` z `activeServiceCostGrosz`, `activeCar` i `activeCarOdometerTenthsKm`, aktualizuje `carHistory`, zeruje `distanceSinceServiceTenthsKm` i `servicePending`, ustawia `energy = 100` oraz `fatigue = max(0, fatigue − 10 × entertainmentPlan.relief)` (jak dzień wolny) i wywołuje `closeDay()` |
| Results.swift | `ServiceRecord.week` | STAN | `Int` | tydz. | numer tygodnia (1…52) wykonania serwisu |
| Results.swift | `ServiceRecord.day` | STAN | `Int` | dzień | indeks dnia tygodnia (0…6) wykonania serwisu |
| Results.swift | `ServiceRecord.odometerTenthsKm` | STAN | `Int` | 0,1km | łączny przebieg kariery w dniu serwisu |
| Results.swift | `ServiceRecord.distanceSincePreviousServiceTenthsKm` | STAN | `Int` | 0,1km | dystans od poprzedniego serwisu na danym aucie w momencie jego wykonania (≥ 150000) |
| Results.swift | `ServiceRecord.costGrosz` | STAN | `Int` | gr | jednorazowy koszt zaksięgowany w dniu serwisu (60000 Yaris / 90000 gotówkowa Corolla / 120000 Camry / 0 najem Medium) |
| Results.swift | `ServiceRecord.carModel` | STAN | `CarModel?` | model | model auta poddany serwisowi w 0.31; `nil` przed 0.31 i w kontroli 0.24 |
| Results.swift | `ServiceRecord.activeCarOdometerTenthsKm` | STAN | `Int?` | 0,1km | przebieg aktywnego auta w dniu serwisu w 0.31; `nil` przed 0.31 i w kontroli 0.24 |
| Results.swift | `Summary.serviceGrosz` | POCHODNA | `Int?` | gr | suma kosztów serwisu w tygodniu, miesiącu lub roku w 0.29 (0 bez serwisu); obniża miesięczną podstawę podatku i saldo rozporządzalne; nil przed 0.29 i w kontroli 0.24 |
| Results.swift | `Summary.serviceDays` | POCHODNA | `Int?` | dni | liczba wykonanych dni serwisowych w tygodniu, miesiącu lub roku w 0.29 (0 bez serwisu); nil przed 0.29 i w kontroli 0.24 |
| Results.swift | `Summary.serviceRecords` | POCHODNA | `[ServiceRecord]?` | serwisy | lista rekordów serwisu danego okresu w 0.29 (`[]` bez serwisu); nil przed 0.29 i w kontroli 0.24 |
| Results.swift | `Result.odometerTenthsKm` | STAN | `Int?` | 0,1km | końcowy przebieg pojazdu w zapisie 0.29 (równy `year.distanceTenthsKm`); nil przed 0.29 i w kontroli 0.24 |
| Results.swift | `Result.distanceSinceServiceTenthsKm` | STAN | `Int?` | 0,1km | końcowy dystans od ostatniego serwisu w zapisie 0.29; nil przed 0.29 i w kontroli 0.24 |
| Results.swift | `Result.servicePending` | STAN | `Bool?` | flaga | flaga oczekującego serwisu po ostatnim dniu roku w zapisie 0.29; nil przed 0.29 i w kontroli 0.24 |
| Results.swift | `Result.serviceRecords` | STAN | `[ServiceRecord]?` | serwisy | kopia `Game.serviceRecords` w zapisie 0.29+; nil przed 0.29 i w kontroli 0.24 |

## Jakość i reputacja

Deterministyczne parametry robocze wersji próbnej 0.30 PREVIEW do odbioru L0. Brak dodatkowych losowań RNG. Ocena działa wyłącznie w pełnym roku gry (kontrola 28-dniowa 0.24 pozostaje bez mechaniki reputacji). Obłożenie jest modyfikatorem czasu oczekiwania ofert, a surowy popyt pozostaje jedynym źródłem dopłaty surge.

| Plik | Nazwa | Rodzaj | Typ | Jednostka | Wartość, moment i wpływ |
|---|---|---|---|---|---|
| Model.swift | `Rules.minRating` | PARAMETR | `Double` | pkt | 1,0 → dolna granica skali oceny kierowcy |
| Model.swift | `Rules.maxRating` | PARAMETR | `Double` | pkt | 5,0 → górna granica docelowej skali oceny (5,0 wymaga w przyszłości inwestycji we flotę/udogodnienia) |
| Model.swift | `Rules.initialRating` | PARAMETR | `Double` | pkt | 4,2 → ocena początkowa i po resecie nowej gry |
| Model.swift | `Rules.neutralRating` | PARAMETR | `Double` | pkt | 4,2 → próg neutralny obłożenia (efekt identyczny z 0.29) |
| Model.swift | `Rules.maxAchievableRating` | PARAMETR | `Double` | pkt | 4,8 → maksymalna osiągalna ocena na tym etapie bez inwestycji |
| Model.swift | `Rules.ratingWeight` | PARAMETR | `Double` | waga | 0,1 → waga bieżącej jakości zmiany w aktualizacji `0,9 × R + 0,1 × Q` |
| Model.swift | `Rules.qualityFatigueSlope` | PARAMETR | `Double` | pkt/100% | 1,8 → spadek jakości zmiany `Q` przy wzroście `fatigueBeforeSleep` od 0 do 100% |
| Model.swift | `Rules.effectiveOccupancy(demand:rating:)` | POCHODNA | `Double` | % | baza `min(100, D)`; dla `R ≥ 4,2`: `baza + (100 − baza) × max(0, R − 4,2)`; dla `R < 4,2`: `baza − 10 × (4,2 − R)`; ograniczone do `1…100%` |
| Model.swift | `Rules.shiftQuality(fatigueBeforeSleep:)` | POCHODNA | `Double` | pkt | `clamp(4,8 − 1,8 × fatigueBeforeSleep / 100, 1, 4,8)`, deterministyczna jakość zakończonej zmiany |
| Model.swift | `Rules.nextRating(current:fatigueBeforeSleep:completedRides:)` | POCHODNA | `Double` | pkt | dla `completedRides > 0`: `clamp(0,9 × R + 0,1 × Q, 1, 4,8)`; dla 0 kursów brak zmiany (`R`) |
| Weather.swift | `Demand.wait(_:at:) [Double]` | POCHODNA | `Int` | min | przy ofercie w roku gry: dla obłożenia ≥ 100 zachowuje bazę, inaczej `max(1, roundHalfUp(baza × 100 / O))` |
| Model.swift | `Game.rating` | STAN | `Double` | pkt | ciągła ocena kierowcy; start i reset 4,2; stała w trakcie zmiany, aktualizowana raz w `finish()` przy ≥ 1 kursie; dni wolne i serwis nie zmieniają jej bezpośrednio |
| Model.swift | `Game.todayEffectiveOccupancy` | POCHODNA | `Double` | % | w roku gry `Rules.effectiveOccupancy(demand: todayDemand, rating: rating)`; w kontroli 0.24 `min(100, todayDemand)` |
| Results.swift | `ShiftTrace.ratingBefore` | STAN | `Double?` | pkt | ocena kierowcy obowiązująca przez całą bieżącą zmianę w 0.30; nil przed 0.30 i w kontroli 0.24 |
| Results.swift | `ShiftTrace.shiftQuality` | STAN | `Double?` | pkt | wyliczona jakość zmiany `Q` w 0.30 dla zmian z ≥ 1 kursem; nil dla zmian bez kursów, przed 0.30 i w kontroli 0.24 |
| Results.swift | `ShiftTrace.ratingAfter` | STAN | `Double?` | pkt | ocena kierowcy po zamknięciu zmiany w 0.30; nil przed 0.30 i w kontroli 0.24 |
| Results.swift | `Summary.endRating` | POCHODNA | `Double?` | pkt | ocena kierowcy na zamknięcie tygodnia, miesiąca lub roku w 0.30; nil przed 0.30 i w kontroli 0.24 |
| Results.swift | `Result.finalRating` | STAN | `Double?` | pkt | końcowa ocena kierowcy na koniec roku w zapisie 0.30+ (równa `year.endRating`); nil przed 0.30 i w kontroli 0.24 |

## Rynek samochodów

Fikcyjne parametry wersji próbnej 0.31–0.33 PREVIEW do odbioru L0 (nie stanowią realnego cennika rynkowego). W 0.32 PREVIEW wprowadzono ciągłą dynamiczną wycenę odsprzedaży własnego auta (`cena katalogowa × max(40%, 80% − 2 pp × przebieg aktywnego auta / 10 000 km)`, bez RNG, arytmetyka całkowita z finalnym half-up do grosza; serwis nie resetuje aktywnego odometru ani wartości). W 0.33 PREVIEW rozdzielono niezmienny startowy poziom trudności (`Vehicle`) od aktualnej formy finansowania/posiadania (`VehicleFinancing`: `Owned`, `Rental`, `Loan`): gracz Medium w najmie może na 1. dniu miesiąca przed startem zmiany lub zamknięciem dnia (bez `servicePending`) zakończyć najem bez sprzedaży/zwrotu pieniędzy (`rentalReturn` z zerowym przepływem) i kupić za gotówkę 100% katalogowej ceny nowy model Yaris/Corolla/Camry (w tym Yaris jako niższą klasę pierwszego zakupu); własność jest trwała, usuwa opłatę 70 PLN/zmianę i włącza właściwe ubezpieczenie, serwis i wycenę własnego auta od miesiąca zakupu, przy zachowaniu kategorii rankingu Medium i dalszych przesiadkach na wyższą klasę wg reguł Easy (dynamiczny trade-in 0.32). Brak nowych losowań RNG; przepływy kapitałowe poza podstawą 12% podatku dochodowego; brak amortyzacji.

| Plik | Nazwa | Rodzaj | Typ | Jednostka | Wartość, moment i wpływ |
|---|---|---|---|---|---|
| Model.swift | `CarModel` | SYSTEMOWE | `String` | model | `yaris` / `corolla` / `camry` → `Toyota Yaris`, `Toyota Corolla`, `Toyota Camry` |
| Model.swift | `CarModel.resaleRatePercent` | PARAMETR | `Int` | % | 80 → bazowy procent ceny katalogowej przy 0 km (oraz stała stawka odsprzedaży w 0.31) |
| Model.swift | `CarModel.resaleFloorRatePercent` | PARAMETR | `Int` | % | 40 → dolny próg (floor) wyceny odsprzedaży własnego auta osiągany przy 200 000 km i wyżej |
| Model.swift | `CarModel.resaleDepreciationPercentPointsPerStep` | PARAMETR | `Int` | pp | 2 → spadek stawki wyceny o 2 punkty procentowe na każdy krok przebiegu (10 000 km) |
| Model.swift | `CarModel.resaleDepreciationStepTenthsKm` | PARAMETR | `Int` | 0,1km | 100000 (10 000,0 km) → krok przebiegu aktywnego auta dla ciągłej deprecjacji 2 pp |
| Model.swift | `CarModel.resaleFloorOdometerTenthsKm` | POCHODNA | `Int` | 0,1km | 2000000 (200 000,0 km) → `(resaleRatePercent − resaleFloorRatePercent) × resaleDepreciationStepTenthsKm div resaleDepreciationPercentPointsPerStep`, próg przebiegu dla floor 40% |
| Model.swift | `CarModel.yarisCatalogGrosz` | PARAMETR | `Int` | gr | 4000000 (40 000 PLN) → fikcyjna cena katalogowa Toyota Yaris |
| Model.swift | `CarModel.corollaCatalogGrosz` | PARAMETR | `Int` | gr | 6500000 (65 000 PLN) → fikcyjna cena katalogowa Toyota Corolla |
| Model.swift | `CarModel.camryCatalogGrosz` | PARAMETR | `Int` | gr | 9500000 (95 000 PLN) → fikcyjna cena katalogowa Toyota Camry |
| Model.swift | `CarModel.yarisInsuranceGrosz` | PARAMETR | `Int` | gr/okres | 20000 (200 PLN/mies.) → miesięczne ubezpieczenie posiadanej Toyota Yaris |
| Model.swift | `CarModel.corollaInsuranceGrosz` | PARAMETR | `Int` | gr/okres | 25000 (250 PLN/mies.) → miesięczne ubezpieczenie gotówkowo posiadanej Toyota Corolla |
| Model.swift | `CarModel.camryInsuranceGrosz` | PARAMETR | `Int` | gr/okres | 30000 (300 PLN/mies.) → miesięczne ubezpieczenie posiadanej Toyota Camry |
| Model.swift | `CarModel.yarisServiceGrosz` | PARAMETR | `Int` | gr/serwis | 60000 (600 PLN) → koszt serwisu posiadanej Toyota Yaris |
| Model.swift | `CarModel.corollaServiceGrosz` | PARAMETR | `Int` | gr/serwis | 90000 (900 PLN) → koszt serwisu gotówkowo posiadanej Toyota Corolla |
| Model.swift | `CarModel.camryServiceGrosz` | PARAMETR | `Int` | gr/serwis | 120000 (1200 PLN) → koszt serwisu posiadanej Toyota Camry |
| Model.swift | `CarModel.tierRank` | PARAMETR | `Int` | ranga | 0 Yaris / 1 Corolla / 2 Camry → wymusza przesiadkę na wyższą klasę dla posiadanego auta (`.owned`) |
| Model.swift | `CarModel.tariff` | PARAMETR | `String` | klasa | Basic / Comfort / Premium → nazwa klasy taryfowej przypisanej do modelu |
| Model.swift | `CarModel.farePercent` | PARAMETR | `Int` | % | 100 / 105 / 110 → mnożnik stawki kursu aktywnego modelu |
| Model.swift | `CarModel.catalogPriceGrosz` | POCHODNA | `Int` | gr | cena katalogowa modelu (4000000 / 6500000 / 9500000) |
| Model.swift | `CarModel.resaleRatePercent(atOdometerTenthsKm:)` | POCHODNA | `Double` | % | `max(40, 80 − 2 × clamp(odometr, 0…2000000) / 100000)` → procent ceny katalogowej do prezentacji w UI (nieużywany do zaokrąglania kwoty w groszach) |
| Model.swift | `CarModel.resaleValueGrosz(atOdometerTenthsKm:)` | POCHODNA | `Int` | gr | dokładna arytmetyka całkowita bez przepełnienia i bez wcześniejszego zaokrąglania stawki: `roundHalfUp(catalogPriceGrosz × max(4000000, 8000000 − 2 × clamp(odometr, 0…2000000)) / 10000000)`; jedyna funkcja wyceny własnego auta od 0.32 (Yaris 0/30k/100k/200k+ km = 32000/29600/24000/16000 PLN) |
| Model.swift | `CarModel.resaleValueGrosz` | POCHODNA | `Int` | gr | `resaleValueGrosz(atOdometerTenthsKm: 0)` → wartość bazowa 80% przy 0 km (3200000 / 5200000 / 7600000) oraz reguła walidacji archiwalnych zapisów 0.31 |
| Model.swift | `CarModel.ownedMonthlyInsuranceGrosz` | POCHODNA | `Int` | gr/okres | ubezpieczenie miesięczne własnego auta (20000 / 25000 / 30000) |
| Model.swift | `CarModel.ownedServiceCostGrosz` | POCHODNA | `Int` | gr/serwis | koszt serwisu własnego auta (60000 / 90000 / 120000) |
| Model.swift | `CarModel.upgradeOptions` | POCHODNA | `[CarModel]` | modele | modele spełniające `tierRank > self.tierRank` dla posiadanego auta (Yaris → [Corolla, Camry], Corolla → [Camry], Camry → []) |
| Model.swift | `CarModel.netUpgradeCostGrosz(from:atOdometerTenthsKm:)` | POCHODNA | `Int` | gr | dopłata netto przy trade-in własnego auta `catalogPriceGrosz − current.resaleValueGrosz(atOdometerTenthsKm:)` |
| Model.swift | `CarUpgradeBlock` | SYSTEMOWE | `enum` | blokada | powód blokady rynku: `notAnnual`, `gameDone`, `loanLocked`, `alreadyTopClass`, `servicePending`, `notMonthStart`, `invalidTarget`, `insufficientFunds(shortfallGrosz:)` |
| Model.swift | `VehicleFinancing` | SYSTEMOWE | `String` | forma | `owned` (`"Owned"`), `rental` (`"Rental"`), `loan` (`"Loan"`); niezależna od startowego poziomu trudności; dekoduje także historyczne etykiety `"Easy"`/`"Medium"`/`"Hard"` z zapisów 0.31–0.32 |
| Model.swift | `VehicleFinancing.isOwned` | POCHODNA | `Bool` | flaga | `self == .owned` (posiadane bez długu — aktywuje dynamiczną wycenę aktywów) |
| Model.swift | `VehicleFinancing.canTradeOwnedCar` | POCHODNA | `Bool` | dostęp | `self == .owned` (możliwa wymiana trade-in na wyższą klasę) |
| Model.swift | `VehicleFinancing.canBuyFromRental` | POCHODNA | `Bool` | dostęp | `self == .rental` (możliwe zakończenie najmu i zakup nowego auta za 100% gotówki) |
| Model.swift | `VehicleFinancing.canUseCarMarket` | POCHODNA | `Bool` | dostęp | `self != .loan` (rynek otwarty dla `.owned` i `.rental`, zablokowany dla `.loan`) |
| Model.swift | `VehicleFinancing.monthlyInsuranceGrosz(for:)` | POCHODNA | `Int` | gr/okres | 0 dla `.rental`, inaczej `car.ownedMonthlyInsuranceGrosz` (20000 / 25000 / 30000) |
| Model.swift | `VehicleFinancing.serviceCostGrosz(for:)` | POCHODNA | `Int` | gr/serwis | 0 dla `.rental`, inaczej `car.ownedServiceCostGrosz` (60000 / 90000 / 120000) |
| Model.swift | `VehicleFinancing.insuranceCost(for:days:period:offset:)` | POCHODNA | `Int` | gr | `GameCalendar.accrual` od `monthlyInsuranceGrosz(for:)` dla 28 lub 35 dni |
| Model.swift | `VehicleFinancing.cost(days:shifts:period:offset:monthlyInstallmentGrosz:)` | POCHODNA | `Int` | gr | `.owned`: 0, `.rental`: `shifts × Vehicle.rentalGrosz` (7000/zmianę), `.loan`: `GameCalendar.accrual(monthlyInstallmentGrosz, ...)` (domyślnie 200000, dla ostatniej raty `min(saldo, rata)`) |
| Model.swift | `Vehicle.startingCar` | PARAMETR | `CarModel` | model | Easy → Yaris, Medium → Corolla, Hard → Camry |
| Model.swift | `Vehicle.startingFinancing` | PARAMETR | `VehicleFinancing` | forma | Easy → `owned`, Medium → `rental`, Hard → `loan` |
| Model.swift | `Vehicle.monthlyInsuranceGrosz(for:)` | POCHODNA | `Int` | gr/okres | Deleguje do `startingFinancing.monthlyInsuranceGrosz(for:)` |
| Model.swift | `Vehicle.serviceCostGrosz(for:)` | POCHODNA | `Int` | gr/serwis | Deleguje do `startingFinancing.serviceCostGrosz(for:)` |
| Model.swift | `Vehicle.insuranceCost(for:days:period:offset:)` | POCHODNA | `Int` | gr | Deleguje do `startingFinancing.insuranceCost(for:days:period:offset:)` |
| Model.swift | `Ride.carModel` | STAN | `CarModel` | model | kopia `Game.activeCar` przy tworzeniu oferty; wyznacza taryfę kursu bez nadpisywania historii po zmianie auta |
| Model.swift | `Game.activeFinancing` | STAN | `VehicleFinancing` | forma | aktualna forma finansowania/posiadania; startowo `vehicle.startingFinancing`, przechodzi jednokierunkowo `.rental → .owned` po zakupie gotówkowym oraz `.loan → .owned` po całkowitej spłacie kredytu (nadpłatą lub ostatnią ratą) |
| Model.swift | `Game.activeCar` | STAN | `CarModel` | model | aktualnie posiadany/używany model auta; startowo `vehicle.startingCar`, zmieniany wyłącznie atomowo przez `upgradeCar(to:)` |
| Model.swift | `Game.monthlyCars` | STAN | `[CarModel]` | miesiące | 12-elementowa historia aktywnego modelu auta w każdym miesiącu gry (wcześniejsze miesiące niezmienne) |
| Model.swift | `Game.monthlyFinancing` | STAN | `[VehicleFinancing]` | miesiące | 12-elementowa historia aktywnej formy finansowania/posiadania w każdym miesiącu gry (wcześniejsze miesiące niezmienne) |
| Model.swift | `Game.activeCarOdometerTenthsKm` | STAN | `Int` | 0,1km | przebieg aktywnego auta; start 0, rośnie przy `drive`, zeruje się na zakup nowego auta i reset (nie zeruje się na serwisie) |
| Model.swift | `Game.activeCarOdometerKm` | POCHODNA | `Double` | km | `activeCarOdometerTenthsKm / 10` |
| Model.swift | `Game.activeCarResaleRatePercent` | POCHODNA | `Double` | % | `CarModel.resaleRatePercent(atOdometerTenthsKm: activeCarOdometerTenthsKm)` → bieżący procent ceny katalogowej aktywnego auta do wyświetlania w UI |
| Model.swift | `Game.activeMonthlyInsuranceGrosz` | POCHODNA | `Int` | gr/okres | `activeFinancing.monthlyInsuranceGrosz(for: activeCar)` |
| Model.swift | `Game.activeServiceCostGrosz` | POCHODNA | `Int` | gr/serwis | `activeFinancing.serviceCostGrosz(for: activeCar)` |
| Model.swift | `Game.disposableBalanceGrosz` | POCHODNA | `Int` | gr | bieżące saldo gotówki rozporządzalnej (`year.living?.disposableBalanceGrosz ?? 0`) |
| Model.swift | `Game.ownedCarValueGrosz` | POCHODNA | `Int` | gr | oddzielna bieżąca wycena posiadanego auta dla `activeFinancing == .owned` (`activeCar.resaleValueGrosz(atOdometerTenthsKm: activeCarOdometerTenthsKm)`); 0 dla najmu (`.rental`), kredytu (`.loan`) i kontroli 0.24; serwis jej nie przywraca; nigdy nie doliczana do gotówki ani rankingu |
| Model.swift | `Game.carMarketOptions` | POCHODNA | `[CarModel]` | modele | dla `.rental`: wszystkie 3 modele `[Yaris, Corolla, Camry]` (w tym Yaris jako niższa klasa); dla `.owned`: `activeCar.upgradeOptions`; dla `.loan`: `[]` |
| Model.swift | `Game.carMarketBlock` | POCHODNA | `CarUpgradeBlock?` | blokada | ogólny stan dostępności rynku aut dla bieżącego momentu gry (`nil`, gdy okno zakupu na 1. dniu miesiąca jest otwarte) |
| Model.swift | `Game.carMarketRequiredCashGrosz(for:)` | POCHODNA | `Int` | gr | wymagana gotówka: 100% ceny katalogowej dla `.rental`, dopłata netto po dynamicznym trade-in dla `.owned` |
| Model.swift | `Game.carUpgradeBlock(to:)` | POCHODNA | `CarUpgradeBlock?` | blokada | dokładna do grosza walidacja zakupu/przesiadki: dla `.rental` `disposableBalanceGrosz >= target.catalogPriceGrosz` (0 trade-in); dla `.owned` `disposableBalanceGrosz + resaleValueGrosz >= target.catalogPriceGrosz` |
| Model.swift | `Game.canUpgradeCar(to:)` | POCHODNA | `Bool` | dostęp | `carUpgradeBlock(to:) == nil` |
| Model.swift | `Game.hasAffordableUpgradeNow` | POCHODNA | `Bool` | dostęp | czy istnieje model z `carMarketOptions` spełniający `canUpgradeCar(to:)` |
| Model.swift | `Game.upgradeCar(to:)` | POCHODNA | `Bool` | transakcja | atomowy zapis pary: dla `.rental` `rentalReturn` (0 gr, bez sprzedaży) + `purchase` (100% katalogowej) z trwałym przejściem `activeFinancing = .owned` i aktualizacją `monthlyFinancing[monthIndex...]`; dla `.owned` `sale` (dynamiczna wycena 0.32) + `purchase` (100% katalogowej); aktualizuje `carHistory`, zeruje `activeCarOdometerTenthsKm` i `distanceSinceServiceTenthsKm`, aktualizuje `activeCar` i `monthlyCars[monthIndex...]`; przy blokadzie zwraca `false` bez mutacji |
| Model.swift | `Game.carTransactions` | STAN | `[CarTransaction]` | ledger | chronologiczny ledger parzystych, atomowych wpisów (`rentalReturn`+`purchase` przy przejściu z najmu, `sale`+`purchase` przy wymianie własnego auta) |
| Model.swift | `Game.carHistory` | STAN | `[CarHistoryEntry]` | historia | chronologiczna historia wszystkich aut używanych w roku z ich formą finansowania, przebiegiem, serwisami, taryfą oraz statusem zwrotu najmu lub sprzedaży |
| Results.swift | `CarTransaction.Kind` | SYSTEMOWE | `String` | typ | `sale`, `purchase` lub `rentalReturn` (zwrot wynajętego auta z zerowym przepływem, odrębny od sprzedaży) |
| Results.swift | `CarTransaction.transactionId` | SYSTEMOWE | `Int` | klucz | 1-bazowy identyfikator pary zwrot/zakup albo sprzedaż/zakup |
| Results.swift | `CarTransaction.sequence` | SYSTEMOWE | `Int` | kolejność | 1-bazowy numer pozycji w ledgerze (nieparzyste `rentalReturn`/`sale`, parzyste `purchase`) |
| Results.swift | `CarTransaction.kind` | STAN | `CarTransaction.Kind` | typ | rodzaj pozycji (`rentalReturn` lub `sale` przed `purchase`) |
| Results.swift | `CarTransaction.week` | STAN | `Int` | tydz. | tydzień transakcji (pierwszy tydzień miesiąca 1…48) |
| Results.swift | `CarTransaction.month` | STAN | `Int` | miesiąc | miesiąc transakcji (1…12) |
| Results.swift | `CarTransaction.day` | STAN | `Int` | dzień | indeks dnia transakcji (zawsze 0 — poniedziałek przed zmianą) |
| Results.swift | `CarTransaction.carModel` | STAN | `CarModel` | model | model zwracany/sprzedawany lub kupowany |
| Results.swift | `CarTransaction.amountGrosz` | STAN | `Int` | gr | 0 dla `rentalReturn`, dynamiczna wycena od przebiegu aktywnego auta w 0.32–0.33 (lub 80% w 0.31) dla `sale`, 100% katalogowej dla `purchase` |
| Results.swift | `CarTransaction.signedCashFlowGrosz` | STAN | `Int` | gr | przepływ gotówki ze znakiem (`0` dla `rentalReturn`, `+amountGrosz` dla `sale`, `−amountGrosz` dla `purchase`) |
| Results.swift | `CarTransaction.carOdometerTenthsKm` | STAN | `Int` | 0,1km | przebieg zwracanego/sprzedawanego auta przy `rentalReturn`/`sale`, 0 przy `purchase` |
| Results.swift | `CarTransaction.totalOdometerTenthsKm` | STAN | `Int` | 0,1km | łączny przebieg kariery w momencie transakcji |
| Results.swift | `CarTransaction.cashBeforeTransactionGrosz` | STAN | `Int` | gr | saldo gotówki rozporządzalnej dostępne przed parą transakcyjną |
| Results.swift | `CarTransaction.cashAfterEntryGrosz` | STAN | `Int` | gr | saldo gotówki po danej pozycji ledgera (niezmienione po `rentalReturn`, po `purchase` zawsze ≥ 0) |
| Results.swift | `CarHistoryEntry.AcquisitionKind` | SYSTEMOWE | `String` | źródło | `starting` (auto startowe) lub `cashPurchase` (zakup gotówkowy) |
| Results.swift | `CarHistoryEntry.index` | SYSTEMOWE | `Int` | numer | 1-bazowy numer samochodu w historii roku |
| Results.swift | `CarHistoryEntry.carModel` | STAN | `CarModel` | model | model samochodu |
| Results.swift | `CarHistoryEntry.tariff` | STAN | `String` | klasa | taryfa przypisana do samochodu (`Basic` / `Comfort` / `Premium`) |
| Results.swift | `CarHistoryEntry.farePercent` | STAN | `Int` | % | mnożnik taryfy samochodu (`100` / `105` / `110`) |
| Results.swift | `CarHistoryEntry.financing` | STAN | `VehicleFinancing` | forma | forma finansowania/posiadania danego samochodu (`Owned` / `Rental` / `Loan`) |
| Results.swift | `CarHistoryEntry.acquisitionKind` | STAN | `CarHistoryEntry.AcquisitionKind` | źródło | `starting` albo `cashPurchase` |
| Results.swift | `CarHistoryEntry.startWeek` | STAN | `Int` | tydz. | tydzień rozpoczęcia użytkowania samochodu (1…52) |
| Results.swift | `CarHistoryEntry.startMonth` | STAN | `Int` | miesiąc | miesiąc rozpoczęcia użytkowania samochodu (1…12) |
| Results.swift | `CarHistoryEntry.soldAtWeek` | STAN | `Int?` | tydz. | tydzień sprzedaży własnego samochodu albo `nil` dla auta aktywnego/zwróconego z najmu |
| Results.swift | `CarHistoryEntry.soldAtMonth` | STAN | `Int?` | miesiąc | miesiąc sprzedaży własnego samochodu albo `nil` dla auta aktywnego/zwróconego z najmu |
| Results.swift | `CarHistoryEntry.returnedAtWeek` | STAN | `Int?` | tydz. | tydzień zwrotu wynajętego auta (0.33+) albo `nil` dla auta aktywnego/własnego |
| Results.swift | `CarHistoryEntry.returnedAtMonth` | STAN | `Int?` | miesiąc | miesiąc zwrotu wynajętego auta (0.33+) albo `nil` dla auta aktywnego/własnego |
| Results.swift | `CarHistoryEntry.odometerTenthsKm` | STAN | `Int` | 0,1km | całkowity przebieg przejechany na tym samochodzie |
| Results.swift | `CarHistoryEntry.serviceCount` | STAN | `Int` | serwisy | liczba obowiązkowych serwisów wykonanych na tym samochodzie |
| Results.swift | `CarHistoryEntry.serviceCostGrosz` | STAN | `Int` | gr | łączny koszt serwisów wykonanych na tym samochodzie |
| Results.swift | `CarHistoryEntry.purchasePriceGrosz` | STAN | `Int?` | gr | cena katalogowa zakupu albo `nil` dla auta startowego |
| Results.swift | `CarHistoryEntry.salePriceGrosz` | STAN | `Int?` | gr | przychód ze sprzedaży własnego auta albo `nil` dla auta niesprzedanego / zwróconego z najmu |
| Results.swift | `CarHistoryEntry.purchaseTransactionId` | STAN | `Int?` | klucz | identyfikator transakcji zakupu albo `nil` dla auta startowego |
| Results.swift | `CarHistoryEntry.saleTransactionId` | STAN | `Int?` | klucz | identyfikator transakcji sprzedaży własnego auta albo `nil` dla auta niesprzedanego / zwróconego z najmu |
| Results.swift | `CarHistoryEntry.returnTransactionId` | STAN | `Int?` | klucz | identyfikator transakcji zwrotu wynajętego auta (0.33+) albo `nil` dla auta aktywnego/własnego |
| Results.swift | `Summary.carSaleRevenueGrosz` | POCHODNA | `Int?` | gr | suma przychodów wyłącznie z `.sale` w okresie od 0.31 (poza podstawą 12% podatku; 0 przy zwrocie najmu); `nil` przed 0.31 i w kontroli 0.24 |
| Results.swift | `Summary.carPurchaseExpenseGrosz` | POCHODNA | `Int?` | gr | suma wydatków na zakup aut w okresie od 0.31 (poza podstawą 12% podatku); `nil` przed 0.31 i w kontroli 0.24 |
| Results.swift | `Summary.carModel` | STAN | `CarModel?` | model | aktywny model auta okresu (lub końcowy w roku) od 0.31; `nil` przed 0.31 i w kontroli 0.24 |
| Results.swift | `Summary.financing` | STAN | `VehicleFinancing?` | forma | aktywna forma finansowania/posiadania okresu (`Owned`/`Rental`/`Loan`, historycznie `Easy`/`Medium`/`Hard` w 0.31–0.32); `nil` przed 0.31 i w kontroli 0.24 |
| Results.swift | `Result.startingVehicleModel` | STAN | `String?` | model | startowy model auta w zapisie od 0.31; `nil` przed 0.31 i w kontroli 0.24 |
| Results.swift | `Result.startingTariff` | STAN | `String?` | klasa | startowa taryfa w zapisie od 0.31; `nil` przed 0.31 i w kontroli 0.24 |
| Results.swift | `Result.activeCarModel` | STAN | `CarModel?` | model | końcowy aktywny model auta w zapisie od 0.31; `nil` przed 0.31 i w kontroli 0.24 |
| Results.swift | `Result.activeFinancing` | STAN | `VehicleFinancing?` | forma | końcowa aktywna forma finansowania/posiadania w zapisie od 0.33 (`Owned`/`Rental`/`Loan`); `nil` przed 0.33 i w kontroli 0.24 |
| Results.swift | `Result.activeCarOdometerTenthsKm` | STAN | `Int?` | 0,1km | końcowy przebieg aktywnego auta w zapisie od 0.31; `nil` przed 0.31 i w kontroli 0.24 |
| Results.swift | `Result.ownedCarValueGrosz` | STAN | `Int?` | gr | oddzielna końcowa wycena posiadanego auta dla `activeFinancing == .owned` (dynamiczna od `activeCarOdometerTenthsKm` w 0.32–0.33, stałe 80% w 0.31) lub 0 dla najmu/kredytu; `nil` przed 0.31 i w kontroli 0.24 |
| Results.swift | `Result.monthlyCars` | STAN | `[CarModel]?` | miesiące | kopia 12 miesięcznych modeli aut w zapisie od 0.31; `nil` przed 0.31 i w kontroli 0.24 |
| Results.swift | `Result.monthlyFinancing` | STAN | `[VehicleFinancing]?` | miesiące | kopia 12 miesięcznych form finansowania/posiadania w zapisie od 0.31 (`Owned`/`Rental`/`Loan` w 0.33); `nil` przed 0.31 i w kontroli 0.24 |
| Results.swift | `Result.carHistory` | STAN | `[CarHistoryEntry]?` | historia | pełna historia aut w zapisie od 0.31 (ze zwrotami najmu w 0.33); `nil` przed 0.31 i w kontroli 0.24 |
| Results.swift | `Result.carTransactions` | STAN | `[CarTransaction]?` | ledger | pełny atomowy ledger transakcji zwrotu najmu/sprzedaży i zakupu w zapisie od 0.31; `nil` przed 0.31 i w kontroli 0.24 |

## Kredyt i wcześniejsza spłata

Fikcyjne parametry wersji próbnej 0.34 PREVIEW do odbioru L0. Poziom trudności (`Easy`/`Medium`/`Hard`) ustala wyłącznie start (auto, finansowanie, niezmienną kategorię rankingu); po starcie obowiązują wspólne reguły zależne wyłącznie od `activeFinancing`, `activeCar` i `loanBalanceGrosz`. Startowy kapitał kredytu równa się cenie katalogowej auta na kredyt (Camry 95 000 PLN), rata miesięczna wynosi 2 000 PLN z jawnym uproszczeniem `0%` odsetek (parametr `Rules.loanInterestRatePercent` przygotowany pod przyszłe rozszerzenie) oraz ograniczeniem ostatniej raty do `min(saldo, rata)`. Przy zwykłej spłacie zachowany jest parytet do grosza z 0.33 (w tym przy ujemnej gotówce, bez kar i upadłości, z ratą obniżającą podstawę 12% podatku). Dobrowolna nadpłata kapitału na 1. dniu miesiąca przed startem zmiany/zamknięciem dnia (zablokowana przy `servicePending`/`isServiceToday` i po finale) jest księgowana poza podstawą podatku bez podwójnego pobrania; pełna spłata (nadpłatą lub ostatnią ratą) przełącza `activeFinancing = .owned`, kończy raty bez fikcyjnej sprzedaży/kupna i zachowuje przebieg, serwis, paliwo, taryfę, rating, historię, RNG oraz startową kategorię rankingu. Wartość auta netto (`carMarketValueGrosz − loanBalanceGrosz`, może być ujemna) jest obliczana i wyświetlana osobno poza gotówką i rankingiem.

| Plik | Nazwa | Rodzaj | Typ | Jednostka | Wartość, moment i wpływ |
|---|---|---|---|---|---|
| Model.swift | `Rules.loanInterestRatePercent` | PARAMETR | `Int` | % | 0 → jawnie uproszczone oprocentowanie kredytu w 0.34 (parametr do przyszłego rozszerzenia, bez nowych odsetek na tym etapie) |
| Model.swift | `Rules.parsePLNToGrosz(_:)` | POCHODNA | `Int?` | gr | dokładny parser kwoty PLN (do 2 miejsc po kropce/przecinku, bez arytmetyki zmiennoprzecinkowej i z ochroną przed przepełnieniem); odrzuca tekst, znaki, >2 cyfry po przecinku |
| Model.swift | `Vehicle.startingLoanPrincipalGrosz` | POCHODNA | `Int` | gr | kapitał startowy kredytu wg startowego finansowania: `startingCar.catalogPriceGrosz` dla `.loan` (Hard Camry 9500000), `0` dla `.owned`/`.rental` |
| Model.swift | `LoanPrepaymentBlock` | SYSTEMOWE | `enum` | blokada | powód blokady nadpłaty kredytu: `notAnnual`, `gameDone`, `noActiveLoan`, `servicePending`, `notMonthStart`, `noAvailableCash`, `nonPositiveAmount`, `exceedsAvailableCash(availableGrosz:)`, `exceedsLoanBalance(balanceGrosz:)` |
| Model.swift | `Game.startingLoanPrincipalGrosz` | STAN | `Int` | gr | początkowy kapitał kredytu w roku gry (`9500000` dla Hard, `0` dla Easy/Medium oraz w kontroli 0.24) |
| Model.swift | `Game.monthlyLoanInstallmentCapGrosz` | STAN | `[Int]` | gr/mies. | 12-elementowa tablica miesięcznych limitów regularnej raty (`min(saldoPoNadpłatachNaPoczątkuMiesiąca, 200000)` dla `.loan`, `0` dla `.owned`/`.rental`) |
| Model.swift | `Game.loanTransactions` | STAN | `[LoanTransaction]` | ledger | chronologiczny rejestr wszystkich dobrowolnych nadpłat kapitału kredytu |
| Model.swift | `Game.currentMonthLoanInstallmentCapGrosz` | POCHODNA | `Int` | gr/mies. | miesięczny limit regularnej raty bieżącego miesiąca (`monthlyLoanInstallmentCapGrosz[monthIndex]` dla aktywnego `.loan`, inaczej `0`) |
| Model.swift | `Game.loanPrepaymentPaidGrosz` | POCHODNA | `Int` | gr | łączna suma dobrowolnych nadpłat kapitału w roku gry (0 w kontroli 0.24) |
| Model.swift | `Game.loanInstallmentPaidGrosz` | POCHODNA | `Int` | gr | łączna suma spłaconych regularnych rat kapitałowych (zamknięte tygodnie `.loan` + narosłe dni bieżącego tygodnia; 0 w kontroli 0.24) |
| Model.swift | `Game.loanPrincipalPaidGrosz` | POCHODNA | `Int` | gr | `loanInstallmentPaidGrosz + loanPrepaymentPaidGrosz` → łącznie spłacony kapitał |
| Model.swift | `Game.loanBalanceGrosz` | POCHODNA | `Int` | gr | `max(0, startingLoanPrincipalGrosz − loanPrincipalPaidGrosz)` → bieżące faktyczne saldo zadłużenia (nigdy ujemne; 0 dla Easy/Medium, po pełnej spłacie i w kontroli 0.24) |
| Model.swift | `Game.carMarketValueGrosz` | POCHODNA | `Int` | gr | dynamiczna wartość rynkowa aktywnego auta (`activeCar.resaleValueGrosz(atOdometerTenthsKm:)`) dla `.owned` i `.loan`, `0` dla `.rental` i kontroli 0.24 |
| Model.swift | `Game.netCarValueGrosz` | POCHODNA | `Int` | gr | `carMarketValueGrosz − loanBalanceGrosz` dla `.owned` i `.loan` (może być ujemna, np. −19 000 PLN na starcie Hard), `0` dla `.rental` i kontroli 0.24; oddzielona od gotówki i rankingu |
| Model.swift | `Game.loanPrepaymentWindowBlock` | POCHODNA | `LoanPrepaymentBlock?` | blokada | strukturalna blokada okna nadpłaty (tryb roczny, brak końca gry, aktywny kredyt z saldem > 0, brak `servicePending`/`isServiceToday`, 1. dzień miesiąca przed zmianą) |
| Model.swift | `Game.loanPrepaymentBlock` | POCHODNA | `LoanPrepaymentBlock?` | blokada | ogólna blokada nadpłaty (okno + wymagana dodatnia gotówka rozporządzalna) |
| Model.swift | `Game.loanPrepaymentBlock(amountGrosz:)` | POCHODNA | `LoanPrepaymentBlock?` | blokada | dokładna do grosza walidacja kwoty nadpłaty (`> 0`, `≤ disposableBalanceGrosz`, `≤ loanBalanceGrosz`) |
| Model.swift | `Game.canPrepayLoan(amountGrosz:)` | POCHODNA | `Bool` | dostęp | `loanPrepaymentBlock(amountGrosz:) == nil` |
| Model.swift | `Game.maxLoanPrepaymentGrosz` | POCHODNA | `Int` | gr | maksymalna dozwolona nadpłata w bieżącym momencie (`min(max(0, disposableBalanceGrosz), loanBalanceGrosz)` gdy okno otwarte, inaczej `0`) |
| Model.swift | `Game.hasLoanPrepaymentAvailableNow` | POCHODNA | `Bool` | dostęp | `maxLoanPrepaymentGrosz > 0` |
| Model.swift | `Game.prepayLoan(amountGrosz:)` | POCHODNA | `Bool` | transakcja | księguje `LoanTransaction` poza podstawą 12% podatku (bez podwójnego pobrania); przy wyzerowaniu salda natychmiast przełącza `activeFinancing = .owned`, zeruje przyszłe raty i zapisuje tydzień/miesiąc spłaty w `carHistory`; przy błędnej kwocie/blokadzie zwraca `false` bez mutacji |
| Results.swift | `LoanTransaction.transactionId` | SYSTEMOWE | `Int` | klucz | 1-bazowy numer kolejny dobrowolnej nadpłaty kredytu |
| Results.swift | `LoanTransaction.week` | STAN | `Int` | tydz. | tydzień nadpłaty (pierwszy tydzień miesiąca 1…48) |
| Results.swift | `LoanTransaction.month` | STAN | `Int` | miesiąc | miesiąc nadpłaty (1…12) |
| Results.swift | `LoanTransaction.day` | STAN | `Int` | dzień | indeks dnia nadpłaty (zawsze 0 — poniedziałek przed startem zmiany) |
| Results.swift | `LoanTransaction.carModel` | STAN | `CarModel` | model | aktywny model auta objęty kredytem w momencie nadpłaty |
| Results.swift | `LoanTransaction.amountGrosz` | STAN | `Int` | gr | dodatnia kwota dobrowolnej nadpłaty kapitału (`> 0`, `≤ cashBefore`, `≤ balanceBefore`) |
| Results.swift | `LoanTransaction.signedCashFlowGrosz` | STAN | `Int` | gr | przepływ gotówki ze znakiem (`−amountGrosz`) |
| Results.swift | `LoanTransaction.loanBalanceBeforeGrosz` | STAN | `Int` | gr | saldo kredytu bezpośrednio przed nadpłatą |
| Results.swift | `LoanTransaction.loanBalanceAfterGrosz` | STAN | `Int` | gr | saldo kredytu bezpośrednio po nadpłacie (`≥ 0`) |
| Results.swift | `LoanTransaction.cashBeforeTransactionGrosz` | STAN | `Int` | gr | gotówka rozporządzalna przed nadpłatą |
| Results.swift | `LoanTransaction.cashAfterTransactionGrosz` | STAN | `Int` | gr | gotówka rozporządzalna po nadpłacie (`≥ 0`) |
| Results.swift | `LoanTransaction.paidOffLoan` | STAN | `Bool` | flaga | `true`, jeśli dana nadpłata wyzerowała saldo kredytu i zakończyła finansowanie `.loan` |
| Results.swift | `CarHistoryEntry.loanPaidOffAtWeek` | STAN | `Int?` | tydz. | tydzień całkowitej spłaty kredytu (nadpłatą na 1. dniu miesiąca lub ostatnią ratą na końcu miesiąca) w 0.34+; `nil` przed spłatą lub dla aut bez kredytu |
| Results.swift | `CarHistoryEntry.loanPaidOffAtMonth` | STAN | `Int?` | miesiąc | miesiąc całkowitej spłaty kredytu w 0.34+; `nil` przed spłatą lub dla aut bez kredytu |
| Results.swift | `Summary.loanPrepaymentGrosz` | POCHODNA | `Int?` | gr | suma dobrowolnych nadpłat kapitału kredytu w okresie od 0.34 (poza podstawą 12% podatku); `nil` przed 0.34 i w kontroli 0.24 |
| Results.swift | `Summary.endLoanBalanceGrosz` | POCHODNA | `Int?` | gr | saldo zadłużenia kredytu na zamknięcie tygodnia, miesiąca lub roku w 0.34 (`≥ 0`); `nil` przed 0.34 i w kontroli 0.24 |
| Results.swift | `Result.startingLoanPrincipalGrosz` | STAN | `Int?` | gr | początkowy kapitał kredytu w zapisie od 0.34 (`9500000` dla Hard, `0` dla Easy/Medium); `nil` przed 0.34 i w kontroli 0.24 |
| Results.swift | `Result.loanInterestRatePercent` | STAN | `Int?` | % | oprocentowanie kredytu zastosowane w rozgrywce od 0.34 (`0`); `nil` przed 0.34 i w kontroli 0.24 |
| Results.swift | `Result.loanInstallmentPaidGrosz` | STAN | `Int?` | gr | suma spłaconych regularnych rat kapitałowych w roku w zapisie od 0.34; `nil` przed 0.34 i w kontroli 0.24 |
| Results.swift | `Result.loanPrepaymentPaidGrosz` | STAN | `Int?` | gr | suma dobrowolnych nadpłat kapitału w roku w zapisie od 0.34; `nil` przed 0.34 i w kontroli 0.24 |
| Results.swift | `Result.loanBalanceGrosz` | STAN | `Int?` | gr | końcowe saldo kredytu w zapisie od 0.34 (`≥ 0`, równe `year.endLoanBalanceGrosz`); `nil` przed 0.34 i w kontroli 0.24 |
| Results.swift | `Result.carMarketValueGrosz` | STAN | `Int?` | gr | końcowa dynamiczna wartość rynkowa aktywnego auta w zapisie od 0.34 (`0` dla najmu); `nil` przed 0.34 i w kontroli 0.24 |
| Results.swift | `Result.netCarValueGrosz` | STAN | `Int?` | gr | końcowa wartość auta netto (`carMarketValueGrosz − loanBalanceGrosz`, może być ujemna) w zapisie od 0.34; `nil` przed 0.34 i w kontroli 0.24 |
| Results.swift | `Result.loanTransactions` | STAN | `[LoanTransaction]?` | ledger | pełny chronologiczny rejestr dobrowolnych nadpłat kredytu w zapisie od 0.34; `nil` przed 0.34 i w kontroli 0.24 |

## Autozapis i wznawianie gry

Realizacja odłożonego v0.27 w wersji **0.35 PREVIEW** przy zachowaniu 100% parytetu modelu ekonomii z 0.34. Jedna aktywna rozgrywka zapisywana jest trwale i atomowo (plik tymczasowy + `F_FULLFSYNC`/`fsync` + weryfikacja bajt-po-bajcie + promocja kopii zapasowej + atomowy `rename` + `fsync` katalogu) po każdej faktycznej mutacji stanu w katalogu osobnym od ukończonych raportów i rankingu. Opóźnienie prezentacji `WeekSimulation` (15 s / Skip) pozostaje odłączone od zapisywanego stanu silnika. Schemat jest wersjonowany i walidowany przed wczytaniem (bez cichego resetu i bez utraty ostatniego poprawnego zapisu); zakończony rok nie jest aktywną grą, a finał zapisuje wynik w rankingu dokładnie raz.

| Plik | Nazwa | Rodzaj | Typ | Jednostka | Wartość, moment i wpływ |
|---|---|---|---|---|---|
| Model.swift | `Game.shiftStartEnergy` | POCHODNA | `Double` | pkt | odczyt prywatnego `startEnergy` do bezstratnego zapisu aktywnej gry i walidacji stanu w trakcie zmiany |
| Model.swift | `Game.init(restoringId:...)` | SYSTEMOWE | `Game` | konstruktor | bezstratne odtworzenie wszystkich 38 pól stanu `Game` po walidacji zapisu bez poboru RNG i ponownego losowania ofert |
| Results.swift | `AtomicFileIO.syncDescriptor(_:fullSync:)` | SYSTEMOWE | `Void` | I/O | trwała synchronizacja deskryptora pliku (`F_FULLFSYNC` gdy `fullSync == true`, z fallbackiem `fsync`) |
| Results.swift | `AtomicFileIO.syncDirectory(_:)` | SYSTEMOWE | `Void` | I/O | synchronizacja `fsync` katalogu nadrzędnego po publikacji/usunięciu pliku |
| Results.swift | `AtomicFileIO.writeDurableTempFile(_:in:prefix:fullSync:)` | SYSTEMOWE | `URL` | I/O | zapis pełnego bufora do unikalnego ukrytego pliku tymczasowego z `O_EXCL` (tryb `0600`) i synchronizacją |
| Results.swift | `AtomicFileIO.writeNewFileAtomically(_:to:)` | SYSTEMOWE | `Void` | I/O | atomowa publikacja nowego pliku bez nadpisywania istniejącego (`link` + `unlink` pliku tymczasowego) — używana przez `Result.save(in:)` |
| Results.swift | `AtomicFileIO.atomicReplace(_:destination:syncDir:)` | SYSTEMOWE | `Void` | I/O | atomowa podmiana docelowego pliku przez POSIX `rename` i opcjonalny `fsync` katalogu |
| Results.swift | `AtomicFileIO.copyFileAtomically(from:to:)` | SYSTEMOWE | `Void` | I/O | atomowa kopia pliku przez trwały plik tymczasowy i `rename` (używana m.in. przez `restoreBackup()`) |
| Results.swift | `AtomicFileIO.linkBackupAtomically(from:to:)` | SYSTEMOWE | `Void` | I/O | atomowa promocja poprzedniego poprawnego zapisu na kopię zapasową (`link` + `rename`, fallback do `copyFileAtomically`) |
| Results.swift | `ActiveGameLoadError` | SYSTEMOWE | `enum` | błąd | klasyfikacja błędów wczytania/walidacji aktywnego zapisu: `unreadableFile`, `corruptJSON`, `incompatibleSchemaVersion`, `incompatibleAppVersion`, `incompleteData`, `completedGameNotActive`, `invalidState`, `missingPrimaryWithBackup`, `missingPrimaryWithCorruptBackup`, `cleanupFailedAfterCompletion` |
| Results.swift | `GameSnapshot` | STAN | `struct` | zrzut | pełny bezstratny zrzut `Codable` wszystkich 38 pól aktywnej rozgrywki (ekonomia, kalendarz, auta, finansowanie, kredyt, serwisy, oceny, pogoda, prognoza, popyt, log, oferty, RNG) |
| Results.swift | `GameSnapshot.activeShift` | STAN | `Choice?` | zmiana | identyfikator otwartej zmiany (`Morning` / `Evening` / `nil`), walidowany względem `plan[day]` |
| Results.swift | `GameSnapshot.seed` | ROZKŁAD / RNG | `String` | ziarno | dokładny zapis dziesiętny ASCII 64-bitowego `Game.seed: UInt64` bez ryzyka utraty precyzji liczb > 2⁵³ w JSON |
| Results.swift | `ActiveGameSave.currentSchemaVersion` | PARAMETR | `Int` | wersja | `1` → bieżąca obsługiwana wersja schematu aktywnego zapisu |
| Results.swift | `ActiveGameSave.currentAppVersion` | SYSTEMOWE | `String` | wersja | `"0.38"` → znacznik wersji aplikacji zapisującej aktywną rozgrywkę |
| Results.swift | `ActiveGameSave.supportedAppVersions` | SYSTEMOWE | `Set<String>` | wersje | `{"0.35", "0.36", "0.37", "0.38"}` → zbiór akceptowanych wersji aplikacji w aktywnym zapisie (bez migracji schematu `schemaVersion = 1`) |
| Results.swift | `ActiveGameSave.schemaVersion` | STAN | `Int` | wersja | zapisany numer wersji schematu aktywnego zapisu |
| Results.swift | `ActiveGameSave.appVersion` | STAN | `String` | wersja | zapisany numer wersji aplikacji aktywnego zapisu |
| Results.swift | `ActiveGameSave.savedAt` | STAN | `Date` | czas | lokalny znacznik czasu ostatniego atomowego autozapisu |
| Results.swift | `ActiveGameSave.game` | STAN | `GameSnapshot` | zrzut | osadzony pełny zrzut aktywnego stanu gry |
| Results.swift | `ActiveGameSave.decodeAndValidate(from:)` | POCHODNA | `(ActiveGameSave, Game)` | walidacja | dekoduje JSON, rozróżnia błędy uszkodzonego JSON / niezgodnej wersji / brakujących pól i wywołuje pełną walidację `validatedGame()` |
| Results.swift | `ActiveGameSave.validatedGame()` | POCHODNA | `Game` | walidacja | pełny chronologiczny replay przed wczytaniem (odrzuca `weeks.count == 52`, sprawdza kalendarz, pogodę/popyt, 64-bitowy seed, oferty i energię otwartej zmiany, log kursów, ślady zmian, reputację, serwisy, transakcje aut/kredytu i zamknięte tygodnie) |
| Results.swift | `ActiveGameSaveOutcome` | SYSTEMOWE | `struct` | wynik | wynik publikacji aktywnego zapisu (`save: ActiveGameSave`, `cleanupError: String?`) rozdzielający błędy przed punktem zatwierdzenia (`throw`) od post-commit cleanup |
| Results.swift | `ActiveGameInspection` | SYSTEMOWE | `enum` | status | wynik inspekcji przy starcie: `none`, `alreadyCompleted(Result)`, `valid(ActiveGameSave, Game)`, `invalid(ActiveGameLoadError, hasValidBackup:)` |
| Results.swift | `ActiveGameStore.primaryFilename` | SYSTEMOWE | `String` | plik | `"active-game.json"` → nazwa pliku głównego aktywnego zapisu |
| Results.swift | `ActiveGameStore.backupFilename` | SYSTEMOWE | `String` | plik | `"active-game.backup.json"` → nazwa pliku ostatniej poprzedniej poprawnej kopii zapasowej |
| Results.swift | `ActiveGameStore.defaultDirectory` | SYSTEMOWE | `URL` | ścieżka | katalog zapisu aktywnej gry: `TAXI_ACTIVE_SAVE_DIR`, inaczej `<TAXI_RESULTS_DIR>/.active-save/`, inaczej `~/Library/Application Support/Economy Simulator 1/ActiveGame/` (osobno od `Results/`) |
| Results.swift | `ActiveGameStore.directory` | STAN | `URL` | ścieżka | aktywny katalog magazynu zapisu |
| Results.swift | `ActiveGameStore.fullSync` | PARAMETR | `Bool` | I/O | domyślnie `true` (`F_FULLFSYNC` + `fsync` katalogu); opcjonalnie `false` w hurtowym teście Monte Carlo (nadal z `fsync` pliku i atomowym `rename`) |
| Results.swift | `ActiveGameStore.fileURL` | POCHODNA | `URL` | ścieżka | pełna ścieżka do `active-game.json` |
| Results.swift | `ActiveGameStore.backupURL` | POCHODNA | `URL` | ścieżka | pełna ścieżka do `active-game.backup.json` |
| Results.swift | `ActiveGameStore.exists` | POCHODNA | `Bool` | stan | czy istnieje główny plik `active-game.json` |
| Results.swift | `ActiveGameStore.backupExists` | POCHODNA | `Bool` | stan | czy istnieje plik kopii zapasowej `active-game.backup.json` |
| Results.swift | `ActiveGameStore.hasAnySaveFile` | POCHODNA | `Bool` | stan | `exists || backupExists` → obecność dowolnego pliku aktywnego zapisu (głównego lub kopii) |
| Results.swift | `ActiveGameStore.existingCompletedResult(for:in:)` | POCHODNA | `Result?` | finał | sprawdza, czy `resultsFolder` zawiera już zweryfikowany raport roczny `Result` dla podanego `UUID` |
| Results.swift | `ActiveGameStore.loadBackupStrict()` | POCHODNA | `(ActiveGameSave, Game)` | odczyt | odczytuje i ściśle waliduje `active-game.backup.json`, propagując dokładny `ActiveGameLoadError` |
| Results.swift | `ActiveGameStore.extractPrimaryGameIdIfReadable()` | POCHODNA | `UUID?` | generacja | odczytuje `game.id` z częściowo czytelnego pliku głównego, aby nie dopuścić do przywrócenia backupu z innej, porzuconej gry |
| Results.swift | `ActiveGameStore.loadValidBackup(resultsFolder:expectedGameId:)` | POCHODNA | `(ActiveGameSave, Game)?` | odczyt | odczytuje i waliduje `active-game.backup.json` z wykluczeniem lat już ukończonych w `resultsFolder` oraz backupów o innym `UUID` niż `expectedGameId` |
| Results.swift | `ActiveGameStore.load()` | POCHODNA | `(ActiveGameSave, Game)` | odczyt | odczytuje i waliduje `active-game.json` bez modyfikacji pliku |
| Results.swift | `ActiveGameStore.inspect(resultsFolder:)` | POCHODNA | `ActiveGameInspection` | start | klasyfikuje stan dysku przy uruchomieniu: brak obu plików → `.none`; brak głównego przy istniejącym backupie (poprawnym lub uszkodzonym) → nie jest świeżym startem (chyba że backup dotyczy już ukończonego roku w `resultsFolder`, wtedy sprząta backup i zwraca `.alreadyCompleted`); nie ukrywa błędów I/O czyszczenia (`cleanupFailedAfterCompletion`) ani nie proponuje backupu z innej gry |
| Results.swift | `ActiveGameStore.saveWithOutcome(_:at:clearBackup:)` | POCHODNA | `ActiveGameSaveOutcome` | zapis | odrzuca ukończoną/nieroczną grę, weryfikuje plik tymczasowy bajt-po-bajcie, przed punktem commit odwracalnie przenosi istniejący backup (`rename`, co wychwytuje m.in. `UF_IMMUTABLE` przed dotknięciem primary), wykonuje jednoznaczny punkt commit `atomicReplace` (z pełnym rollbackiem przy błędzie przed commit) i sprząta stary backup już po commit bez rzucania fałszywego rollbacku |
| Results.swift | `ActiveGameStore.save(_:at:clearBackup:)` | POCHODNA | `ActiveGameSave` | zapis | skrót nad `saveWithOutcome(_:at:clearBackup:)` zwracający utrwalony `ActiveGameSave` |
| Results.swift | `ActiveGameStore.restoreBackup(resultsFolder:)` | POCHODNA | `(ActiveGameSave, Game)` | odzysk | jawnie przywraca zwalidowaną kopię `active-game.backup.json` jako aktywny zapis, odrzucając odtwarzanie ukończonego roku (`completedGameNotActive`) lub backupu należącego do innej porzuconej gry |
| Results.swift | `ActiveGameStore.clear()` | SYSTEMOWE | `Void` | czyszczenie | usuwa najpierw `active-game.backup.json`, potem `active-game.json` i synchronizuje katalog (propaguje błędy I/O) |
| Results.swift | `ActiveGameSession.StartupState` | SYSTEMOWE | `enum` | start | bramka startowa: `ready`, `resumePrompt(ActiveGameSave)`, `corruptSave(ActiveGameLoadError, hasValidBackup:)` |
| Results.swift | `ActiveGameSession.store` | STAN | `ActiveGameStore` | magazyn | magazyn aktywnego zapisu przypisany do sesji |
| Results.swift | `ActiveGameSession.resultsFolder` | STAN | `URL` | ścieżka | katalog ukończonych raportów rocznych przypisany do sesji |
| Results.swift | `ActiveGameSession.game` | STAN | `Game` | stan | jedyne źródło prawdy aktywnej gry w sesji (zmieniane wyłącznie transakcyjnie po trwałym zapisie) |
| Results.swift | `ActiveGameSession.startupState` | STAN | `ActiveGameSession.StartupState` | bramka | blokuje mutacje do czasu jawnego `resume()`, odzysku kopii lub potwierdzonego `startNewGame(confirmed: true)` |
| Results.swift | `ActiveGameSession.finalResult` | STAN | `Result?` | finał | zweryfikowany i opublikowany raport roczny (po sukcesie zapisu w `resultsFolder`) |
| Results.swift | `ActiveGameSession.finalResultSaved` | STAN | `Bool` | finał | czy raport roczny został atomowo zapisany i zweryfikowany w `resultsFolder` |
| Results.swift | `ActiveGameSession.finalResultSaveError` | STAN | `String?` | błąd | komunikat błędu publikacji raportu rocznego (stan w pamięci i oba pliki aktywnego zapisu pozostają nienaruszone) |
| Results.swift | `ActiveGameSession.pendingFinalGame` | STAN | `Game?` | finał | buforowany stan ukończonej gry przy nieudanej publikacji raportu, używany wyłącznie do ponowienia `retrySaveFinalResult()` bez mutowania `game` |
| Results.swift | `ActiveGameSession.pendingFinalResult` | STAN | `Result?` | finał | buforowany raport roczny przy nieudanej publikacji w `resultsFolder` do deterministycznego ponowienia |
| Results.swift | `ActiveGameSession.activeSaveError` | STAN | `String?` | błąd | komunikat błędu trwałego autozapisu lub czyszczenia po finale (nigdy nie ukrywany; poprzedni stan i pliki pozostają nietknięte) |
| Results.swift | `ActiveGameSession.lastSavedAt` | STAN | `Date?` | czas | czas ostatniego poprawnego autozapisu aktywnej gry |
| Results.swift | `ActiveGameSession.saveCount` | STAN | `Int` | licznik | liczba faktycznie utrwalonych autozapisów w sesji (operacje zablokowane/no-op i odrzucone przez błąd I/O nie zwiększają licznika) |
| Results.swift | `ActiveGameSession.recoveredCompletedResult` | STAN | `Result?` | finał | raport wykryty przy starcie po przerwaniu między zapisem raportu a usunięciem starego zapisu/backupu |
| Results.swift | `ActiveGameSession.isBlockedByStartup` | POCHODNA | `Bool` | blokada | `startupState != .ready` → blokuje akcje gry do czasu decyzji gracza |
| Results.swift | `ActiveGameSession.hasPendingFinalRetry` | POCHODNA | `Bool` | finał | `pendingFinalResult != nil && !finalResultSaved` → dostępna akcja ponowienia nieudanej publikacji raportu rocznego |
| Results.swift | `ActiveGameSession.requiresConfirmationForNewGame` | POCHODNA | `Bool` | ochrona | `true` dopóki istnieje dowolny aktywny/zapasowy lub nieczytelny plik zapisu (a rok nie został ukończony i zapisany) |
| Results.swift | `ActiveGameSession.resume()` | POCHODNA | `Bool` | akcja | wznawia zapisaną grę z `.resumePrompt` bez jakichkolwiek mutacji i dodatkowych losowań |
| Results.swift | `ActiveGameSession.retryLoad(now:)` | POCHODNA | `Bool` | akcja | ponawia walidację plików w stanie `.corruptSave` bez ich nadpisywania; po naprawie I/O sprząta przeterminowany zapis ukończonego roku |
| Results.swift | `ActiveGameSession.restoreBackup()` | POCHODNA | `Bool` | akcja | jawnie przywraca poprawną kopię zapasową ze stanu `.corruptSave` (z ochroną przed odtworzeniem ukończonego roku) |
| Results.swift | `ActiveGameSession.startNewGame(confirmed:newGame:now:)` | POCHODNA | `Bool` | akcja | transakcyjne rozpoczęcie nowej gry wyłącznie przy `confirmed == true` (lub po ukończonym i zapisanym roku): zapisuje nową grę przed zmianą stanu w pamięci i przed usunięciem starego backupu; przy błędzie I/O zwraca `false` z zachowaniem poprzedniego stanu i obu plików |
| Results.swift | `ActiveGameSession.apply(now:_:)` | POCHODNA | `Bool` | bramka | transakcyjna bramka mutacji `Game` na kopii roboczej: zatwierdza zmianę w pamięci dopiero po trwałym zapisie na dysk (lub po zweryfikowanej publikacji raportu finałowego); przy błędzie I/O cofa zmianę w pamięci, zwraca `false` i nie pozwala na kumulowanie niezapisanych zmian |
| Results.swift | `ActiveGameSession.retrySaveFinalResult()` | POCHODNA | `Bool` | akcja | idempotentnie ponawia publikację buforowanego raportu finałowego (zatwierdzając `game` i czyszcząc oba pliki po sukcesie) albo ponawia czyszczenie starych plików po wcześniejszym błędzie I/O |
| Taxi.swift | `Dashboard.session` | STAN | `ActiveGameSession` | UI | stan sesji w UI (udostępnia `g` wyłącznie do odczytu, wymuszając na etapie kompilacji pełny autozapis wszystkich mutacji) |

## Prezentacja UI

Czysto prezentacyjna warstwa interfejsu wydzielona w **v0.36 PREVIEW**, rozszerzona o stylizowaną animację 2D mapy w **v0.37 PREVIEW** oraz o spokojne, lokalne mikroanimacje interfejsu w **v0.38 PREVIEW** (`Presentation.swift` i stan/widok w `Taxi.swift`). Żadna z pozycji tej sekcji **nie jest parametrem ani stanem ekonomicznym**: przełączanie sekcji, zmiana zakładek, otwieranie/zamykanie arkuszy, projekcja klatek mapy 2D ani polityka i obwiednie mikroanimacji nigdy nie mutują `Game`, nie pobierają RNG, nie zmieniają walidacji akcji, nie uruchamiają symulacji i nie wyzwalają zapisu na dysk.

| Plik | Nazwa | Rodzaj | Typ | Jednostka | Wartość, moment i wpływ |
|---|---|---|---|---|---|
| Presentation.swift | `ActiveSheet` | PREZENTACJA | `enum` | arkusz | `finances`, `vehicle`, `carMarket`, `loanRepayment` → identyfikator aktywnego arkusza szczegółów na żądanie |
| Presentation.swift | `FinanceTab` | PREZENTACJA | `enum` | zakładka | `overview`, `months`, `weeks`, `daily`, `ledgers` → aktywna zakładka w arkuszu `Finances & Reports` |
| Presentation.swift | `MainScreenAlert` | PREZENTACJA | `struct` | alert | wyłącznie projekcja odczytowa ostrzeżeń/gotowości na głównym ekranie (`serviceToday`, `servicePending`, `serviceSoon`, `carMarketReady`, `loanPrepayReady`), widoczna również przy zwiniętych szczegółach |
| Presentation.swift | `DashboardPresentation.activeSheet` | PREZENTACJA | `ActiveSheet?` | UI | aktualnie otwarty arkusz szczegółów albo `nil`; zmiana nie mutuje silnika ani zapisu |
| Presentation.swift | `DashboardPresentation.financeTab` | PREZENTACJA | `FinanceTab` | UI | wybrana zakładka raportu w arkuszu `Finances & Reports` (domyślnie `.overview`) |
| Presentation.swift | `DashboardPresentation.showLivingControls` | PREZENTACJA | `Bool` | UI | stan rozwinięcia sekcji `Living` (Housing / Food / Leisure) w panelu `Player` (domyślnie `false`) |
| Presentation.swift | `DashboardPresentation.showRulesPopover` | PREZENTACJA | `Bool` | UI | stan widoczności popovera `Rules & Weather` w stopce |
| Presentation.swift | `DashboardPresentation.selectedUpgradeCar` | PREZENTACJA | `CarModel?` | UI | tymczasowo zaznaczona pozycja w arkuszu `Car market` przed jawnym potwierdzeniem transakcji |
| Presentation.swift | `DashboardPresentation.loanPrepayInput` | PREZENTACJA | `String` | UI | tekst kwoty wpisany w polu arkusza `Loan prepayment` przed jawnym potwierdzeniem |
| Presentation.swift | `DashboardPresentation.showNewGameConfirm` | PREZENTACJA | `Bool` | UI | stan okna jawnego potwierdzenia nadpisania aktywnej rozgrywki przed rozpoczęciem nowej gry |
| Presentation.swift | `DashboardPresentation.rankingLevel` | PREZENTACJA | `Vehicle` | UI | filtr klasy trudności w widoku `Local top 10` po zakończeniu roku |
| Presentation.swift | `DashboardPresentation.rankingBoard` | PREZENTACJA | `ScoreBoard` | UI | filtr tablicy zasad (`0.34–0.38` i historyczne) w widoku `Local top 10` |
| Presentation.swift | `DashboardPresentation.feedback` | PREZENTACJA | `DashboardChangeFeedback` | UI | nietrwały stan krótkich podświetleń zmian gotówki, reputacji i dziennego podsumowania po zatwierdzonej mutacji |
| Presentation.swift | `DashboardProjection.rideEnergyCost(ride:shift:)` | PREZENTACJA | `Double` | pkt | odczytowy szacunek zużycia energii dla pojedynczej oferty kursu z istniejących reguł zmiany (`Shift.fatigue × ride.time / Rules.limit`) |
| Presentation.swift | `DashboardProjection.rideDirectCostGrosz(ride:)` | PREZENTACJA | `Int` | gr | odczytowa suma kosztów bezpośrednich oferty (`ride.fuel + ride.fee`) do wyświetlenia na karcie kursu |
| Presentation.swift | `DashboardProjection.rideNetGrosz(ride:)` | PREZENTACJA | `Int` | gr | odczytowy wynik netto oferty (`ride.fare − ride.fuel − ride.fee`) do podpowiedzi kursu |
| Presentation.swift | `DashboardProjection.mainAlerts(for:)` | PREZENTACJA | `[MainScreenAlert]` | alerty | czysta projekcja bieżących ostrzeżeń serwisowych i gotowości akcji miesiąca z niemutowanego `Game` |
| Presentation.swift | `MapPoint` | PREZENTACJA | `struct` | punkt | czysta para współrzędnych 2D `(x, y)` dla geometrii stylizowanej mapy (bez wpływu na ekonomię) |
| Presentation.swift | `MapSize` | PREZENTACJA | `struct` | rozmiar | rozmiar płótna mapy `(width, height)` przekazywany do czystej projekcji |
| Presentation.swift | `MapRect` | PREZENTACJA | `struct` | obszar | bezpieczny wewnętrzny prostokąt rysowania mapy w granicach panelu |
| Presentation.swift | `MapAnimationMode` | PREZENTACJA | `enum` | tryb | tryb wizualny panelu mapy: `idle` (zaparkowane auto), `animating` (aktywny przejazd po pętli), `reducedMotion` (statyczna scena z żywym licznikiem) |
| Presentation.swift | `MapAnimationClock` | PREZENTACJA | `struct` | zegar | nietrwały zegar prezentacji sprzężony wyłącznie z monotonicznym tokenem `WeekSimulation` (bez timerów ekonomicznych i bez zapisu) |
| Presentation.swift | `MapAnimationClock.activeToken` | PREZENTACJA | `UInt64?` | token | token `WeekSimulation` aktualnej animacji albo `nil` w spoczynku (odrzuca nieaktualne tokeny) |
| Presentation.swift | `MapAnimationClock.startedAtUptime` | PREZENTACJA | `Double?` | s | monotoniczny znacznik `systemUptime` startu bieżącej prezentacji 15 s albo `nil` |
| Presentation.swift | `MapAnimationClock.start(token:now:)` | PREZENTACJA | `Void` | start | rejestruje token i monotoniczny czas startu przy wejściu w `.waiting(token)` |
| Presentation.swift | `MapAnimationClock.stop()` | PREZENTACJA | `Void` | stop | zatrzymuje zegar prezentacji przy `Skip`, zakończeniu odliczania, `cancel`, restarcie, końcu roku i `onDisappear` |
| Presentation.swift | `MapAnimationClock.elapsedSeconds(for:now:durationSeconds:remainingSeconds:)` | PREZENTACJA | `Double` | s | czysto odczytowy czas trwania prezentacji `0…durationSeconds` dla zgodnego tokenu (`0` dla tokenu `nil` lub nieaktualnego) |
| Presentation.swift | `MapCarPose` | PREZENTACJA | `struct` | poza | zrzut wizualny pozycji, orientacji (w przestrzeni pikseli panelu), postępu pętli i akcentu świateł samochodziku |
| Presentation.swift | `MapSceneFrame` | PREZENTACJA | `struct` | klatka | kompletna, deterministyczna klatka sceny mapy (tryb, poprawność rozmiaru, obszar, poza auta, ciepło otoczenia, krótki ślad za autem) — zawsze skończona i w granicach panelu |
| Presentation.swift | `MapBuildingBlock` | PREZENTACJA | `struct` | bryła | statyczny opis pojedynczej małej bryły budynku w układzie znormalizowanym `[0, 1] × [0, 1]` z paletą dachu i ciepłymi oknami |
| Presentation.swift | `MapParkPatch` | PREZENTACJA | `struct` | park | statyczny opis plamy zieleni/parku na stylizowanej mapie 2D |
| Presentation.swift | `MapTreeNode` | PREZENTACJA | `struct` | drzewo | statyczny opis korony drzewa w parkach i wzdłuż alei (bez RNG) |
| Presentation.swift | `MapLampNode` | PREZENTACJA | `struct` | światło | statyczny opis ciepłego akcentu latarni ulicznej wzdłuż pętli i placu |
| Presentation.swift | `MapStreetSegment` | PREZENTACJA | `struct` | ulica | statyczny odcinek bocznej ulicy dzielnicowej dla czytelnej struktury miasta |
| Presentation.swift | `MapCityLayout` | PREZENTACJA | `enum` | mapa 2D | deterministyczna, repo-native geometria fikcyjnego miasteczka 2D (pętla, ulice boczne, kanał, parki, bryły budynków, drzewa, latarnie) |
| Presentation.swift | `MapAnimationProjection.targetFPS` | PREZENTACJA | `Double` | kl./s | `24,0` → ograniczona docelowa częstotliwość odświeżania `TimelineView` dla płynności i wydajności Neo |
| Presentation.swift | `MapAnimationProjection.frameIntervalSeconds` | PREZENTACJA | `Double` | s | `1 / 24` → minimalny odstęp klatek przekazywany do `TimelineView(.animation(minimumInterval:))` |
| Presentation.swift | `MapAnimationProjection.minDrawableDimension` | PREZENTACJA | `Double` | pt | `16,0` → minimalny poprawny wymiar płótna mapy chroniący przed degeneracją przy skrajnie małym rozmiarze |
| Presentation.swift | `MapAnimationProjection.lapsPerSimulation` | PREZENTACJA | `Double` | okr. | `1,0` → jedno spokojne, pełne okrążenie pętli w trakcie 15-sekundowej prezentacji (płynny domknięty cykl) |
| Presentation.swift | `MapAnimationProjection.trailSampleCount` | PREZENTACJA | `Int` | próbki | `14` → liczba próbek subtelnego ciepłego śladu za poruszającym się autem (puste w idle i Reduce Motion) |
| Presentation.swift | `MapAnimationProjection.trailSpanProgress` | PREZENTACJA | `Double` | ułamek | `0,095` → długość kątowo-łukowa subtelnego śladu za autem jako ułamek pętli |
| Presentation.swift | `MapAnimationProjection.sampledLoop` | PREZENTACJA | `[MapPoint]` | pętla | 240 równomiernie rozłożonych po długości łuku punktów domkniętej, gładkiej (C¹) pętli miejskiej |
| Presentation.swift | `MapAnimationProjection.normalizedProgress(elapsedSeconds:durationSeconds:)` | PREZENTACJA | `Double` | ułamek | deterministyczne mapowanie czasu na `0…1` z bezpieczną obsługą `t < 0`, `t > duration`, `duration ≤ 0`, `NaN` i `±Inf` |
| Presentation.swift | `MapAnimationProjection.loopPoint(at:)` | PREZENTACJA | `MapPoint` | punkt | ciągła interpolacja punktu po domkniętej pętli (`loopPoint(0) == loopPoint(1)`) |
| Presentation.swift | `MapAnimationProjection.sanitizeCanvasSize(_:)` | PREZENTACJA | `MapSize` | rozmiar | oczyszczanie rozmiarów skrajnych (ujemnych, zerowych, `NaN`, `±Inf`) do bezpiecznych liczb nieujemnych |
| Presentation.swift | `MapAnimationProjection.projectPoint(_:into:bounds:)` | PREZENTACJA | `MapPoint` | punkt | rzutowanie punktu znormalizowanego do bezpiecznych współrzędnych pikseli panelu bez wyjścia poza granice |
| Presentation.swift | `MapAnimationProjection.project(elapsedSeconds:durationSeconds:remainingSeconds:isSimulating:reduceMotion:canvasSize:)` | PREZENTACJA | `MapSceneFrame` | klatka | główna czysta funkcja projekcji animacji mapy 2D (bez mutacji `Game`, bez RNG, bez zapisu, z pełną obsługą Reduce Motion i skrajnych rozmiarów) |
| Taxi.swift | `AppConfig.reduceMotionOverride` | PREZENTACJA | `Bool` | flaga | opcjonalne wymuszenie Reduce Motion flagą `--reduce-motion` lub `TAXI_REDUCE_MOTION=1` dla powtarzalnej weryfikacji UI (w zwykłym użyciu uzupełnia systemowe `accessibilityReduceMotion`) |
| Taxi.swift | `Dashboard.ui` | PREZENTACJA | `DashboardPresentation` | UI | kontener nietrwałego stanu prezentacji w `Dashboard` (oddzielony od `ActiveGameSession`) |
| Taxi.swift | `Dashboard.mapClock` | PREZENTACJA | `MapAnimationClock` | zegar | nietrwały zegar prezentacji animacji mapy w `Dashboard`, zawsze zerowany przy zakończeniu/anulowaniu/restarcie/zamknięciu |
| Taxi.swift | `Dashboard.reduceMotion` | PREZENTACJA | `Bool` | dostępność | połączenie systemowego `@Environment(\.accessibilityReduceMotion)` z `AppConfig.reduceMotionOverride` wyłączające `TimelineView` i ruch auta |
| Taxi.swift | `StylizedCityMapCanvas` | PREZENTACJA | `View` | mapa 2D | czysto prezentacyjny widok SwiftUI `Canvas` renderujący stylizowaną mapę 2D wyłącznie z `MapSceneFrame` w granicach panelu `Map` |
| Presentation.swift | `UIMotionPolicy` | PREZENTACJA | `struct` | polityka | czysta polityka mikroanimacji UI (`0,15–0,28 s`) wyłączająca ruch i opóźnienia przy Reduce Motion oraz `--test-mode` |
| Presentation.swift | `UIMotionPolicy.pressDurationSeconds` | PREZENTACJA | `Double` | s | `0,15` → czas reakcji na wciśnięcie głównych przycisków i kart ofert (0 przy Reduce Motion / test-mode) |
| Presentation.swift | `UIMotionPolicy.selectionDurationSeconds` | PREZENTACJA | `Double` | s | `0,18` → czas przejścia stanu wyboru w kalendarzu, kartach ofert i selektorach klas/poziomów |
| Presentation.swift | `UIMotionPolicy.disclosureDurationSeconds` | PREZENTACJA | `Double` | s | `0,22` → czas płynnego rozwinięcia/zwinięcia sekcji `Living` oraz obrotu strzałki |
| Presentation.swift | `UIMotionPolicy.stateTransitionDurationSeconds` | PREZENTACJA | `Double` | s | `0,22` → czas lokalnego przejścia faz panelu `Rides` (przed zmianą / aktywna zmiana / Service Day / Day off) |
| Presentation.swift | `UIMotionPolicy.meterDurationSeconds` | PREZENTACJA | `Double` | s | `0,26` → czas łagodnego przejścia wypełnienia pasków energii, zmęczenia i zużycia (liczby zawsze natychmiast prawdziwe) |
| Presentation.swift | `UIMotionPolicy.highlightDurationSeconds` | PREZENTACJA | `Double` | s | `0,28` → czas dyskretnego podkreślenia zmiany gotówki, reputacji i dziennego podsumowania po zatwierdzonej mutacji |
| Presentation.swift | `UIMotionPolicy.pressScaleDown` | PREZENTACJA | `Double` | skala | `0,975` → subtelne wciśnięcie wizualne przycisków bez zmiany obszaru kliknięcia (`1,0` przy Reduce Motion / test-mode) |
| Presentation.swift | `UIMotionPolicy.highlightMaxFillOpacity` | PREZENTACJA | `Double` | krycie | `0,13` → maksymalne dyskretne podświetlenie tła karty gotówki i odznaki reputacji w szczycie obwiedni |
| Presentation.swift | `UIMotionPolicy.highlightMaxStrokeOpacity` | PREZENTACJA | `Double` | krycie | `0,56` → maksymalne krycie obramowania podkreślenia zmiany gotówki i reputacji w szczycie obwiedni |
| Presentation.swift | `UIMotionPolicy.summaryHighlightMaxFillOpacity` | PREZENTACJA | `Double` | krycie | `0,08` → maksymalne dyskretne podświetlenie tła panelu `Daily Summary` po zatwierdzonej aktualizacji |
| Presentation.swift | `UIMotionPolicy.summaryHighlightMaxStrokeOpacity` | PREZENTACJA | `Double` | krycie | `0,36` → maksymalne krycie obramowania panelu `Daily Summary` po zatwierdzonej aktualizacji |
| Presentation.swift | `UIMotionPolicy.pulseEpsilon` | PREZENTACJA | `Double` | próg | `0,001` → próg wyzerowania obwiedni `pulseEnvelope` gwarantujący dokładne `0,0` w stanie spoczynku |
| Presentation.swift | `UIMotionPolicy.allowsMotion` | PREZENTACJA | `Bool` | dostępność | `!reduceMotion && !testMode` → jedyna bramka zezwalająca na mikroanimacje interfejsu |
| Presentation.swift | `UIMotionPolicy.effectivePressScale(isPressed:)` | PREZENTACJA | `Double` | skala | zwraca `0,975` wyłącznie gdy `allowsMotion && isPressed`, inaczej `1,0` |
| Presentation.swift | `UIMotionPolicy.pulseEnvelope(at:)` | PREZENTACJA | `Double` | obwiednia | deterministyczna, beztimerowa obwiednia `abs(sin(π × progress))` w zakresie `0…1` (`0,0` dla każdej liczby całkowitej i `NaN`/`±Inf`, szczyt `1,0` w połowie kroku) |
| Presentation.swift | `UIMotionPolicy.normalizedMeterFraction(for:)` | PREZENTACJA | `Double` | ułamek | bezpieczne rzutowanie wartości `0…100` paska na `0…1` z obsługą `NaN`/`±Inf` i wartości poza zakresem |
| Presentation.swift | `MetricChangeDirection` | PREZENTACJA | `enum` | kierunek | kierunek zmiany metryki dla dyskretnego akcentu: `none`, `positive`, `negative` |
| Presentation.swift | `DashboardActionSnapshot` | PREZENTACJA | `struct` | zrzut | odczytowy zrzut gotówki, reputacji i dziennego podsumowania przed i po zatwierdzonej mutacji sesji (bez mutacji `Game`, bez RNG) |
| Presentation.swift | `DashboardChangeFeedback` | PREZENTACJA | `struct` | stan UI | nietrwały licznik monotonicznych impulsów zmian po zatwierdzonych mutacjach (zero `Task`/timerów, zero impulsów przy klikach zablokowanych i czystym UI) |
| Presentation.swift | `DashboardChangeFeedback.cashPulseCount` | PREZENTACJA | `Int` | token | monotoniczny licznik realnych zatwierdzonych zmian gotówki napędzający lokalny `MetricPulseHighlight` |
| Presentation.swift | `DashboardChangeFeedback.cashDirection` | PREZENTACJA | `MetricChangeDirection` | kierunek | kierunek ostatniej zatwierdzonej zmiany gotówki (`positive` / `negative` / `none`) |
| Presentation.swift | `DashboardChangeFeedback.ratingPulseCount` | PREZENTACJA | `Int` | token | monotoniczny licznik realnych zatwierdzonych zmian reputacji kierowcy |
| Presentation.swift | `DashboardChangeFeedback.ratingDirection` | PREZENTACJA | `MetricChangeDirection` | kierunek | kierunek ostatniej zatwierdzonej zmiany reputacji (`positive` / `negative` / `none`) |
| Presentation.swift | `DashboardChangeFeedback.dailySummaryPulseCount` | PREZENTACJA | `Int` | token | monotoniczny licznik realnych zatwierdzonych aktualizacji `dailySummaries` |
| Presentation.swift | `DashboardChangeFeedback.dailySummaryActive` | PREZENTACJA | `Bool` | flaga | aktywność dyskretnego obramowania aktualizacji `Daily Summary` (zerowana przy nowej grze bez cofania licznika) |
| Presentation.swift | `DashboardChangeFeedback.recordCommittedChange(from:to:allowsMotion:)` | PREZENTACJA | `Void` | aktualizacja | synchronicznie rejestruje realną zmianę gotówki/reputacji/podsumowania wyłącznie gdy `allowsMotion == true` i mutacja została zatwierdzona |
| Presentation.swift | `DashboardChangeFeedback.clearDirections()` | PREZENTACJA | `Void` | reset | zeruje kierunki i flagę podświetlenia przy nowej grze bez generowania fałszywej animacji cofania liczników |
| Presentation.swift | `DashboardProjection.ridesVisualPhase(for:)` | PREZENTACJA | `String` | faza UI | stabilny odczytowy identyfikator fazy panelu `Rides` (`done` / `shift-*` / `service-*` / `ready-*` / `off-*`) dla lokalnego przejścia stanu |
| Taxi.swift | `Dashboard.motionPolicy` | PREZENTACJA | `UIMotionPolicy` | dostępność | bieżąca polityka mikroanimacji w `Dashboard` łącząca `reduceMotion` oraz tryb testowy `0 s` |
| Taxi.swift | `MetricPulseHighlight` | PREZENTACJA | `ViewModifier` | efekt | lokalny beztimerowy modyfikator `Animatable` rysujący nieblokujące (`allowsHitTesting(false)`) podkreślenie zmiany metryki wg `UIMotionPolicy.pulseEnvelope` |
| Taxi.swift | `CalmMeterBar` | PREZENTACJA | `View` | pasek | lekki pasek postępu z lokalnym płynnym wypełnieniem (bez animowania etykiety liczbowej i bez animacji przy Reduce Motion / test-mode) |
| Taxi.swift | `RideOfferAction` | PREZENTACJA | `ButtonStyle` | przycisk | styl kart 3 ofert w `Rides` z subtelną reakcją na wciśnięcie i łagodnym przejściem stanu dostępności bez zmiany obszaru kliknięcia |
| Taxi.swift | `TactilePlainAction` | PREZENTACJA | `ButtonStyle` | przycisk | styl przycisków wyboru (kalendarz, `Living`, wybór startu, gotowe akcje miesiąca) z subtelną reakcją na wciśnięcie bez zmiany obszaru kliknięcia |

## Podsumowanie

Liczba unikalnych pozycji — 633. Liczba kategorii — 20.

Ekonomia — 11, Koszty życia — 21, Czas i kalendarz — 13, Pogoda i prognoza — 16, Losowość i RNG — 6, Gracz i regeneracja — 9, Plan pracy — 15, Kursy i księgowość — 27, Wyniki i zapis — 64, Popyt i dopłata — 13, Rok gry i rozliczenia — 23, Ranking lokalny — 23, Podsumowanie dzienne — 13, Symulacja tygodnia (UI) — 17, Przebieg, zużycie i serwis — 34, Jakość i reputacja — 18, Rynek samochodów — 111, Kredyt i wcześniejsza spłata — 45, Autozapis i wznawianie gry — 68, Prezentacja UI — 86.

PARAMETR — 79, POCHODNA — 208, STAN — 185, SYSTEMOWE — 60, DANE ZEWNĘTRZNE — 1, ROZKŁAD / RNG — 14, PREZENTACJA — 86.
