# Economy Simulator #1 — Taxi 0.24 PREVIEW

Open **Taxi 0.24 PREVIEW.app** on macOS. Play four Monday-to-Sunday weeks. Each week starts with morning shifts on weekdays and a free weekend.

## Plan your week

Select **Morning**, **Evening** or **Day off** for each day. Work anywhere from zero to five shifts. Planned includes completed and active shifts. Worked counts completed shifts only. At the limit, free a day before adding another shift. You can change today before starting, and future days even while driving. Past days and the active shift are locked.

The panel shows actual conditions for today and past days. Future days show a simulated forecast fixed at the start of the game. Forecasts get less reliable later in the week. An incorrect forecast uses another possible weather type weighted by that month's observations. Forecast accuracy is a game design assumption, independent of IMGW measurements. Forecasts have their own random stream and do not affect weather, offers or prices.

## Daily demand and surge

Each new game draws 28 independent integer percentages using a separate random stream. The synthetic ranges are uniform and inclusive. Monday uses 60–100%, Friday and Saturday 85–125%, and all other days 70–110%. The planner reveals the actual percentage today and on past days. Future rows show only the possible range. Hover over the weather to distinguish a forecast from actual conditions.

Both shifts and all offers share one value D for the day. Below 100%, multiply the base wait by 100/D and round half up to whole minutes with a one-minute minimum. Fares keep their existing adjustments. At or above 100%, the base wait stays unchanged. Above 100%, surge adds D minus 100 percent to the class-adjusted fare. For example, 111% adds 11%. Commission uses the final price.

The weekly mean demand of about 92.86% describes calendar days. Earnings depend on the shifts selected, waiting, which rides fit and surge. The completed report records dailyDemandPercent in calendar order including days off. Reports through 0.23 omit this field.

## Driving

**Start today's shift** starts the selected shift. Choose one of three **Drive** buttons. Each shows the total minutes including the listed wait, distance and actual fare. A dimmed ride marked “Won’t fit” exceeds the remaining time or energy. Only the chosen ride enters the log. The other two add no income, cost or time.

Each set draws three independent rides from the existing distributions. Identical offers are possible. The set stays fixed until a ride is taken or the shift ends. Editing the plan cannot refresh it. Drawing three pairs of travel and wait times advances the ride generator differently from 0.18. Weather and forecast streams are unchanged.

Command–Return and both simulations take the first feasible ride from the top, even after manual driving. When none fit, the shift closes automatically under the same waiting and recovery rules as End shift.
 **End shift** waits until the shift limit or energy depletion, whichever comes first.

**Simulate day** follows today's plan, finishing an active shift or resting on a day off. **Simulate week** uses the same steps through Sunday, including any remaining part of today. Every day counts, even when the work limit has been reached. The following Monday starts a fresh plan.

The ride log shows completed fares and costs. Taxi net is revenue less fuel and corporation fees. All economic parameters are fictional.

## Vehicle financing

Choose in the header before starting work or closing day one. The choice locks for 28 days. New games default to Easy. Each level fixes the car and fare class together. Fuel consumption and the 10% corporation fee rate are shared.

| Level | Car | Fare | Multiplier |
|---|---|---|---|
| Easy | Toyota Yaris | Basic | 100% |
| Medium | Toyota Corolla | Comfort | 105% |
| Hard | Toyota Camry | Premium | 110% |

Apply the class multiplier to the fare after weekday and weather adjustments. Apply any surge last. Round each step half up to whole grosz, then calculate and round the commission from the final price. Class affects all three offers equally in percentage terms. It leaves their order, availability and the automatic choice unchanged. Reports from 0.23 record vehicleModel and tariff. Earlier files retain their original amounts and omit both fields.

- Easy — own car, no financing charge.
- Medium — rent for PLN 70 per completed shift, including short shifts and shifts without rides. Days off are free. The estimate counts completed shifts, the remaining weekly plan and five shifts per future week. Only closed shifts accrue rent, up to PLN 1,400.
- Hard — PLN 2,000 per 28 days regardless of work. Each closed day, including rest, brings the cumulative charge to 200,000 grosz times closed days divided by 28, rounded half up. Each full week costs PLN 500.

The header compares accrued charges with the projected total. Car is the financing charge. After car equals Taxi net less Car. Reports store vehicle and optional weekly/monthly vehicleCostGrosz and afterVehicleGrosz. These fields are absent through 0.21.

Future corporation design goal only: rental income plus commission should reach about 110–120% of the installment under representative utilization. Actual totals depend on shifts and fares.

## Living costs

Player shows accrued costs against the full plan and the disposable balance. Each completed day counts once, including days off. An open shift contributes completed fares to taxi net while its daily living costs wait until closing.

Choose housing before starting the first shift or closing day one. It locks for all 28 days. Basic costs PLN 1,500 at 75% sleep quality, Standard PLN 2,250 at 87.5%, and Premium PLN 3,000 at 100% (default). Multiply the period price in grosz by closed days, divide by 28 and round the cumulative amount half up. Weekly totals are exactly PLN 375, 562.50 or 750. The default combination costs PLN 5,800 per period.

Before the first shift or first day off each week, select food and entertainment amounts independently in Player. Choices lock when work starts or Monday closes. Your selections carry over to the next Monday, when you can change them. The projected monthly total assumes the current choices continue. Completed weeks keep their original costs. New games start at Standard for both categories.

| Level | Food per day | Base sleep energy | Entertainment per day | Fatigue relief |
|---|---:|---:|---:|---:|
| Basic | PLN 60 | 40 | PLN 0 | 80% |
| Standard | PLN 80 | 50 | PLN 20 | 100% |
| Premium | PLN 100 | 60 | PLN 40 | 120% |

