# Economy Simulator #1 — backlog
Stan: 29.12.2026 — etap **v0.28 PREVIEW** (korekta UX + koszty własności: ubezpieczenie i fikcyjny podatek miesięczny) wdrożony lokalnie do odbioru L0. Pozostałe iteracje pozostają otwarte. Szczegóły kolejnych parametrów wymagają decyzji L0 przed wdrożeniem.

## Najbliższa korekta UX (zrealizowana w v0.28 PREVIEW)
- [x] Zamienić miejscami dolne panele: duży obszar obecnej historii dziennej przeznaczyć na statyczną mapę po lewej na dole, mały obszar obecnej mapy na kompaktowe, czytelnie przewijane podsumowania dzienne, tygodniowe i miesięczne po prawej (bez historii pojedynczych kursów).
- [x] Zachować symetryczny Player / Weekly Calendar, trzy oferty w Rides, model i taryfę auta, 15-sekundową symulację z bezpiecznym Skip, cooldown i tryb testowy 0 s.
- [x] Bez animacji, bez zmiany/kupna/sprzedaży auta, serwisu, reputacji ani autosave.

## v0.27 — zapis/wznawianie (ODŁOŻONE)
- [ ] Powrót do trwającej rozgrywki po zamknięciu aplikacji, w tym w środku zmiany. Zachować stan ekonomii, kalendarza, ofert i RNG; odróżnić zapis aktywnej gry od rankingu ukończonych lat.
- Decyzja L0: pomijamy tę iterację na razie; nie wdrażamy przed kolejnymi elementami modelu.

## v0.28 — ekonomia własności pojazdu i rozwój auta (ETAP 1: koszty własności i podatek WDROŻONY w 0.28 PREVIEW; rozwój auta OTWARTY)
- [x] Rozdzielić koszty eksploatacji od fikcyjnego podatku (12% od dodatniego dochodu miesięcznego po paliwie, prowizji, koszcie auta i ubezpieczeniu, przed kosztami życia; half-up do grosza; raz na koniec każdego z 12 miesięcy bez przenoszenia strat; oddzielna prognoza bieżącego miesiąca bez podwójnego odliczania) i ubezpieczenia własnego samochodu (Easy 200 PLN/mies. = 2400 PLN/rok, Medium 0 PLN osobno — wliczone w najem, Hard 300 PLN/mies. = 3600 PLN/rok; narastanie dzienne 28/35 dni, także bez pracy). Zapis JSON `0.28` i rozdzielone rankingi `0.28` vs archiwalne `0.25–0.26`.
- [ ] Dostępność kupna lub zmiany samochodu zależna od poziomu trudności/formy posiadania. Własny samochód najpierw sprzedać, dopiero potem kupić następny. Dodać możliwość zakupu nowego auta oraz księgowanie sprzedaży i zakupu.
- [ ] Zachować obecne trzy typy auta i trzy taryfy; ustalić kwalifikację pojazdu do taryfy.
- Otwarte (kolejny etap): ceny aut, wartość przy odsprzedaży, zasady wcześniejszej spłaty/zmiany kredytu, możliwości najemcy i moment transakcji. Nie kalibrować zysków na siłę.

## v0.29 — przebieg, zużycie i serwis
- [ ] Zapisywać przebieg konkretnego pojazdu od początku jego użytkowania, aktualizować o faktyczne przejazdy i przenosić licznik między tygodniami/miesiącami.
- [ ] Zużycie zależne od przebiegu, koszty serwisu i moment serwisowania dla trzech typów auta. Zasady zależne od własności/najmu.
- [ ] Rozliczyć czas niedostępności samochodu; później rozważyć awarie i kolizje o realistycznych częstościach.
- Otwarte: początkowy przebieg, stawki, interwały, zużycie i wpływ na cenę sprzedaży.

## v0.30 — jakość i reputacja
- [ ] Ocena kierowcy lub korporacji w skali do 5, powiązana z jakością usług, inwestycjami we flotę/udogodnienia oraz długoterminowym zmęczeniem kierowcy.
- [ ] Im bliżej 5, tym mniejszy wpływ niskiego popytu na obłożenie; dodatnia premia rynkowa za wysoki popyt pozostaje.
- [ ] Długotrwałe zmęczenie ma wpływać na jakość, nie tylko energię i czas pracy; uniknąć dublowania tych samych kar w innych mechanikach.
- Otwarte: startowa ocena, tempo zmian, zależność jakości od zmęczenia i inwestycji, dokładna funkcja popytu i oceny.

## Późniejsze kroki
- [ ] Chillowa animacja 2D mapy i animacje interfejsu niezależne od silnika gospodarki; tryb testowy bez opóźnień.
- [ ] Rozwój floty i korporacji (wynajem + prowizja docelowo ok. 110–120% raty kredytu przy reprezentatywnej liczbie dni pracy).
- [ ] Wieloletnia kariera i inwestycje; wiele sensownych ścieżek rozwoju.

## Zasady odbioru
Jedna mała iteracja na raz. Wcześniejsze wersje zostają nietknięte. Aktualizacja VARIABLES.md wraz z nowymi parametrami i stanem gry. Testy deterministyczne oraz Monte Carlo porównujące scenariusze i wyniki. Nie wymuszać balansu przed rozbudową mechanik. Commit/push tylko po odrębnej akceptacji L0.
