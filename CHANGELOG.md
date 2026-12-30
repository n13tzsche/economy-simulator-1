# Changelog

## 0.38 PREVIEW — Calm, refined UI micro-animations

- Add subtle, cohesive local micro-animations (`0.15–0.28 s`) across the existing dashboard without redesigning the layout, adding panels, or changing mechanics: tactile press feedback on primary actions, ride offer cards, calendar slots, and tier pills (preserving full hit-test areas and accessibility), smooth **Living** expand/collapse with chevron rotation, calm local transitions for **Rides** phase/offer availability and **Weekly Calendar** selection, smooth **Energy** / **Long-term fatigue** meter fill glides (`CalmMeterBar`), and brief, discreet border/tint highlights on **Cash**, **Rating**, and **Daily Summary** strictly after real committed state mutations.
- Keep every numeric readout, warning, Service Day notice, button state, and status text immediately truthful with zero numeric interpolation, zero idle continuous animations, zero input blocking or click delays, zero global `withAnimation`, and zero new `Task`s or timers (driven purely by local SwiftUI value animations and a deterministic, timer-free `Animatable` envelope `UIMotionPolicy.pulseEnvelope`).
- Disable all extra micro-animation motion and durations automatically under macOS **Reduce Motion** (`--reduce-motion` / `TAXI_REDUCE_MOTION=1`) and zero-wait **test mode** (`--test-mode` / `TAXI_TEST_MODE=1`), while keeping the `0.37` stylized 2D **Map**, 15-second **Simulate week**, **Skip**, cancellation, cooldown, and 0-second test mode completely unchanged.
- Preserve 100% economic, balance, RNG, and persistence parity with `0.37` (`Model.swift` and `Weather.swift` untouched), seamless active-save compatibility across `0.35`, `0.36`, `0.37`, and `0.38` (`schemaVersion = 1`), the shared `0.34–0.38` current leaderboard alongside untouched historical boards, and an atomically staged signed `Taxi 0.38 PREVIEW.app` bundle (`local.tomasz.taxi.preview.v038`).

## 0.37 PREVIEW — Chill stylized 2D map animation

- Replace the empty schematic placeholder inside the lower-left Map panel with a custom, repo-native stylized 2D city map rendered with SwiftUI `Canvas` and `Path` (readable streets, small building blocks, parks and greenery, coastal canal, calm dusk-meadow palette with warmer light accents, and a little taxi car following a fictional closed loop) without external map/GPS services, network calls, audio, or third-party dependencies.
- Keep an attractive static idle city view with the taxi parked and no background animation timer running when not simulating, while showing a crisp, unobtrusive countdown and Skip control inside the Map panel during weekly simulation without covering Rides, Weekly Calendar, or main-screen warnings.
- Drive the map animation strictly as a pure deterministic projection of presentation time bound to `WeekSimulation`'s monotonic token via a framerate-capped `TimelineView` active only inside the visible simulating Map panel; handle macOS Reduce Motion (static scene with live countdown), dynamic window resizing, window close, Skip, cancellation, restart, cooldown, year end, and zero-wait test mode cleanly.
- Guarantee complete isolation from the economic engine: animation ticks never mutate game state, never draw RNG, never trigger autosaves, and never invoke week simulation on their own, keeping `Model.swift`, `Weather.swift`, rules, balance, dashboard layout, and actions unchanged.
- Preserve seamless active-save compatibility across `0.35`, `0.36`, and `0.37` without schema migration, share the current economic leaderboard across `0.34–0.37` alongside untouched historical boards and reports, and package in a separate signed `0.37 PREVIEW` app bundle built atomically in a staging directory after compilation (so macOS LaunchServices/Spotlight never indexes a half-built bundle missing its executable) while leaving earlier bundles untouched.

## 0.36 PREVIEW — UX simplification with full economic parity

