import Foundation

enum ForecastModel: String, CaseIterable, Identifiable {
    case bestMatch = "best_match"
    case hrrr = "gfs_hrrr"
    case gfs = "gfs_global"
    case ecmwf = "ecmwf_ifs025"
    case icon = "icon_seamless"
    case nam = "ncep_nam_conus"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .bestMatch: return "Best Match (Blend)"
        case .hrrr: return "HRRR (3km High-Res)"
        case .gfs: return "NOAA GFS"
        case .ecmwf: return "ECMWF IFS"
        case .icon: return "DWD ICON"
        case .nam: return "NCEP NAM"
        }
    }

    var shortBadge: String {
        switch self {
        case .bestMatch: return "BLEND"
        case .hrrr: return "HRRR"
        case .gfs: return "GFS"
        case .ecmwf: return "ECMWF"
        case .icon: return "ICON"
        case .nam: return "NAM"
        }
    }
}

struct StationObservation: Codable {
    let temperatureF: Double
    let feelsLikeF: Double?
    let humidity: Int
    let windSpeedMph: Double
    let windGustMph: Double?
    let windDirectionDeg: Int
    let pressureInHg: Double
    let solarRadiation: Double?
    let uvIndex: Double
    let precipTodayIn: Double
    let dewPointF: Double
    let updatedAt: Date
}

struct HourlyForecastItem: Identifiable {
    let id = UUID()
    let time: Date
    let temperatureF: Double
    let precipProbability: Int
    let weatherCode: Int
    let windSpeedMph: Double
}

struct DailyForecastItem: Identifiable {
    let id = UUID()
    let date: Date
    let minTempF: Double
    let maxTempF: Double
    let precipProbability: Int
    let weatherCode: Int
}

struct WeatherSnapshot {
    let locationName: String
    let elevationFeet: Int
    let latitude: Double
    let longitude: Double
    let station: StationObservation
    let conditionSummary: String
    let weatherCode: Int
    let hourly: [HourlyForecastItem]
    let daily: [DailyForecastItem]
    let globalMinTemp: Double
    let globalMaxTemp: Double
}

// Open-Meteo Response Decoding
struct OpenMeteoResponse: Codable {
    let current: CurrentBlock
    let hourly: HourlyBlock
    let daily: DailyBlock

    struct CurrentBlock: Codable {
        let time: String
        let temperature_2m: Double
        let relative_humidity_2m: Int
        let apparent_temperature: Double
        let precipitation: Double
        let weather_code: Int
        let surface_pressure: Double
        let wind_speed_10m: Double
        let wind_direction_10m: Int
        let wind_gusts_10m: Double
    }

    struct HourlyBlock: Codable {
        let time: [String]
        let temperature_2m: [Double?]
        let precipitation_probability: [Int?]
        let weather_code: [Int?]
        let wind_speed_10m: [Double?]
        let uv_index: [Double?]
        let dew_point_2m: [Double?]
    }

    struct DailyBlock: Codable {
        let time: [String]
        let weather_code: [Int?]
        let temperature_2m_max: [Double?]
        let temperature_2m_min: [Double?]
        let precipitation_probability_max: [Int?]
    }
}
