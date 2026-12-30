# Economy Simulator #1 — Taxi 0.33 PREVIEW

Open **Taxi 0.33 PREVIEW.app** on macOS. Play one January–December game year of 52 Monday-to-Sunday weeks (364 days). Each quarter follows a 4/4/5-week calendar. March, June, September and December have 35 days. The other eight months have 28. Energy, fatigue, driver rating, finances, active and career odometers, wear, car ownership history and ride history carry across boundaries. Each week starts with morning shifts on weekdays and a free weekend.

## Plan your week

Select **Morning**, **Evening** or **Day off** for each day. Work anywhere from zero to five shifts. Planned includes completed and active shifts. Worked counts completed shifts only. At the limit, free a day before adding another shift. You can change today before starting, and future days even while driving. Past days and the active shift are locked.

The panel shows actual conditions for today and past days. Future days show a simulated forecast fixed at the start of the game. Forecasts get less reliable later in the week. An incorrect forecast uses another possible weather type weighted by that month's observations. Forecast accuracy is a game design assumption, independent of IMGW measurements. Forecasts have their own random stream and do not affect weather, offers or prices.

## Daily demand, effective occupancy, driver rating and surge

Each new game draws 364 independent integer percentages using a separate random stream. The synthetic ranges are uniform and inclusive. Monday uses 60–100%, Friday and Saturday 85–125%, and all other days 70–110%. The planner reveals the actual percentage today and on past days. Future rows show only the possible range. Hover over the weather to distinguish a forecast from actual conditions.

Both shifts and all offers share one raw daily demand `D` for the day. Raw `D` remains the sole source of surge: above 100%, surge adds `D − 100` percent to the class-adjusted fare (for example, 111% adds 11%). Commission uses the final price.

**Driver rating and effective occupancy (0.30 PREVIEW):** Each annual game tracks a continuous driver rating `R` on a 1–5 scale, starting at **4.2** (the neutral boundary) and capped at **4.8** in this preview (5.0 will require future fleet and amenity investments). Effective occupancy `O` (clamped to `1…100%`) starts from `base = min(100, D)`:
- At `R = 4.2`, `O = base` (neutral, identical to 0.29).
- Above `4.2`, every `+0.1` recovers 10% of the missing occupancy: `O = base + (100 − base) × (R − 4.2)` (for example, at `D = 80%`, `R = 4.7` gives `90%` and `R = 4.8` gives `92%`).
- Below `4.2`, every `−0.1` lowers occupancy by 1 percentage point even on high-demand days: `O = base − 10 × (4.2 − R)` (for example, `D = 120%` and `R = 3.7` gives `95%` occupancy while keeping the `+20%` surge; `D = 80%` and `R = 3.7` gives `75%`).

Effective occupancy modifies ride wait time — not driving share or fares: below 100%, wait equals `roundHalfUp(baseWait × 100 / O)` with a one-minute minimum; at 100%, base wait stays unchanged. No additional RNG draws are used.

Long-term fatigue affects service quality deterministically at the close of a shift: `Q = clamp(4.8 − 1.8 × fatigueBeforeSleep / 100, 1, 4.8)`. After a shift with at least one actually completed ride, rating updates once to `R_next = clamp(0.9 × R + 0.1 × Q, 1, 4.8)`. Rating stays fixed throughout an active shift (editing the plan or opening UI never changes it), shifts with zero completed rides produce no review, and Days off or Service Days do not alter rating directly (they only recover fatigue). Starting a new game resets rating to `4.2`. The 28-day `0.24` control mode omits the reputation mechanic.

The header shows today's actual **Demand** (and any **Surge**) alongside today's **Effective occupancy**, while **Player** shows the compact `Rating x.xx / 5` with its neutral `4.2` threshold and wait-modifier note. Weekly Calendar continues to show only ranges for future days. The completed report records `dailyDemandPercent` in calendar order including days off. Reports through 0.23 omit this field.

## Driving