- Simplify the primary dashboard so cash, energy, long-term fatigue, driver rating, calendar day/week, live weather and demand, the compact Weekly Calendar, and the three ride offers (including duration, distance, wait time, fare, direct operating cost, and energy impact) are immediately legible at a glance, including when resized to compact macOS window sizes.
- Preserve the symmetric Player and Weekly Calendar layout, prominent central shift/ride/rest/service actions, less prominent Simulate day and Simulate week shortcuts, the large static Map placeholder without animations, and compact daily ride aggregates instead of an individual ride log.
- Move detailed financial breakdowns (operating totals, taxes, living costs, weekly/monthly/annual period tables, and car/loan transaction ledgers) and detailed vehicle state (financing terms, odometer, periodic wear, service schedule and history, loan balance, dynamic valuation, vehicle history, and active lock reasons) into clean on-demand sheets and a collapsible Living & Sleep section without removing any data, reports, or controls and without duplicating forms.
- Keep a compact active car and tariff summary plus critical main-screen warnings, mandatory Service Day states, pending service notices, and unlocked month-start action readiness indicators visible even while detail panels remain collapsed, without changing any action validation rules.
- Decouple pure presentation state and read-only projections from the economic engine and persistence layer so expanding sections, switching report tabs, or opening and closing sheets never mutates game state, never consumes RNG draws, and never triggers disk writes, while keeping all actual game mutations routed through the transactional active-game session.
- Preserve full economic, balance, tax, recovery, difficulty, RNG, weekly simulation wait, Skip, cooldown, test mode, error-handling, recovery, and exactly-once finale parity with the previous release; load existing active saves from `0.35` seamlessly without resetting or losing mid-shift state, offers, or RNG, share the `0.34–0.36` current leaderboard alongside untouched historical boards and reports, and package in a separate signed `0.36 PREVIEW` app bundle.

## 0.35 PREVIEW — Durable atomic active-game autosave and resume

- Deliver deferred save/resume support with durable, atomic autosave of one active game after every actual state mutation (starting a new game, selecting starting level/vehicle, monthly housing, weekly lifestyle, weekly work plan, starting a shift, choosing a ride and recording its outcome, ending a shift or day/week/month, day/week simulations, completing mandatory service, buying/upgrading a vehicle, and voluntary loan prepayment), while skipping redundant writes on blocked or no-op actions.
- Resume directly at the exact point of interruption — including mid-shift — preserving full economic state, active car and financing mode, vehicle/loan/service/period histories, calendar position, energy, shift start energy, long-term fatigue, driver rating, weather, forecast, daily demand, current ride offers, exact RNG state, future draw sequence, and all player choices without repeating any ride/settlement or consuming extra random draws.
- Keep the weekly simulation presentation wait decoupled from engine state so interrupting during the wait or using Skip never duplicates rides, settlements, or random draws and never leaves a stuck simulation state after restart.
- Store the active game save in its own dedicated directory separate from completed annual reports and local leaderboards, using a versioned schema validated strictly before loading; treat missing primary saves alongside any remaining backup (valid or corrupt) as a recovery state rather than a fresh start, and commit active mutations and New Game strictly transactionally only after durable disk writes succeed so I/O failures preserve previous state and both valid files without hiding errors or accumulating unsaved changes.
- Add minimal Resume / New Game controls with explicit overwrite confirmation before replacing an existing active game, and guarantee exactly-once ranking persistence at year completion (rolling back cleanly if report publication fails, removing backup/primary only after verified publication, detecting and cleaning stale primary or backup files after interruption without ever resurrecting a completed year, and surfacing any cleanup I/O error).
- Preserve full economic, difficulty, and validation parity with the previous release on a shared current leaderboard board alongside untouched historical boards and earlier app bundles, packaged in a separate `0.35 PREVIEW` app bundle with isolated environment overrides for automated testing.

## 0.34 PREVIEW — Vehicle loan principal tracking and voluntary early repayment

- Unify post-start gameplay rules across all difficulty levels so that starting difficulty determines only the initial vehicle, initial financing mode, and immutable leaderboard category, while all subsequent mechanics depend exclusively on active financing, active vehicle model, and loan balance.
- Track actual remaining loan principal starting from the financed vehicle's catalog price under an explicitly simplified zero-interest model parameter reserved for future extension, keeping exact parity with regular monthly installment accrual and the monthly income tax base (including when cash is negative, with no new penalties or bankruptcy), capping the final regular installment at the remaining principal balance, and keeping principal and remaining balance non-negative at all times.
- Add voluntary loan principal prepayment on the first day of a game month before starting a shift or closing the day (blocked when a mandatory Service Day is pending or active, mid-shift, mid-month, when cash is non-positive, or after year end) with exact grosz-level validation rejecting invalid amounts without state mutation, recorded in a dedicated loan transaction ledger outside the monthly income tax base and without double deduction.
- Transition active financing permanently to `Owned` upon full loan payoff (whether through voluntary prepayment or the final regular installment), stopping installments from payoff onward without any fictitious sale or purchase, preserving active and career odometers, service history, fuel, tariff, driver rating, RNG, and immutable starting leaderboard category, and applying identical owned-vehicle market rules after payoff (with no new loans or refinancing added in this release).
- Compute and display separate net vehicle value (dynamic mileage-based market valuation minus remaining loan balance, which may be negative while debt exceeds resale value) alongside remaining loan balance and active financing in the dashboard, loan prepayment dialog, period summaries, and year-end report while keeping both vehicle value and loan debt outside disposable cash and leaderboard rankings.
- Save annual reports as version `0.34` with full loan principal and prepayment history validated by a reproducible chronological ledger replay rejecting manipulated balances, installments, prepayments, financing states, chronology, negative values, or leaderboard category switches; keep a dedicated `0.34` Local top 10 board separate from `0.33` and earlier historical boards while maintaining full backward compatibility and leaving earlier app bundles and the short control mode unchanged.

