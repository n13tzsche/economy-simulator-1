# Economy Simulator #1 — Taxi 0.14 PREVIEW

Open **Taxi 0.14 PREVIEW.app** on macOS. Play four Monday-to-Sunday weeks. Each week starts with morning shifts on weekdays and a free weekend.

## Plan your week

Select **Morning**, **Evening** or **Day off** for each day. Work anywhere from zero to five shifts. Planned includes completed and active shifts. Worked counts completed shifts only. At the limit, free a day before adding another shift. You can change today before starting, and future days even while driving. Past days and the active shift are locked.

The panel shows actual conditions for today and past days. Future days show a simulated forecast fixed at the start of the game. Forecasts get less reliable later in the week. An incorrect forecast uses another possible weather type weighted by that month's observations. Forecast accuracy is a game design assumption, independent of IMGW measurements. Forecasts have their own random stream and do not affect weather, offers or prices.

## Driving

**Start today's shift** starts the selected shift. **Take ride** completes the displayed offer, including its wait. **End shift** spends the remaining time waiting.

**Simulate day** follows today's plan, finishing an active shift or resting on a day off. **Simulate week** uses the same steps through Sunday, including any remaining part of today. Every day counts, even when the work limit has been reached. The following Monday starts a fresh plan.

The ride log shows completed fares and costs. Net profit is revenue less fuel and corporation fees. All parameters are fictional. Energy tracks fatigue and recovery without restricting rides.

## Weather

Each game picks one month uniformly. The month sets the season for four simulated weeks, independent of the actual calendar. All days are sampled independently with replacement from that month's observations before play starts. Choosing a shift, taking time off or simulating rides cannot redraw a day. Ride generation uses a separate random stream.

Rain and snow can affect fares and driving time. The distance and wait for a given offer stay the same. The weekday fare is rounded before the daily adjustment, then the fee is calculated from the rounded final fare. Driving time rounds up to whole minutes. These game rules are fictional and do not describe IMGW findings.

### Data and limitations

The offline table in Weather.swift uses Gdańsk-Świbno (354180155, 12155) as a proxy for the Tricity area. These are ten years of observations (2016–2025), not a forecast. Independent samples do not reproduce persistent weather patterns. Dry includes cloudy days without measurable precipitation. Snow represents solid precipitation, not snow cover.

Source: [IMGW-PIB daily SYNOP archive](https://danepubliczne.imgw.pl/data/dane_pomiarowo_obserwacyjne/dane_meteorologiczne/dobowe/synop/), yearly files `{year}/{year}_155_s.zip`, member `s_d_155_{year}.csv`, layout `s_d_format.txt`. The supplied counts cover unique station dates. Use zero-based columns SMDB (13), WSMDB (14), ROOP (15). Status 9 means dry, status 8 excludes the observation. Below 0.1 mm, including traces, classify as dry. At or above that threshold, W means rain and S means snow. Exclude unknown types. Two missing dates in October 2024 are omitted. The resulting 3,651 days comprise 2,113 dry, 1,290 rain and 248 snow days.

[Data reuse terms](https://danepubliczne.imgw.pl/en/regulations)

Źródłem pochodzenia danych jest Instytut Meteorologii i Gospodarki Wodnej – Państwowy Instytut Badawczy

Dane Instytutu Meteorologii i Gospodarki Wodnej – Państwowego Instytutu Badawczego zostały przetworzone

## Reports and local files

The table shows each week and the month to date. Hours include waiting. Energy is the current reading for an unfinished period and the Sunday closing reading for a completed week. The month ends with the final week's energy.

After the fourth Sunday the app writes one JSON file per game under
`~/Library/Application Support/Economy Simulator 1/Results/`.
The report shows the file path and confirms that the saved data matches the result. If verification fails, check the message and retry before leaving the report.

Each new file contains a version, a season (month number and all 28 daily conditions in order, including rest days), the original daily forecasts, the completed daily schedule including days off, a game ID, four weekly summaries in calendar order and the monthly summary. Money is in grosz, distance in tenths of a kilometre and time in minutes. Restarting starts a fresh game. In-progress games are not saved.

## Build and test

Use the macOS Command Line Tools from the project directory.

~~~sh
sh build.sh
open "Taxi 0.14 PREVIEW.app"
swiftc -O -module-cache-path .cache Weather.swift Model.swift Results.swift Tests.swift -o .tests && ./.tests
~~~

Tests use temporary files inside the project. The build leaves earlier app bundles in place.
