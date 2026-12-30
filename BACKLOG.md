# Economy Simulator #1 — backlog
Stan: 30.12.2026 — etap **v0.33 PREVIEW** (przejście Medium z najmu na własne auto za gotówkę) wdrożony lokalnie do odbioru L0. Kolejny etap (**v0.34**: spłata/zmiana kredytu Hard) rozpocznie się dopiero po akceptacji L0. Pozostałe iteracje pozostają otwarte. Szczegóły kolejnych parametrów wymagają decyzji L0 przed wdrożeniem.

## Najbliższa korekta UX (zrealizowana w v0.28 PREVIEW)
- [x] Zamienić miejscami dolne panele: duży obszar obecnej historii dziennej przeznaczyć na statyczną mapę po lewej na dole, mały obszar obecnej mapy na kompaktowe, czytelnie przewijane podsumowania dzienne, tygodniowe i miesięczne po prawej (bez historii pojedynczych kursów).
- [x] Zachować symetryczny Player / Weekly Calendar, trzy oferty w Rides, model i taryfę auta, 15-sekundową symulację z bezpiecznym Skip, cooldown i tryb testowy 0 s.
- [x] Bez animacji, bez zmiany/kupna/sprzedaży auta, reputacji ani autosave.

## v0.27 — zapis/wznawianie (ODŁOŻONE)
- [ ] Powrót do trwającej rozgrywki po zamknięciu aplikacji, w tym w środku zmiany. Zachować stan ekonomii, kalendarza, ofert i RNG; odróżnić zapis aktywnej gry od rankingu ukończonych lat.
- Decyzja L0: pomijamy tę iterację na razie; nie wdrażamy przed kolejnymi elementami modelu.

## v0.28 — ekonomia własności pojazdu i rozwój auta (ETAP 1: 0.28; ETAP 2: rynek gotówkowy 0.31; ETAP 3: dynamiczna wycena 0.32; ETAP 4: przejście Medium z najmu na własność WDROŻONY w 0.33 PREVIEW; spłata kredytu Hard 0.34 OTWARTY po L0)
- [x] Rozdzielić koszty eksploatacji od fikcyjnego podatku (12% od dodatniego dochodu miesięcznego po paliwie, prowizji, koszcie auta i ubezpieczeniu, przed kosztami życia; half-up do grosza; raz na koniec każdego z 12 miesięcy bez przenoszenia strat; oddzielna prognoza bieżącego miesiąca bez podwójnego odliczania) i ubezpieczenia własnego samochodu (Easy 200 PLN/mies. = 2400 PLN/rok, Medium 0 PLN osobno — wliczone w najem, Hard 300 PLN/mies. = 3600 PLN/rok; narastanie dzienne 28/35 dni, także bez pracy). Zapis JSON `0.28` i rozdzielone rankingi `0.28` vs archiwalne `0.25–0.26`.
- [x] Rozdzielić startowy poziom trudności/finansowanie (niezmienny dla rankingu) od aktywnego modelu i taryfy auta; uruchomić gotówkowy rynek aut w **v0.31 PREVIEW** dla Easy (Yaris→Corolla/Camry, Corolla→Camry na 1. dniu miesiąca przed startem zmiany/zamknięciem dnia, nie przy `servicePending`, atomowy zapis sprzedaży i zakupu katalogowego, bez długu, przepływy kapitałowe poza podstawą 12% podatku, reset przebiegu aktywnego auta przy zachowaniu łącznego przebiegu kariery i pełnej historii poprzednich aut; ubezpieczenie 250 PLN/mies. i serwis 900 PLN dla gotówkowej Corolli). Medium (najem) i Hard (rata kredytu) zablokowane do kolejnych etapów.
- [x] **v0.32 PREVIEW** — dynamiczna wycena odsprzedaży własnego auta Easy zależna w sposób ciągły od przebiegu aktywnego auta (`cena katalogowa × max(40%, 80% − 2 pp × przebieg / 10 000 km)`, dokładna arytmetyka całkowita z finalnym half-up do grosza, bez RNG; serwis nie przywraca wartości; brak amortyzacji w kosztach/podatku; osobna wycena aktywów poza rankingiem gotówkowym). Zapis JSON `0.32` i rozdzielone rankingi `0.32` / `0.31` (stare 0.31 nadal walidowane według 80%) / `0.30` / `0.29` / `0.28` / `0.25–0.26`.
- [x] **v0.33 PREVIEW** — rozdzielenie niezmiennego startowego poziomu trudności (`Vehicle`) od aktualnej formy finansowania/posiadania (`VehicleFinancing`: `Owned`, `Rental`, `Loan`) oraz możliwość przejścia w Medium z najmu na własne auto za 100% ceny katalogowej (Yaris 40k / Corolla 65k / Camry 95k PLN) na 1. dniu miesiąca przed startem zmiany/zamknięciem dnia (bez `servicePending`), bez fikcyjnej sprzedaży najmu (`rentalReturn` z zerowym przepływem), z trwałym przejściem na własność (0 PLN najmu, właściwe ubezpieczenie, serwis, taryfa i dynamiczna wycena 0.32 od momentu zakupu, zachowanie rankingu Medium i dalsze przesiadki wg reguł Easy). Zapis JSON `0.33` i rozdzielone rankingi `0.33` / `0.32` / `0.31` / `0.30` / `0.29` / `0.28` / `0.25–0.26`.
- [ ] **v0.34 (dopiero po odbiorze L0)** — zasady wcześniejszej spłaty lub zmiany kredytu w Hard (po odrębnej akceptacji zakresu i parametrów przez L0). Nie kalibrować zysków na siłę.