## 0.33 PREVIEW — Medium transition from rental to vehicle ownership

- Separate the immutable starting difficulty level (which sets starting vehicle, starting financing, and leaderboard classification) from the active vehicle financing and ownership state (`Owned`, `Rental`, `Loan`), allowing Medium players to transition permanently from a rented vehicle to cash-owned ownership without altering existing game balance, Easy behavior, or Hard behavior.
- Allow Medium players currently renting a vehicle to end their rental on the first day of a game month before starting a shift or closing the day (never mid-shift, never while a mandatory Service Day is pending, never automatically during simulation) and purchase any new vehicle class outright for full catalog price in cash with exact integer affordability validation and no debt, deposit, cancellation fee, or fictitious sale proceeds for the returned rental car.
- Record rental termination using distinct rental-return semantics paired atomically with the cash purchase (allowing even the entry class as a first owned purchase since no owned car is being sold), prevent double execution and reversion back to rental, and route all subsequent higher-class upgrades through the existing cash trade-in and dynamic mileage-based resale valuation rules.
- Stop per-shift rental charges from the month of purchase onward and apply own-car insurance, own-car service charges, model-specific fare class, and separate dynamic owned-car valuation from that point forward while keeping capital flows outside the monthly income tax base, keeping vehicle asset value outside cash and leaderboard rankings, resetting only the new vehicle's active odometer and service counter, and preserving career odometer, rental history, historical charges, driver rating, energy, fatigue, weather/demand, and RNG.
- Update the dashboard header, Rides controls, Player asset summary, year-end summary, and car market dialog to distinguish starting difficulty from current ownership/rental status clearly across supported window sizes (showing full catalog price, no trade-in, available cash, and shortfall while renting, and the standard trade-in upgrade market after purchase), packaged in a separate `0.33 PREVIEW` app bundle without modifying earlier bundles.
- Save annual reports as version `0.33` with variable active financing replay in the validator and a dedicated `0.33` Local top 10 leaderboard separated from `0.32`, `0.31`, `0.30`, `0.29`, `0.28`, and legacy boards, keeping Medium players on the Medium leaderboard after purchase while preserving full backward compatibility with historical reports and keeping the short `0.24` control mode unchanged.

## 0.32 PREVIEW — Dynamic vehicle valuation

- Replace the fixed resale percentage for owned debt-free vehicles with continuous mileage-based valuation tied to the active car's odometer down to a residual floor, computed deterministically with exact integer arithmetic and final half-up rounding to whole grosz without rounding intermediate percentages and without adding RNG.
- Use the single dynamic valuation rule consistently across live asset display (Player, upgrade dialog, and year-end summary), trade-in proceeds, required net cash, upgrade eligibility checks, atomic transaction ledgers, vehicle history, and report validation, while keeping purchase prices at catalog levels and rejecting underfunded upgrades with zero state mutation.
- Keep mandatory service from restoring vehicle value because service does not reset the active car odometer; upgrading still resets the new vehicle's active odometer while preserving career odometer and historical sale prices, keeps depreciation out of cash expenses and income tax bases, leaves rented and financed vehicles at zero separate asset valuation, and preserves all other gameplay, timing, lock, tariff, recurring cost, rating, energy, weather/demand, and RNG rules unchanged.
- Remove misleading fixed-percentage labels from the UI and display the active vehicle's live valuation alongside its current odometer and share of catalog price across all difficulty levels and supported window sizes, packaged in a separate `0.32 PREVIEW` app bundle without modifying earlier bundles.
- Save annual reports as version `0.32` with strict validation of mileage-based resale proceeds and closing asset values on a dedicated leaderboard separated from `0.31` (still validated under its original fixed-percentage rule), `0.30`, `0.29`, `0.28`, and legacy boards, while keeping historical reports readable and the short `0.24` control mode unchanged.