**Start today's shift** starts the selected shift. Choose one of three **Drive** buttons. Each shows the total minutes including the listed wait, distance and actual fare. A dimmed ride marked “Won’t fit” exceeds the remaining time or energy. Only the chosen ride enters the log. The other two add no income, cost or time.

Each set draws three independent rides from the existing distributions. Identical offers are possible. The set stays fixed until a ride is taken or the shift ends. Editing the plan cannot refresh it. Drawing three pairs of travel and wait times advances the ride generator differently from 0.18. Weather and forecast streams are unchanged.

Command–Return and both simulations take the first feasible ride from the top, even after manual driving. When none fit, the shift closes automatically under the same waiting and recovery rules as **End day**.
**End day** waits until the shift limit or energy depletion, whichever comes first.

**Simulate day** follows today's plan, finishing an active shift or resting on a day off. **Simulate week** uses the same steps through Sunday, including any remaining part of today. In the UI, **Simulate week** (and **Finish week** on rest-only days) displays **Simulating** for 15 seconds with a **Skip** button inside the static **Map** area while **Simulate day** and **Simulate week** stay fixed and disabled below the calendar; a short post-wait cooldown prevents accidental double-clicks from starting a second week. Launch with `--test-mode` or `TAXI_TEST_MODE=1` for zero-wait weekly simulation in automated UI checks. Every day counts, even when the work limit has been reached. The following Monday starts a fresh plan.

The **Daily** summary aggregates actually completed rides per day (rides, ride time, distance, revenue, fuel, corporation fees and taxi net) without listing individual historical rides in the UI. Internal ride records and accounting are unchanged. Taxi net is revenue less fuel and corporation fees. All economic parameters are fictional.

## Vehicle financing, car market, insurance, service and monthly tax

Choose your starting difficulty level in the header before starting work or closing day one. The starting level locks for the year and defines your immutable leaderboard category (`Easy`, `Medium`, `Hard`). New games default to Easy. Starting in **0.33 PREVIEW**, starting difficulty is cleanly separated from both active car model/fare class and active financing/ownership (`Owned`, `Rental`, `Loan`):
- **Easy** starts debt-free (`Owned`) with a Toyota Yaris (Basic 100%) and may upgrade in cash to a higher car class (Toyota Corolla Comfort 105% or Toyota Camry Premium 110%) after atomically selling the owned car. Cash-owned vehicles carry zero financing charge.
- **Medium** starts in `Rental` with a rented Toyota Corolla (Comfort 105%, PLN 70/shift, insurance and service included). On the first day of any game month before starting a shift or closing the day (and when no mandatory Service Day is pending), a renting Medium player may end the rental with zero sale proceeds and buy any new model (**Toyota Yaris** PLN 40,000, **Toyota Corolla** PLN 65,000, or **Toyota Camry** PLN 95,000) outright for cash. Ownership is permanent (no return to rental), starting difficulty **Medium** remains unchanged for rankings, and subsequent higher-class upgrades follow the exact Easy dynamic trade-in rules.
- **Hard** remains on `Loan` with a financed Toyota Camry (Premium 110%, PLN 2,000/month loan); the car market remains locked until future loan-payoff support is added.

Fuel consumption and the 10% corporation fee rate are shared. The center **Rides** panel shows starting difficulty alongside current financing/ownership (`Owned` / `Rental` / `Loan`), active car model and fare class, active car odometer (plus career total after a purchase/upgrade), periodic wear, remaining distance and cost to the next mandatory service, next **Service Day** status, and a compact **Buy car** (while renting) or **Change car** (while owned/loan) button opening the car market dialog.

