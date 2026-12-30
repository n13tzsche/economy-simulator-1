// Processed IMGW-PIB daily observations, Gdańsk-Świbno, 2016–2025.
// January through December. See README for classification and attribution.
enum Weather: String, Codable {
    case dry = "Dry", rain = "Rain", snow = "Snow"

    static let counts: [(dry:Int, rain:Int, snow:Int)] = [
        (160,73,77), (146,88,49), (197,78,35), (211,74,15),
        (205,103,2), (189,111,0), (164,146,0), (179,131,0),
        (183,117,0), (156,149,3), (177,105,18), (146,115,49)
    ]
    static let credits = """
    Źródłem pochodzenia danych jest Instytut Meteorologii i Gospodarki Wodnej – Państwowy Instytut Badawczy
    Dane Instytutu Meteorologii i Gospodarki Wodnej – Państwowego Instytutu Badawczego zostały przetworzone
    """
    var symbol: String {
        switch self {
        case .dry: return "cloud"
        case .rain: return "cloud.rain"
        case .snow: return "cloud.snow"
        }
    }
}

// SplitMix64 is independent of the ride generator.
private struct WeatherRandom: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

struct Conditions: Codable, Equatable {
    let weather: Weather
    let farePercent: Int
    static let dry = Conditions(weather:.dry, farePercent:100)
    func drivingMinutes(_ base:Int) -> Int {
        let percent = weather == .snow ? 120 : weather == .rain ? 110 : 100
        return (base * percent + 99) / 100
    }
}

struct Season: Codable, Equatable {
    let monthNumber: Int
    let days: [Conditions]
    var name: String { Self.monthName(monthNumber) }
    static func monthName(_ monthNumber:Int) -> String {
        ["January","February","March","April","May","June","July","August",
         "September","October","November","December"][monthNumber-1]
    }
    init(seed:UInt64 = .random(in: .min ... .max), month:Int? = nil, annual:Bool = false) {
        var rng = WeatherRandom(state:seed)
        monthNumber = month ?? Int.random(in:1...12,using:&rng)
        let first = monthNumber-1
        days = (0..<(annual ? GameCalendar.days : 28)).map { i in
            let weights = Weather.counts[annual ? GameCalendar.monthsByWeek[i/7] : first]
            let total = weights.dry + weights.rain + weights.snow
            let draw = Int.random(in:0..<total,using:&rng)
            if draw < weights.dry { return .dry }
            if draw < weights.dry + weights.rain {
                return Conditions(weather:.rain, farePercent:Int.random(in:105...115,using:&rng))
            }
            return Conditions(weather:.snow, farePercent:Int.random(in:115...130,using:&rng))
        }
    }
    init(month:Int, days:[Conditions]) {
        precondition((1...12).contains(month) && days.count == 28)
        monthNumber = month
        self.days = days
    }
}

// These are game design probabilities, independent of the station observations.
enum Forecast {
    static let accuracy = [100,90,85,80,75,70,65]

    static func generate(for season:Season, seed:UInt64) -> [Weather] {
        var rng=WeatherRandom(state:seed)
        return season.days.enumerated().map { index, conditions in
            let weights=Weather.counts[season.days.count==GameCalendar.days ? GameCalendar.monthsByWeek[index/7] : season.monthNumber-1]
            let actual=conditions.weather
            guard Int.random(in:0..<100,using:&rng) >= accuracy[index%7] else { return actual }
            let dry=actual == .dry ? 0 : weights.dry
            let rain=actual == .rain ? 0 : weights.rain
            let snow=actual == .snow ? 0 : weights.snow
            let total=dry+rain+snow
            guard total>0 else { return actual }
            let draw=Int.random(in:0..<total,using:&rng)
            if draw<dry { return .dry }
            return draw<dry+rain ? .rain : .snow
        }
    }
}

// Synthetic market conditions. A separate generator instance never consumes weather draws.
struct Demand: Codable, Equatable {
    static let ranges = [60...100, 70...110, 70...110, 70...110, 85...125, 85...125, 70...110]
    let days: [Int]
    let surgeEnabled: Bool

    init(seed: UInt64 = .random(in: .min ... .max), surgeEnabled: Bool = true, count:Int = Rules.billingPeriodDays) {
        var rng = WeatherRandom(state: seed)
        days = (0..<count).map { Int.random(in: Self.ranges[$0%7], using: &rng) }
        self.surgeEnabled = surgeEnabled
    }

    // Neutral control for comparisons with 0.23.
    static let neutral = Demand(neutralDays: Rules.billingPeriodDays)
    private init(neutralDays: Int) {
        days = Array(repeating: 100, count: neutralDays)
        surgeEnabled = false
    }

    static func wait(_ base: Int, at percent: Int) -> Int {
        percent >= 100 ? base : max(1, (base*100 + percent/2) / percent)
    }

    static func wait(_ base: Int, at occupancy: Double) -> Int {
        let clamped = min(100.0, max(1.0, occupancy))
        if clamped >= 100.0 { return base }
        return max(1, Int((Double(base * 100) / clamped).rounded(.toNearestOrAwayFromZero)))
    }

    func surge(on index: Int) -> Int {
        surgeEnabled ? max(0, days[index]-100) : 0
    }
}