## 0.31 PREVIEW — Car market and cash trade-in upgrades

- Separate starting difficulty and financing mode (immutable for leaderboard classification) from the active car model and fare class: Easy starts debt-free with an owned entry car and can upgrade in cash after selling the current car; Medium remains a rental-only path with no ownership and no trading; Hard remains on the existing loan path with the market locked until future loan-payoff support.
- Restrict car market trades to strictly higher car classes on the first day of a game month before starting a shift or closing the day, never mid-shift, never after year end, and never while a mandatory Service Day is pending (selling cannot bypass pending service). Record every confirmed trade as two consecutive atomic ledger entries (sale of the active car followed by purchase of the target car) with no standalone sale, no downgrade, no re-buying the same class, no debt, no cash generation, and no automatic purchases during simulation.
- Keep capital cash flows outside the monthly income tax base while reconciling disposable cash balance across sale proceeds, purchase outlays, and period costs; display sale proceeds, purchase expenses, post-trade cash balance, and separate owned-car simple resale valuation without adding vehicle value to cash and without treating rented cars as player assets or simplified loans as settled equity.
- Reset the newly acquired car's active odometer and service counter on upgrade while preserving total career odometer across all completed rides, previous car history (mileage, services, tariff, and trade ledger), historical weekly/monthly tariffs and recurring charges, driver rating, energy, fatigue, weather/demand, and RNG without adding any new random draws.
- Replace the placeholder button in Rides with a compact **Change car** button opening an upgrade dialog with catalog price, trade-in sale proceeds, required net cash, current cash, active block reasons, and explicit confirmation/cancellation; keep the compact layout, test mode, and earlier bundles intact while packaging a separate `0.31 PREVIEW` app bundle.
- Save annual reports as version `0.31` with strict validation of atomic car transaction ledgers, active and total odometers, car and financing histories, and separate `0.31` / `0.30` / `0.29` / `0.28` / legacy leaderboards, while preserving readable historical reports and leaving the 28-day `0.24` control mode unchanged.

## 0.30 PREVIEW — Driver rating and effective occupancy

- Add continuous driver rating on a 1–5 scale starting at a neutral threshold, with an achievable cap below the top of the scale reserved for future fleet and amenity investments, and reset to the neutral baseline on a new game.
- Link service quality deterministically to long-term pre-sleep fatigue without adding any new RNG: rating stays fixed for the entire active shift and updates gradually once at shift close only when at least one ride was actually completed; zero-ride shifts produce no review, and days off or mandatory Service Days only recover fatigue without altering rating directly.
- Derive effective occupancy from raw daily demand and driver rating: neutral rating reproduces previous behavior identically, higher rating recovers a share of missing occupancy on slower days, and lower rating reduces occupancy even on high-demand days; effective occupancy modifies ride wait times using half-up whole-minute rounding while raw demand remains the sole source of surge pricing and all existing fares, costs, energy, recovery, tax and service rules stay unchanged.
- Display a compact driver rating indicator with neutral-threshold and wait-modifier context in Player, today's actual Demand and Effective occupancy in the header and map footer (without revealing future days in Weekly Calendar), and a closing Rating column in period summaries while preserving the compact dashboard layout, three offers, static Map/Skip/test mode and earlier bundles.
- Save annual reports as version `0.30` with final rating, period closing ratings and per-shift rating update traces validated by the leaderboard loader; separate `0.30`, `0.29`, `0.28` and `0.25–0.26` rankings cleanly while keeping historical JSON files readable and keeping the 28-day `0.24` control mode free of the reputation mechanic.

## 0.29 PREVIEW — Odometer, periodic wear and mandatory vehicle service