## v0.29 — przebieg, zużycie i serwis (WDROŻONY w 0.29 PREVIEW do odbioru L0; awarie/wycena OTWARTY)
- [x] Zapisywać przebieg pojazdu od 0 km (aktualny model jednego nowego auta) w całkowitych dziesiątych km z faktycznie wykonanych kursów, przenosić licznik między dniami/tygodniami/miesiącami i resetować tylko na nową grę.
- [x] Zużycie okresowe 0…100% od dystansu od ostatniego serwisu / 15 000 km (jawne w UI, jeszcze bez zmiany paliwa/taryf/energii) oraz fikcyjne koszty serwisu (Easy Yaris 600 PLN, Medium Corolla 0 PLN osobno — w cenie najmu, Hard Camry 1200 PLN) jako koszt działalności obniżający podstawę 12% podatku miesięcznego.
- [x] Obowiązkowy dzień serwisu następnego dnia kalendarzowego po przekroczeniu progu 15 000 km (brak przejazdów, brak zużycia energii, odpoczynek jak dzień wolny, brak 70 PLN najmu Medium, nadal max 5 przepracowanych zmian w tygodniu, bez dnia 365 przy przekroczeniu w ostatnim dniu roku — status `servicePending`). Zapis JSON `0.29` i rozdzielone rankingi `0.29` vs `0.28` vs `0.25–0.26`.
- [ ] Później rozważyć awarie losowe i kolizje o realistycznych częstościach, wpływ przebiegu/zużycia na spalanie lub wycenę przy odsprzedaży oraz przebieg startowy używanych aut.
- Otwarte: ewentualna korekta fikcyjnych stawek/interwału po odbiorze L0, wpływ zużycia na ekonomikę i cenę sprzedaży.

## v0.30 — jakość i reputacja (ETAP 1: ocena kierowcy i obłożenie WDROŻONY w 0.30 PREVIEW do odbioru L0; inwestycje/opinie OTWARTY)
- [x] Ciągła ocena kierowcy 1–5 (start i próg neutralny 4.2, maksimum osiągalne 4.8 na tym etapie — 5.0 zarezerwowane pod przyszłe inwestycje we flotę/udogodnienia), reset do 4.2 na nową grę, bez dodatkowego RNG.
- [x] Deterministyczna jakość zmiany zależna od istniejącego długotrwałego zmęczenia przed snem (`Q = clamp(4.8 − 1.8 × fatigueBeforeSleep/100, 1, 4.8)`), stopniowa aktualizacja raz po zamknięciu zmiany z co najmniej jednym wykonanym kursem (`R_next = clamp(0.9 × R + 0.1 × Q, 1, 4.8)`), brak bezpośredniej zmiany w dni wolne, serwisowe i zmiany bez kursów, stała ocena w trakcie bieżącej zmiany.
- [x] Efektywne obłożenie od bazy `min(100, D)`: powyżej 4.2 odzyskuje 10% brakującego obłożenia na każde +0.1 oceny, poniżej 4.2 obniża obłożenie o 1 pp na każde −0.1 także w dniach wysokiego popytu (surowy popyt pozostaje jedynym źródłem surge); modyfikuje wyłącznie czas oczekiwania (`roundHalfUp(baseWait × 100 / O)`), bez zmian taryf, kosztów, energii, regeneracji, podatku i serwisu. Zapis JSON `0.30` ze śladem aktualizacji, rozdzielone rankingi `0.30` vs `0.29` vs `0.28` vs `0.25–0.26`, kontrola 28-dniowa `0.24` bez reputacji.
- [ ] Przyszłe etapy: inwestycje we flotę/udogodnienia odblokowujące zakres 4.8–5.0, ewentualny wpływ marki/taryfy oraz zdarzeń/opinii po odbiorze L0.
- Otwarte: ewentualna korekta parametrów roboczych po odbiorze L0 na podstawie paired Monte Carlo.

## Późniejsze kroki
- [ ] Chillowa animacja 2D mapy i animacje interfejsu niezależne od silnika gospodarki; tryb testowy bez opóźnień.
- [ ] Rozwój floty i korporacji (wynajem + prowizja docelowo ok. 110–120% raty kredytu przy reprezentatywnej liczbie dni pracy).
- [ ] Wieloletnia kariera i inwestycje; wiele sensownych ścieżek rozwoju.

## Zasady odbioru
Jedna mała iteracja na raz. Wcześniejsze wersje zostają nietknięte. Aktualizacja VARIABLES.md wraz z nowymi parametrami i stanem gry. Testy deterministyczne oraz Monte Carlo porównujące scenariusze i wyniki. Nie wymuszać balansu przed rozbudową mechanik. Commit/push tylko po odrębnej akceptacji L0.