| Car model | Fare class | Multiplier | Catalog price | Resale (0 km / 30k km / 100k km / 200k+ km) | Owned insurance | Owned service (every 15,000 km) |
|---|---|---:|---:|---:|---:|---:|
| Toyota Yaris | Basic | 100% | PLN 40,000 | PLN 32,000 / 29,600 / 24,000 / 16,000 | PLN 200 / month | PLN 600 / service |
| Toyota Corolla | Comfort | 105% | PLN 65,000 | PLN 52,000 / 48,100 / 39,000 / 26,000 | PLN 250 / month (cash-owned) / PLN 0 (Medium rental) | PLN 900 / service (cash-owned) / PLN 0 (Medium rental) |
| Toyota Camry | Premium | 110% | PLN 95,000 | PLN 76,000 / 70,300 / 57,000 / 38,000 | PLN 300 / month | PLN 1,200 / service |

**Car market, dynamic valuation and Medium buyout rules (0.31–0.33 PREVIEW):**
- **Dynamic resale valuation (0.32–0.33 PREVIEW, fictional simulator parameters):** Any debt-free owned car (`Owned`, i.e., Easy and Medium after purchase) has a resale value that depends continuously on the active car's odometer with no RNG: `catalogPrice × max(40%, 80% − 2 pp × activeCarKm / 10,000 km)`, computed in exact integer arithmetic (odometer in 0.1 km, money in grosz, final half-up rounding to whole grosz without rounding the intermediate percentage). Key checkpoints: `0 km → 80%`, `10,000 km → 78%`, `30,000 km → 74%`, `100,000 km → 60%`, `200,000+ km → 40%` floor (e.g., Yaris: `32,000 / 29,600 / 24,000 / 16,000 PLN`). Purchase prices remain catalog prices. Mandatory Service Days do **not** restore vehicle value because service does not reset `activeCarOdometerTenthsKm`. Depreciation is never booked as a cash outflow or tax-deductible expense.
- **Medium rental buyout (0.33 PREVIEW):** While Medium is in `Rental`, the player may return the rented Corolla with **0.00 PLN** proceeds (no sale, refund, deposit or penalty) and buy a new **Yaris (PLN 40,000)**, **Corolla (PLN 65,000)** or **Camry (PLN 95,000)** at 100% catalog price in cash (Yaris is permitted as the first owned purchase because no owned car is being sold). Affordability is exact to the grosz (`disposable cash >= catalog price`, no debt, no auto-buy). The transaction books a `rentalReturn` (0 PLN) paired atomically with a `purchase` (−catalog price), permanently switches financing to `Owned`, eliminates the PLN 70/shift rental fee from the purchase month onward, activates own-car monthly insurance (PLN 200/250/300) and own-car service fees (PLN 600/900/1,200) according to the chosen model, resets active odometer and service counter to `0.0 km`, and keeps **Medium** as the leaderboard category.
- **Owned-car upgrades:** Once `Owned` (Easy anytime, or Medium after buying a car), upgrades are strictly upward (`Yaris → Corolla`, `Yaris → Camry`, `Corolla → Camry`), with required net cash `target catalog price − current car dynamic resale value` (at 0 km: PLN 33,000 / 63,000 / 43,000; higher as active car mileage grows). No downgrades, no re-buying the same class, no standalone sale, no debt, no return to rental, and no automatic purchases during simulation.
- **Timing & locks:** Allowed only on the **first day of a game month** before starting a shift or closing the day (never mid-month, never mid-shift, never after year end, and never while a mandatory Service Day is pending — buying or selling cannot bypass pending service). Underfunded or blocked attempts fail with zero state mutation.
- **Accounting & continuity:** Every confirmed trade/buyout books two consecutive atomic ledger entries (`rentalReturn` + `purchase` for rental exit, or `sale` + `purchase` for owned trade-in) in one transaction. Capital cash flows stay **outside** the 12% monthly income tax base. Historical months retain their original financing (rental vs owned), model/tariff, charges and taxes. Career odometer, rental/previous car history, rating, energy, fatigue, weather/demand and RNG remain untouched with zero new random draws.
- Owned car valuation (showing current PLN value, % of catalog and active odometer) is displayed separately in Player, the car market dialog and the year summary for any `Owned` vehicle (Easy, and Medium after purchase), and never added to disposable cash or rankings. Rental cars (`0.00 PLN`) and Hard simplified loan cars (`0.00 PLN`) carry zero separate asset valuation.

