# Symulator taksówkarza 0.1 PREVIEW

Otwórz Taxi PREVIEW.app. Wybierz 5 zmian w ciągu 7 dni. Możesz pominąć do 2 dni. Po piątej zmianie zobaczysz wynik i przycisk nowej gry. Zamknięcie aplikacji usuwa postęp.

Jeden klik realizuje pokazany kurs wraz z oczekiwaniem. Rano (7–15) jazda trwa 10–23 min, oczekiwanie 2–6 min, średnia prędkość 26 km/h. Wieczorem (16–24) odpowiednio 24–44 min, 4–10 min i 35 km/h. Jeśli następny kurs się nie mieści, zakończ zmianę. Zawsze możesz zakończyć wcześniej. Pozostałe minuty do 8 godzin liczą się jako oczekiwanie bez kosztów.

Energia spada liniowo o 42 lub 65 punktów na zmianę, również przy oczekiwaniu. Od drugiej zmiany wraca 48 punktów na jej początku, dzień wolny daje dodatkowe 80. Zakres 0–100. Energia służy do obserwacji i nie wpływa na kursy.

Dystans zaokrąglamy do 0,1 km. Przychód to 7 zł + 2,60 zł/km. Paliwo naliczamy automatycznie po kursie (8 l/100 km przy 6,50 zł/l). Obie kwoty zaokrąglamy do groszy za kurs. Zysk netto to przychód minus paliwo. Wszystkie wartości są fikcyjne.

Parametry są na początku Model.swift w Shift i Rules. Po zmianie wartości zaktualizuj również opisy w Taxi.swift i oczekiwania testów. Budowanie w katalogu gry przez sh build.sh. Testy przez swiftc -module-cache-path .cache Model.swift Tests.swift -o .tests && ./.tests
