import Foundation

struct ShiftTrace: Codable, Equatable {
    enum Reason: String, Codable { case limit, exhausted }
    let week, day: Int
    let shift: Choice
    let minutes, rides: Int
    let startEnergy, endEnergy, energyAfterSleep: Double
    let startFatigue, fatigueBeforeSleep, fatigueAfterSleep: Double
    let reason: Reason
}

struct Summary: Codable, Equatable {
    let rides, minutes, distanceTenthsKm: Int
    let revenueGrosz, fuelGrosz, feesGrosz, netGrosz: Int
    let endEnergyPercent, minimumEnergyPercent, endFatigue: Double

    init(_ entries: [Entry], minutes: Int, energy: Double, fatigue: Double, traces: [ShiftTrace]) {
        endFatigue = fatigue
        minimumEnergyPercent = traces.reduce(energy) { min($0, $1.endEnergy) }
        rides = entries.count
        self.minutes = minutes
        distanceTenthsKm = entries.reduce(0) { $0 + $1.ride.tenths }
        revenueGrosz = entries.reduce(0) { $0 + $1.ride.fare }
        fuelGrosz = entries.reduce(0) { $0 + $1.ride.fuel }
        feesGrosz = entries.reduce(0) { $0 + $1.ride.fee }
        netGrosz = revenueGrosz - fuelGrosz - feesGrosz
        endEnergyPercent = energy
    }
}

struct Result: Codable, Equatable {
    let version: String
    let shifts: [ShiftTrace]
    let forecast: [Weather]
    let completedSchedule: [Choice]
    let season: Season
    let id: UUID
    let weeks: [Summary]
    let month: Summary

    init?(_ game: Game) {
        guard game.done else { return nil }
        version = "0.15"
        shifts = game.traces
        forecast = game.forecast
        completedSchedule = game.completed
        season = game.season
        id = game.id
        weeks = game.weeks
        month = game.month
    }

    static var folder: URL {
        URL.applicationSupportDirectory.appending(path: "Economy Simulator 1/Results", directoryHint: .isDirectory)
    }
    func file(in folder: URL) -> URL {
        folder.appendingPathComponent(id.uuidString + ".json")
    }
    func save(in folder: URL) throws {
        let url = file(in: folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        do {
            try encoder.encode(self).write(to: url, options: .withoutOverwriting)
        } catch CocoaError.fileWriteFileExists {
            // Reopening the report is safe only if the existing record matches.
        }
        let stored = try JSONDecoder().decode(Result.self, from: Data(contentsOf: url))
        guard stored == self else { throw CocoaError(.fileReadCorruptFile) }
    }
}
