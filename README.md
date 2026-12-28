# Economy Simulator #1 — Taxi 0.12 PREVIEW

Open **Taxi 0.12 PREVIEW.app** on macOS. Play four Monday-to-Sunday weeks. Choose a morning shift, an evening shift or a day off. Each week has five shifts and up to two days off. After the fifth shift, any remaining days through Sunday are rest days. The next week starts on Monday.

## Driving

**Take ride** completes the displayed offer, including its wait. **Simulate whole day** takes that same offer and all remaining rides that fit in the shift. You can use it after driving manually. It stops at the end of the current shift. **End shift** spends the remaining time waiting.

The ride log shows completed fares and costs. Net profit is revenue less fuel and corporation fees. All parameters are fictional. Energy tracks fatigue and recovery without restricting rides.

## Reports and local files

The table shows each week and the month to date. Hours include waiting. Energy is the current reading for an unfinished period and the Sunday closing reading for a completed week. The month ends with the final week's energy.

After the twentieth shift the app writes one JSON file per game under
`~/Library/Application Support/Economy Simulator 1/Results/`.
The report shows the file path and confirms that the saved data matches the result. If verification fails, check the message and retry before leaving the report.

Each file contains a game ID, four weekly summaries in calendar order and the monthly summary. Money is in grosz, distance in tenths of a kilometre and time in minutes. Restarting starts a fresh game. In-progress games are not saved.

## Build and test

Use the macOS Command Line Tools from the project directory.

~~~sh
sh build.sh
open "Taxi 0.12 PREVIEW.app"
swiftc -module-cache-path .cache Model.swift Results.swift Tests.swift -o .tests && ./.tests
~~~

Tests use temporary files inside the project. The build leaves earlier app bundles in place.
