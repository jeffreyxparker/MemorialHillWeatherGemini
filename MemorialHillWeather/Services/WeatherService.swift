import Foundation

enum StationConfig {
    // Locked single location: Memorial Hill Backyard Weather Station (Midway, UT)
    static let locationName = "Memorial Hill"
    static let subtitle = "Memorial Hill Weather (Gemini) • Midway, UT"
    static let latitude = 40.5065
    static let longitude = -111.4610
    static let elevationFt = 5680

    // Optional direct JSON endpoint from https://memorialhillweather.netlify.app/
    // If your Netlify deployment exposes a custom JSON or Netlify function endpoint (e.g. /.netlify/functions/station or /data.json),
    // update `customStationEndpoint` below to merge live hardware telemetry directly over model ground-truth.
    static let customStationEndpoint: String? = "https://memorialhillweather.netlify.app/api/station.json"
}

@MainActor
final class WeatherViewModel: ObservableObject {
    @Published var selectedModel: ForecastModel = .hrrr {
        didSet {
            Task { await refresh() }
        }
    }
    @Published var snapshot: WeatherSnapshot?
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var usingLiveHardwareStation = false

    func refresh() async {
        isLoading = true
        errorMessage = nil

        do {
            async let modelResponse = fetchForecastModel(model: selectedModel)
            async let customStation = fetchCustomNetlifyStation()

            let forecast = try await modelResponse
            let hardwareObs = await customStation

            self.usingLiveHardwareStation = (hardwareObs != nil)
            self.snapshot = buildSnapshot(forecast: forecast, hardwareOverride: hardwareObs)
        } catch {
            self.errorMessage = "Unable to load Memorial Hill telemetry: \(error.localizedDescription)"
        }

        isLoading = false
    }