Apply the active car's class multiplier to the fare after weekday and weather adjustments. Apply any surge last. Round each step half up to whole grosz, then calculate and round the commission from the final price. Class affects all three offers equally in percentage terms. It leaves their order, availability and the automatic choice unchanged. Reports from 0.23 record `vehicleModel` and `tariff` (the final active car in 0.31, alongside `startingVehicleModel` and `startingTariff`). Earlier files retain their original amounts and omit newer fields.

- Easy — own car, no financing charge, plus own-car insurance every game month according to the active car (Yaris PLN 200/mo, cash-owned Corolla PLN 250/mo, cash-owned Camry PLN 300/mo, including months with zero work) and per-service fee according to the active car (PLN 600 / 900 / 1,200).
- Medium — starts renting for PLN 70 per completed shift, including short shifts and shifts without rides. Days off and mandatory Service Days are free (no PLN 70 shift rental on Service Day), and insurance/service cost are included in the rental (PLN 0 separately) while renting. After buying an owned car in cash, per-shift rental drops to PLN 0 from that month onward and the car pays standard own-car insurance (PLN 200/250/300/mo) and service (PLN 600/900/1,200) for the owned model. The monthly estimate reflects the active financing mode.
- Hard — PLN 2,000 loan installment plus PLN 300 own-car insurance every game month, including months without work (PLN 24,000/year loan, PLN 3,600/year insurance), plus PLN 1,200 per mandatory service.

Both loan installments and own-car insurance accrue daily across 28- and 35-day months using cumulative half-up rounding (`GameCalendar.accrual`), with zero summation drift and exactly 12 monthly charges per year (no 13th charge). In 4-week months owned insurance is PLN 50 / 62.50 / 75 per week (Yaris / Corolla / Camry); in 5-week months it is PLN 40 / 50 / 60 per week.

**Odometer, periodic wear and mandatory vehicle service (fictional preview parameters):** Every new car starts at `0.0 km`. The active car odometer (`activeCarOdometerTenthsKm`) and career total odometer (`odometerTenthsKm`, stored in integer tenths of a kilometre) sum only actually completed rides — never unchosen offers, idle waiting, days off or service days. Upgrading a car resets the new car's active odometer and `distanceSinceServiceTenthsKm` to `0` while keeping the career total odometer and previous car history intact; both reset only on a new game. Periodic wear is displayed explicitly as `0…100%` of `distanceSinceService / 15,000 km` and does not yet alter fuel consumption, fares or energy. Every `15,000.0 km` (`150,000` tenths) driven since the previous service triggers a mandatory **Service Day** with no randomness. On the day the threshold is crossed, the driver finishes the active shift with no new restrictions and no service charge yet. The very next calendar day becomes a mandatory **Service Day** (even if originally planned as a Day off): it cannot be bypassed manually, via autopilot, Skip, day/week simulation, schedule edits or selling the car; no rides or energy expenditure occur; energy resets to 100 and fatigue drops by `10 × entertainment relief` (identical to a Day off); and the single service charge (`600 / 900 / 1,200 PLN` for owned Yaris / Corolla / Camry, `0 PLN` for Medium rental) is booked on that Service Day. Living costs, loan installments and own-car insurance accrue normally on Service Day, while Medium rental (`70 PLN`) is not charged because no shift is worked. Players may still plan other days of the week up to 5 actually worked shifts, without automatically adding a sixth shift. Completing a Service Day resets `distanceSinceServiceTenthsKm` to `0` while preserving both active and career odometers. If the threshold is crossed on the final day of the year (Week 52 Sunday, day 363), the game records `servicePending = true` without creating a fictitious day 365 and without booking an unperformed service. These values are fictional preview settings for L0 review, not real-world market data.