- Add vehicle odometer (`odometerTenthsKm`, integer tenths of km, starting at 0 km for all three cars) summing only actually completed rides across days, weeks and months (reset only on a new game) and display-only periodic wear (`0…100%` of distance since last service / 15,000 km) without modifying fuel consumption, fares or energy.
- Add deterministic mandatory vehicle service every `15,000.0 km` (`150,000` tenths) since the previous service with fictional preview charges: Easy (Toyota Yaris) PLN 600, Medium (Toyota Corolla) PLN 0 separately (included in rental), Hard (Toyota Camry) PLN 1,200. Crossing the threshold lets the driver finish the active shift with no new restrictions and no charge on that day; the very next calendar day becomes a mandatory **Service Day** (even if originally Day off) that cannot be bypassed by manual play, autopilot, Skip, day/week simulation or schedule edits.
- On **Service Day**, block driving and RNG consumption, restore energy to 100 and relieve fatigue identically to a Day off, charge the single service fee once, reset `distanceSinceServiceTenthsKm` to 0 (keeping cumulative odometer), omit Medium PLN 70 shift rental while accruing living costs, loan installment and own-car insurance as usual, and preserve the weekly cap of at most 5 actually worked shifts without adding a sixth shift automatically. Crossing the threshold on the final day of the year (Week 52 Sunday) records `servicePending = true` with no fictitious day 365.
- Record separate `serviceGrosz`, `serviceDays` and `serviceRecords` in weekly, monthly and annual summaries; deduct service costs from the monthly 12% income tax base (`Taxi net − Car − Insurance − Service`) in the calendar month of the Service Day; reconcile `Disposable = Taxi net − Car − Insurance − Service − Tax − Living` to the exact grosz while keeping open-month **Est. tax** separated from settled **Tax**.
- Extend the Rides car card with odometer, wear bar, remaining km, service cost and next Service Day status; add an explicit **Service Day** view and non-driving completion button plus a locked **Service Day** row in Weekly Calendar; add **Svc** and **Svc d** columns to Live totals and Months/Weeks tables while keeping the compact 0.28 layout, 3 offers, 15s/Skip/0.6s cooldown/0s test mode and untouched earlier bundles.
- Save annual reports as version `0.29` with strict JSON validation (odometer, service records, schedule alignment, tax and disposable reconciliation) while continuing to read legacy `0.28` and `0.25–0.26` reports without requiring new fields and separating **0.29**, **0.28** and **0.25–0.26** in Local top 10. Keep 28-day `0.24` control results unchanged.

## 0.28 PREVIEW — Own-car insurance, 12% monthly tax and swapped map/summaries layout

- Add fictional own-car insurance accrued daily across 28/35-day months (12 monthly charges, no 13th charge): Easy PLN 200/month (PLN 2,400/year), Medium PLN 0 separately (included in rental), Hard PLN 300/month (PLN 3,600/year), applied even in zero-work months.
- Add fictional 12% monthly income tax calculated once at the end of each of the 12 game months on positive monthly income after fuel, corporation fee, vehicle financing and insurance, before living costs (0 on zero/loss, half-up to whole grosz, no loss carry-forward across months). Separate current-month **Est. tax** preview from settled **Tax** so it is never deducted twice, and reconcile `Disposable = Taxi net − Car − Insurance − Tax − Living` across weeks, months and year.
- Swap the lower dashboard panels: place the large static **Map** placeholder (with the 15s **Simulating** wait and **Skip** button) on the bottom left and compact, bidirectionally scrollable **Daily / Months / Weeks** summaries (with quick-scroll controls and no individual ride log) on the bottom right, while preserving symmetric Player and Weekly Calendar panels, 3 offers, car/fare info, cooldown guard, and `--test-mode` / `TAXI_TEST_MODE=1`.
- Save annual reports as version `0.28` with optional `insuranceGrosz` and `taxGrosz` fields. Keep reading historical `0.25`/`0.26` files cleanly and separate `0.28` and `0.25–0.26` leaderboards in Local top 10 without mixing them. All other economic parameters, RNG, rides, weather, demand, energy and fatigue remain unchanged from 0.26. (v0.27 save/resume remains postponed.)

## 0.26 PREVIEW — Dashboard UX, daily ride summary and map placeholder

- Replace the full historical ride log table in the UI with a compact daily summary aggregating actually completed rides (count, ride time, distance, revenue, fuel, corporation fee and taxi net) while keeping internal ride data, accounting and manual 3-offer driving unchanged.
- Reorganize the top dashboard into symmetric equal-width/equal-height Player and Weekly Calendar panels around a central Rides panel displaying the 3 offers, current car model and fare class, a disabled placeholder for future mid-year car/fare changes, and prominent manual ride and End day buttons with simulations tucked below the calendar.
- Reserve a static lower Map area with no animations or external services. Show a 15-second Simulating wait with a Skip button during weekly simulation (instant in test mode via `--test-mode` or `TAXI_TEST_MODE=1`) with anti-double-execution protection.
- Save completed years as version 0.26 while keeping v0.25 annual results compatible in the local Top 10 leaderboards. Economic parameters, RNG, weather, demand, fatigue and accounting remain identical to 0.25.