    private func fetchForecastModel(model: ForecastModel) async throws -> OpenMeteoResponse {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        var queryItems: [URLQueryItem] = [
            URLQueryItem(name: "latitude", value: String(StationConfig.latitude)),
            URLQueryItem(name: "longitude", value: String(StationConfig.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,relative_humidity_2m,apparent_temperature,precipitation,weather_code,surface_pressure,wind_speed_10m,wind_direction_10m,wind_gusts_10m"),
            URLQueryItem(name: "hourly", value: "temperature_2m,precipitation_probability,weather_code,wind_speed_10m,uv_index,dew_point_2m"),
            URLQueryItem(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max"),
            URLQueryItem(name: "temperature_unit", value: "fahrenheit"),
            URLQueryItem(name: "wind_speed_unit", value: "mph"),
            URLQueryItem(name: "precipitation_unit", value: "inch"),
            URLQueryItem(name: "timezone", value: "America/Denver"),
            URLQueryItem(name: "forecast_days", value: "10")
        ]
        if model != .bestMatch {
            queryItems.append(URLQueryItem(name: "models", value: model.rawValue))
        }
        components.queryItems = queryItems

        let (data, response) = try await URLSession.shared.data(from: components.url!)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(OpenMeteoResponse.self, from: data)
    }

    private func fetchCustomNetlifyStation() async -> StationObservation? {
        guard let urlStr = StationConfig.customStationEndpoint,
              let url = URL(string: urlStr) else { return nil }
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 3.5
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode(StationObservation.self, from: data)
        } catch {
            return nil
        }
    }

    private func buildSnapshot(forecast: OpenMeteoResponse, hardwareOverride: StationObservation?) -> WeatherSnapshot {
        let hourFormatter = DateFormatter()
        hourFormatter.dateFormat = "yyyy-MM-dd'T'HH:mm"
        hourFormatter.timeZone = TimeZone(identifier: "America/Denver")

        let dayFormatter = DateFormatter()
        dayFormatter.dateFormat = "yyyy-MM-dd"
        dayFormatter.timeZone = TimeZone(identifier: "America/Denver")

        let now = Date()
        var hourlyItems: [HourlyForecastItem] = []
        for i in 0..<forecast.hourly.time.count {
            if let date = hourFormatter.date(from: forecast.hourly.time[i]),
               date >= now.addingTimeInterval(-3600),
               let temp = forecast.hourly.temperature_2m[i] {
                hourlyItems.append(
                    HourlyForecastItem(
                        time: date,
                        temperatureF: temp,
                        precipProbability: forecast.hourly.precipitation_probability[i] ?? 0,
                        weatherCode: forecast.hourly.weather_code[i] ?? 0,
                        windSpeedMph: forecast.hourly.wind_speed_10m[i] ?? 0
                    )
                )
            }
            if hourlyItems.count >= 24 { break }
        }

        var dailyItems: [DailyForecastItem] = []
        for i in 0..<forecast.daily.time.count {
            if let date = dayFormatter.date(from: forecast.daily.time[i]),
               let minT = forecast.daily.temperature_2m_min[i],
               let maxT = forecast.daily.temperature_2m_max[i] {
                dailyItems.append(
                    DailyForecastItem(
                        date: date,
                        minTempF: minT,
                        maxTempF: maxT,
                        precipProbability: forecast.daily.precipitation_probability_max[i] ?? 0,
                        weatherCode: forecast.daily.weather_code[i] ?? 0
                    )
                )
            }
        }

        let currentUV = forecast.hourly.uv_index.first.flatMap { $0 } ?? 0
        let currentDew = forecast.hourly.dew_point_2m.first.flatMap { $0 } ?? (forecast.current.temperature_2m - 12)
        let inHg = forecast.current.surface_pressure * 0.02953

        let station = hardwareOverride ?? StationObservation(
            temperatureF: forecast.current.temperature_2m,
            feelsLikeF: forecast.current.apparent_temperature,
            humidity: forecast.current.relative_humidity_2m,
            windSpeedMph: forecast.current.wind_speed_10m,
            windGustMph: forecast.current.wind_gusts_10m,
            windDirectionDeg: forecast.current.wind_direction_10m,
            pressureInHg: inHg,
            solarRadiation: nil,
            uvIndex: currentUV,
            precipTodayIn: forecast.current.precipitation,
            dewPointF: currentDew,
            updatedAt: now
        )

        let globalMin = dailyItems.map(\.minTempF).min() ?? 10
        let globalMax = dailyItems.map(\.maxTempF).max() ?? 45

        return WeatherSnapshot(
            locationName: StationConfig.locationName,
            elevationFeet: StationConfig.elevationFt,
            latitude: StationConfig.latitude,
            longitude: StationConfig.longitude,
            station: station,
            conditionSummary: WeatherSymbolHelper.description(for: forecast.current.weather_code),
            weatherCode: forecast.current.weather_code,
            hourly: hourlyItems,
            daily: dailyItems,
            globalMinTemp: globalMin,
            globalMaxTemp: globalMax
        )
    }
}

enum WeatherSymbolHelper {
    static func sfSymbol(for code: Int, isNight: Bool = false) -> String {
        switch code {
        case 0: return isNight ? "moon.stars.fill" : "sun.max.fill"
        case 1, 2: return isNight ? "cloud.moon.fill" : "cloud.sun.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51, 53, 55, 61, 63, 65, 80, 81, 82: return "cloud.rain.fill"
        case 56, 57, 66, 67: return "cloud.sleet.fill"
        case 71, 73, 75, 77, 85, 86: return "cloud.snow.fill"
        case 95, 96, 99: return "cloud.bolt.rain.fill"
        default: return "cloud.sun.fill"
        }
    }

    static func description(for code: Int) -> String {
        switch code {
        case 0: return "Clear"
        case 1: return "Mostly Clear"
        case 2: return "Partly Cloudy"
        case 3: return "Overcast"
        case 45, 48: return "Foggy"
        case 51, 53, 55: return "Drizzle"
        case 61, 63, 65: return "Rain"
        case 66, 67: return "Freezing Rain"
        case 71, 73, 75, 85, 86: return "Snow"
        case 77: return "Snow Grains"
        case 80, 81, 82: return "Showers"
        case 95, 96, 99: return "Thunderstorm"
        default: return "Partly Sunny"
        }
    }

    static func cardinalDirection(from degrees: Int) -> String {
        let dirs = ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE", "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"]
        let idx = Int((Double(degrees) + 11.25) / 22.5) % 16
        return dirs[idx]
    }
}