**Fictional monthly income tax (12%):** This is a simplified game mechanic, not a Polish tax or legal model. At the end of each of the 12 game months (on the closing Sunday of weeks 4, 8, 13, 17, 21, 26, 30, 34, 39, 43, 47 and 52), the game calculates 12% of the month's positive driver income after fuel, corporation fee, vehicle financing, insurance and vehicle service, and before living costs (`Taxi net − Car − Insurance − Service`). Capital cash flows from selling or buying a car stay **outside** the monthly income tax base. Service costs are deductible in the calendar month in which the Service Day actually occurs. On zero or negative monthly income, tax is 0. Losses do not carry forward across months. Tax is rounded half up to whole grosz once per month — never calculated separately per day or non-closing week — and recorded on the month-closing week so weekly, monthly and annual summaries reconcile exactly. During an open month, **Est. tax** displays a live 12% preview separately from settled **Tax** and is never deducted from disposable balance until month close.

The header compares this month's accrued Car, Insurance and Service charges against plans alongside the live **Est. tax** preview. Car is the financing charge; After car equals Taxi net less Car. Reports from 0.28 add optional `insuranceGrosz` and `taxGrosz` fields; reports from 0.29 add optional `serviceGrosz`, `serviceDays` and `serviceRecords` to weekly, monthly and annual summaries plus `odometerTenthsKm`, `distanceSinceServiceTenthsKm`, `servicePending` and `serviceRecords` on the annual report; reports from 0.30 add optional `finalRating` on the annual report, `endRating` on period summaries and `ratingBefore`, `shiftQuality` and `ratingAfter` on shift traces; reports from 0.31 add optional `startingVehicleModel`, `startingTariff`, `activeCarModel`, `activeCarOdometerTenthsKm`, `ownedCarValueGrosz`, `monthlyCars`, `monthlyFinancing`, `carHistory` and `carTransactions` on the annual report, `carSaleRevenueGrosz`, `carPurchaseExpenseGrosz`, `carModel` and `financing` on period summaries, and `carModel` and `activeCarOdometerTenthsKm` on service records. Earlier files remain readable without backfilling, and 28-day 0.24 control runs retain the legacy result engine without reputation or car market fields.

Future corporation design goal only: rental income plus commission should reach about 110–120% of the installment under representative utilization. Actual totals depend on shifts and fares.

## Living costs

Player shows accrued costs against the full plan and the disposable balance. Each completed day counts once, including days off. An open shift contributes completed fares to taxi net while its daily living costs wait until closing.

Choose housing before starting work or closing the first day of each game month. Your choice carries forward and locks only for that month. Basic costs PLN 1,500 at 75% sleep quality, Standard PLN 2,250 at 87.5%, and Premium PLN 3,000 at 100% (default). For both rent and loan installments, multiply the monthly charge in grosz by elapsed closed days and divide by that month's length. Round the cumulative amount half up. Charge the difference from the previous day, including on days off. The default living budget costs PLN 5,800 or 6,500 per month, totaling PLN 72,400 per year.

Before the first shift or first day off each week, select food and entertainment amounts independently in Player. Choices lock when work starts or Monday closes. Your selections carry over to the next Monday, when you can change them. The projected monthly total assumes the current choices continue. Completed weeks keep their original costs. New games start at Standard for both categories.

| Level | Food per day | Base sleep energy | Entertainment per day | Fatigue relief |
|---|---:|---:|---:|---:|
| Basic | PLN 60 | 40 | PLN 0 | 80% |
| Standard | PLN 80 | 50 | PLN 20 | 100% |
| Premium | PLN 100 | 60 | PLN 40 | 120% |

The selected relief percentage scales the reduction in fatigue after work and on days off. Food changes only the base sleep recovery after work. Both daily charges apply on days off.

Disposable balance equals `Taxi net − Car − Insurance − Service − Tax − Living + Car sale − Car buy`. Negative balances do not affect work or recovery. Weekly and monthly JSON summaries keep `netGrosz` as taxi net and add a `living` object with `closedDays` and integer amounts in grosz. Housing first appeared in 0.21 and `weeklyLifestyles` in 0.20. Results from 0.17 lack the `living` object. Missing fields are never backfilled.

