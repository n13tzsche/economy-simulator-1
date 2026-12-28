# Economy Simulator #1 — Taxi 0.11 PREVIEW

A small, macOS-native economic simulation. You own a car and work taxi shifts across a week, choosing morning or evening work and taking days off. One click completes an offered ride. The challenge is balancing income, costs and energy.

## Gameplay

Morning shifts offer shorter rides; evening shifts are more tiring. Fares vary with the day of the week and shift. The corporation charges a fee on every ride, and fuel is deducted from revenue. The ride log and weekly summary show actual results, including net profit. Energy is tracked but does not yet constrain gameplay.

All economic parameters are fictional and subject to change as the simulation evolves.

## Changelog

### 0.11
- Introduced day-of-week and shift-dependent fares.
- Added corporation fees to each ride and the profit calculation.
- Updated the interface and ride log to English.
- Added calendar and accounting regression tests.

### 0.1
- First playable weekly taxi simulation with morning and evening shifts.
- Ride offers, fuel costs, energy tracking and weekly results.

## Local build and tests

Source preview for macOS; no prebuilt download is included. With Swift and the macOS Command Line Tools installed, run from this directory:

~~~sh
sh build.sh
open "Taxi 0.11 PREVIEW.app"
swiftc -module-cache-path .cache Model.swift Tests.swift -o .tests && ./.tests
~~~

The build leaves the original Taxi PREVIEW.app (0.1) untouched. Progress is currently held in memory and is lost when the app quits.