## 0.25 PREVIEW — Game year and local leaderboard

Play 52 weeks across 12 game months in a repeating 4/4/5 pattern. Choose a car for the year, housing monthly and daily budgets weekly. Track monthly and annual balances, browse completed weeks and months, and compare finished years in separate local top tens by level. Existing short reports remain intact.

## 0.24 PREVIEW — Daily demand and surge

Low demand can extend waits. High demand raises fares after the vehicle adjustment. The planner shows future ranges, and the header shows today’s demand and any surge. Completed reports include all daily percentages.

## 0.23 PREVIEW — Cars and fare classes

Starting levels now pair the Yaris, Corolla and Camry with Basic, Comfort and Premium fares. The header and saved report identify the selected car and class. Commission uses the final fare.

## 0.22 PREVIEW — Vehicle financing

Choose ownership, per-shift rental or a fixed installment before day one. Compare accrued and projected charges, taxi net, income after vehicle costs and disposable balance. Earlier reports remain readable.

## 0.21 PREVIEW — Housing and fatigue

- Choose housing once per 28-day period. Sleep quality scales both overnight gains. Days off retain their existing rules.
- Add fatigue for energy spent above the daily threshold. Keep shift consumption, fares and other living costs unchanged.
- Save the housing choice in new results and read older reports without rewriting them.

## 0.20 PREVIEW — Weekly living standards

- Choose daily food and entertainment costs independently at the start of each week.
- Food sets base energy recovery after work. Entertainment scales fatigue relief after work and on days off.
- Apply selected charges to every completed day. Keep earlier weeks fixed and show the projected monthly total.
- Record weekly choices in new reports. Standard retains the 0.19 rules.

## 0.19 PREVIEW — Ride choice

- Choose from three stable offers. See total time, wait, distance and fare before driving.
- Disable rides over budget and automatically close the shift when none fit.
- Simulations take the first feasible ride. Rates, living costs, recovery and the result schema are unchanged.

## 0.18 PREVIEW — Living costs

- Accrue housing, food and entertainment on every closed day, including rest days.
- Show planned and accrued spending, taxi net and disposable balance separately.
- Include the breakdown in weekly and monthly results. Preserve existing files.

## 0.17 PREVIEW — Driving and day navigation

- Put Rides between Player and a compact weekly planner. Keep simulation below the plan.
- Show a direct rest action on days off and a shortcut when only rest days remain.
- Preserve gameplay and the result format. Only the version field changes in saved data.

## 0.16 PREVIEW — Work layout and sleep

- Place Player beside Work, highlight driving above the planner and move simulation controls below it.
- Reduce sleep recovery in proportion to fatigue before overnight relief. Show an estimate based on current fatigue.
- Keep the 0.15 JSON structure with an updated version field.

## 0.15 PREVIEW — Energy and fatigue

- Stop at energy depletion and count only actual work time and completed rides.
- Apply recovery at the end of a workday or a day off.
- Show long-term fatigue and record each shift's energy and recovery in local reports.

## 0.14 PREVIEW — Weekly planning and forecasts

- Plan up to five shifts per week and edit future days while driving.
- Show a simulated forecast for upcoming days and actual weather from each morning onward.
- Simulate a day or the rest of the week using the same ride sequence as manual play.
- Close each week on Sunday and save actual work time, completed schedules and forecasts.
- Keep the previous pricing, running costs, fatigue and actual weather generation.

## 0.13 PREVIEW — Weather & Market Variability

- Sample a seasonal month and a fixed daily weather schedule offline.
- Show the month and daily conditions alongside the shift choice.
- Apply fictional weather effects to fares and driving time.
- Include the month and daily conditions in new result files. Earlier files stay unchanged.

## 0.12 PREVIEW

- Play four weeks with automatic rest through Sunday after each week's last shift.
- Simulate the remaining rides of a chosen shift, including after a manual start.
- Compare weekly results and monthly totals with closing energy readings.
- Save and verify one local JSON report per completed game.

## 0.11

- Added weekday pricing and per-ride corporation fees.
- Switched the interface to English.

## 0.1

- Introduced single-week play with manual rides, shift choices and a ride log.