Player (left) and Weekly Calendar (right) share equal width and height in a symmetric layout. Use **Rides** in the center to view the active car/fare, odometer, wear and service status, pick from three manual ride offers, start a shift, end the day, complete a mandatory Service Day without driving, or rest with Command–Return. Rest & next day processes one day off. On Sundays the same button starts the next week or finishes the year. When only rest days remain, Finish week or Finish year processes them in order. Weekly Calendar keeps simulation controls below the schedule. On Saturday with a free weekend, **Simulate week** processes both rest days and advances to Monday. The lower left reserves a large static **Map** placeholder area (with no animations or external map services) displaying the weekly simulation countdown and **Skip** button; the lower right holds compact, scrollable **Daily**, **Months** and **Weeks** summaries (with quick-scroll controls for wide tables and no individual ride log).

## Energy and long-term fatigue

A new game starts with full energy and no long-term fatigue. Both readings stay between 0 and 100. Driving and waiting use energy at a constant rate within a shift, with evenings using more. An offer must fit both the time and energy budgets, including the wait. Only completed rides enter the ledger. The clock counts the minute in which energy runs out, then stops immediately. A ride ending exactly at zero counts. No time, income or cost is added after depletion.

At shift close, before sleep, long-term fatigue increases by one tenth of the energy actually used, plus 0.15 points per energy point spent above 50. This experimental surcharge depends on actual effort, regardless of shift type. Sleep adds housing quality × base sleep energy × (1 − pre-sleep fatigue / 100) once, capped at full energy. The Player estimate uses current fatigue. The actual gain uses fatigue after charging the shift and before overnight relief. Before multiplication by entertainment relief and housing quality, fatigue relief depends on energy just before sleep. It is 5 points at 50 or more, 2.5 at 25 to below 50, and 1.25 below 25. A day off restores full energy and removes 10 fatigue points multiplied by the selected relief factor, independent of housing, with no extra night. Starting a shift adds nothing.

## Weather

The game draws weather in advance from the station weights for each game month. Forecast errors also use the corresponding month's weights. Conditions remain fixed when a player changes the work plan. Ride, weather, forecast and demand draws use independent streams.

Rain and snow can affect fares and driving time. Weather leaves distance and base wait unchanged. The weekday fare is rounded before the daily adjustment, then the fee is calculated from the rounded final fare. Driving time rounds up to whole minutes. These game rules are fictional and do not describe IMGW findings.

### Data and limitations

The offline table in Weather.swift uses Gdańsk-Świbno (354180155, 12155) as a proxy for the Tricity area. These are ten years of observations (2016–2025), not a forecast. Independent samples do not reproduce persistent weather patterns. Dry includes cloudy days without measurable precipitation. Snow represents solid precipitation, not snow cover.