The selected relief percentage scales the reduction in fatigue after work and on days off. Food changes only the base sleep recovery after work. Both daily charges apply on days off.

Disposable balance equals After car minus accrued living costs. Negative balances do not affect work or recovery. Weekly and monthly JSON summaries keep netGrosz as taxi net and add a living object with closedDays and integer amounts in grosz. The housing field records the period choice and is absent in earlier reports. The weeklyLifestyles array records the four weekly choices in order. Earlier reports lack that array and remain unchanged. Older 0.17 results decode with this object absent. They are never backfilled.

Player shows your energy and estimated recovery. Use Rides in the center to start, drive or rest with Command–Return. Rest & next day processes one day off. On Sundays the same button starts the next week or finishes the month. When only rest days remain, Finish week or Finish month processes them in order. The Work planner on the right keeps simulation controls below the schedule. On Saturday with a free weekend, **Simulate week** processes both rest days and advances to Monday.

## Energy and long-term fatigue

A new game starts with full energy and no long-term fatigue. Both readings stay between 0 and 100. Driving and waiting use energy at a constant rate within a shift, with evenings using more. An offer must fit both the time and energy budgets, including the wait. Only completed rides enter the ledger. The clock counts the minute in which energy runs out, then stops immediately. A ride ending exactly at zero counts. No time, income or cost is added after depletion.

At shift close, before sleep, long-term fatigue increases by one tenth of the energy actually used, plus 0.15 points per energy point spent above 50. This experimental surcharge depends on actual effort, regardless of shift type. Sleep adds housing quality × base sleep energy × (1 − pre-sleep fatigue / 100) once, capped at full energy. The Player estimate uses current fatigue. The actual gain uses fatigue after charging the shift and before overnight relief. Before multiplication by entertainment relief and housing quality, fatigue relief depends on energy just before sleep. It is 5 points at 50 or more, 2.5 at 25 to below 50, and 1.25 below 25. A day off restores full energy and removes 10 fatigue points multiplied by the selected relief factor, independent of housing, with no extra night. Starting a shift adds nothing.

## Weather

Each game picks one month uniformly. The month sets the season for four simulated weeks, independent of the actual calendar. All days are sampled independently with replacement from that month's observations before play starts. Choosing a shift, taking time off or simulating rides cannot redraw a day. Ride generation uses a separate random stream.

Rain and snow can affect fares and driving time. Weather leaves distance and base wait unchanged. The weekday fare is rounded before the daily adjustment, then the fee is calculated from the rounded final fare. Driving time rounds up to whole minutes. These game rules are fictional and do not describe IMGW findings.

### Data and limitations

The offline table in Weather.swift uses Gdańsk-Świbno (354180155, 12155) as a proxy for the Tricity area. These are ten years of observations (2016–2025), not a forecast. Independent samples do not reproduce persistent weather patterns. Dry includes cloudy days without measurable precipitation. Snow represents solid precipitation, not snow cover.

Source: [IMGW-PIB daily SYNOP archive](https://danepubliczne.imgw.pl/data/dane_pomiarowo_obserwacyjne/dane_meteorologiczne/dobowe/synop/), yearly files `{year}/{year}_155_s.zip`, member `s_d_155_{year}.csv`, layout `s_d_format.txt`. The supplied counts cover unique station dates. Use zero-based columns SMDB (13), WSMDB (14), ROOP (15). Status 9 means dry, status 8 excludes the observation. Below 0.1 mm, including traces, classify as dry. At or above that threshold, W means rain and S means snow. Exclude unknown types. Two missing dates in October 2024 are omitted. The resulting 3,651 days comprise 2,113 dry, 1,290 rain and 248 snow days.

[Data reuse terms](https://danepubliczne.imgw.pl/en/regulations)

Źródłem pochodzenia danych jest Instytut Meteorologii i Gospodarki Wodnej – Państwowy Instytut Badawczy

Dane Instytutu Meteorologii i Gospodarki Wodnej – Państwowego Instytutu Badawczego zostały przetworzone

## Reports and local files

The table shows each week and the month to date. Hours include waiting. Energy is the current reading for an unfinished period and the Sunday closing reading for a completed week. The month ends with the final week's energy. Closing readings include the final night's sleep or day off. Minimum energy includes pre-sleep lows.

The shifts array records each worked shift in order. Weeks start at 1 and weekdays at 0 (Monday). Each record includes shift type, elapsed minutes, completed rides, energy and fatigue at the start, before sleep and after sleep, and the closing reason (limit or exhausted). Weekly and monthly summaries include minimum energy and closing fatigue.

After the fourth Sunday the app writes one JSON file per game under
`~/Library/Application Support/Economy Simulator 1/Results/`.
The report shows the file path and confirms that the saved data matches the result. If verification fails, check the message and retry before leaving the report.

Each new file contains a version, a season (month number and all 28 daily conditions in order, including rest days), the original daily forecasts, the completed daily schedule including days off, a game ID, four weekly summaries in calendar order and the monthly summary. Money is in grosz, distance in tenths of a kilometre and time in minutes. Restarting starts a fresh game. In-progress games are not saved.

## Build and test

Use the macOS Command Line Tools from the project directory.

~~~sh
sh build.sh
open "Taxi 0.24 PREVIEW.app"
swiftc -O -module-cache-path .cache Weather.swift Model.swift Results.swift Tests.swift -o .tests && ./.tests
~~~

Tests use temporary files inside the project. The build leaves earlier app bundles in place.