Source: [IMGW-PIB daily SYNOP archive](https://danepubliczne.imgw.pl/data/dane_pomiarowo_obserwacyjne/dane_meteorologiczne/dobowe/synop/), yearly files `{year}/{year}_155_s.zip`, member `s_d_155_{year}.csv`, layout `s_d_format.txt`. The supplied counts cover unique station dates. Use zero-based columns SMDB (13), WSMDB (14), ROOP (15). Status 9 means dry, status 8 excludes the observation. Below 0.1 mm, including traces, classify as dry. At or above that threshold, W means rain and S means snow. Exclude unknown types. Two missing dates in October 2024 are omitted. The resulting 3,651 days comprise 2,113 dry, 1,290 rain and 248 snow days.

[Data reuse terms](https://danepubliczne.imgw.pl/en/regulations)

Źródłem pochodzenia danych jest Instytut Meteorologii i Gospodarki Wodnej – Państwowy Instytut Badawczy

Dane Instytutu Meteorologii i Gospodarki Wodnej – Państwowego Instytutu Badawczego zostały przetworzone

## Reports and local files

The live table shows the current week, month and year to date, separating **Ins.**, **Svc** (service cost), **Svc d** (service days), settled **Tax**, the open-month **Est. tax** preview, **Car sale** proceeds, **Car buy** outlays, **Disposable** cash balance, and closing **Rating**, while **Player** and the year summary display separate **Owned car value** (dynamic mileage valuation with percentage of catalog and active odometer for Easy, `0.00 PLN` for Medium rental / Hard loan) without adding it to cash. Switch between **Daily**, **Months** and **Weeks** in the lower right panel for aggregated daily rides and completed periods. Scroll vertically or horizontally (or use the quick-scroll buttons) for additional rows or columns. Hours in period summaries include waiting; daily ride time sums completed rides' wait and drive minutes. Money and activity accumulate. Energy, fatigue and rating show closing values. Minimum energy uses the lowest reading across the period.

The shifts array records each worked shift in order. Weeks start at 1 and weekdays at 0 (Monday). Each record includes shift type, elapsed minutes, completed rides, energy and fatigue at the start, before sleep and after sleep, the closing reason (limit or exhausted), and from 0.30 the rating before the shift, shift quality (omitted on zero-ride shifts) and rating after the shift. Weekly and monthly summaries include minimum energy, closing fatigue, closing rating, active car model and financing, car sale proceeds, car purchase outlays, service costs, service day counts and service records.

After the 52nd Sunday the app writes one JSON file per game under
`~/Library/Application Support/Economy Simulator 1/Results/` (or `TAXI_RESULTS_DIR` when set for isolated testing).
The report shows the file path and confirms that the saved data matches the result. If verification fails, check the message and retry before leaving the report.

The annual JSON includes 364 days of actual weather, forecasts, demand and schedule (including `"Service"` days), 52 weekly budgets and summaries, 12 housing choices, monthly car and financing histories (`monthlyCars`, `monthlyFinancing`), monthly summaries, shifts (with rating update traces), total and active odometers (`odometerTenthsKm`, `activeCarOdometerTenthsKm`, `distanceSinceServiceTenthsKm`), `servicePending`, `serviceRecords` (tagged with car model and active car odometer), `finalRating`, `startingVehicleModel`, `startingTariff`, `activeCarModel`, `activeFinancing` (from `0.33`), `ownedCarValueGrosz`, `carHistory` (recording rental return separately from owned-car sale), atomic `carTransactions`, the annual summary, completion date and game UUID. The season starts at month number 1. The compatibility fields `month` and `housing` describe December. Money is in grosz, distance in tenths of a kilometre and time in minutes. In-progress games are not saved.

## Local top 10

Finish the last Sunday to save and verify your result as version **0.33**. Because 0.33 introduces the Medium rental-to-ownership transition, the local leaderboard keeps **0.33**, **0.32**, **0.31**, **0.30**, **0.29**, **0.28** and **0.25–0.26** years on separate boards without mixing them, while preserving and reading all historical files cleanly (including validating historical **0.32** files under dynamic valuation with fixed financing and **0.31** files under fixed 80% resale). Choose the rules board (`0.33`, `0.32`, `0.31`, `0.30`, `0.29`, `0.28` or `0.25–0.26`) and starting level (`Easy`, `Medium`, or `Hard`) to view the ten highest annual disposable cash balances after all flows in that class, including negative scores (owned car valuation is shown separately in the summary and does not alter cash rankings; Medium runs remain in the **Medium** leaderboard even after buying a car). Entries show the local completion date. A UUID counts once and breaks ties in ascending order. Older 28-day reports remain readable and are excluded. New game starts a fresh January.

## Build and test

Use the macOS Command Line Tools from the project directory.

~~~sh
sh build.sh
open "Taxi 0.33 PREVIEW.app"
swiftc -O -module-cache-path .cache Weather.swift Model.swift Results.swift Tests.swift -o .tests && ./.tests
~~~

Tests use temporary files inside the project. The build leaves earlier app bundles in place.
