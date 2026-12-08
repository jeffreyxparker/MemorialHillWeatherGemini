import SwiftUI

struct WeatherDashboardView: View {
    @StateObject private var viewModel = WeatherViewModel()

    var body: some View {
        ZStack {
            backgroundGradient
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    modelPickerHeader

                    if let snap = viewModel.snapshot {
                        heroHeader(snap)
                        hourlyCard(snap)
                        tenDayCard(snap)
                        stationMetricsGrid(snap)
                        stationFooter(snap)
                    } else if viewModel.isLoading {
                        ProgressView("Connecting to Memorial Hill Station…")
                            .tint(.white)
                            .foregroundStyle(.white)
                            .padding(.top, 120)
                    } else if let error = viewModel.errorMessage {
                        VStack(spacing: 12) {
                            Image(systemName: "wifi.exclamationmark")
                                .font(.largeTitle)
                            Text(error)
                                .multilineTextAlignment(.center)
                                .font(.subheadline)
                            Button("Retry") {
                                Task { await viewModel.refresh() }
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        .foregroundStyle(.white)
                        .padding(.top, 100)
                        .padding(.horizontal)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 36)
            }
            .refreshable {
                await viewModel.refresh()
            }
        }
        .task {
            await viewModel.refresh()
        }
    }

    // MARK: - iOS Weather Dynamic Sky Gradient
    private var backgroundGradient: LinearGradient {
        let code = viewModel.snapshot?.weatherCode ?? 0
        let colors: [Color]
        switch code {
        case 71...86:
            colors = [Color(red: 0.18, green: 0.25, blue: 0.38), Color(red: 0.34, green: 0.43, blue: 0.56)]
        case 3, 45, 48, 51...67:
            colors = [Color(red: 0.14, green: 0.20, blue: 0.30), Color(red: 0.25, green: 0.33, blue: 0.44)]
        default:
            colors = [Color(red: 0.11, green: 0.35, blue: 0.65), Color(red: 0.27, green: 0.55, blue: 0.82)]
        }
        return LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
    }

    // MARK: - Top Model Switcher Pill
    private var modelPickerHeader: some View {
        HStack {
            HStack(spacing: 5) {
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .font(.caption)
                    .foregroundStyle(.green)
                Text("BACKYARD STATION")
                    .font(.caption2.weight(.semibold))
                    .tracking(0.8)
                    .foregroundStyle(.white.opacity(0.85))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.ultraThinMaterial.opacity(0.6), in: Capsule())

            Spacer()

            Menu {
                Picker("Forecast Model", selection: $viewModel.selectedModel) {
                    ForEach(ForecastModel.allCases) { model in
                        Text(model.displayName).tag(model)
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "cube.transparent")
                        .font(.caption)
                    Text("Model: \(viewModel.selectedModel.shortBadge)")
                        .font(.caption.weight(.semibold))
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(.ultraThinMaterial, in: Capsule())
            }
        }
        .padding(.top, 8)
    }

    // MARK: - Apple Weather Hero Header
    private func heroHeader(_ snap: WeatherSnapshot) -> some View {
        VStack(spacing: 4) {
            Text(snap.locationName)
                .font(.system(size: 34, weight: .regular))
                .foregroundStyle(.white)

            Text(StationConfig.subtitle)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.75))

            Text("\(Int(round(snap.station.temperatureF)))°")
                .font(.system(size: 96, weight: .thin))
                .foregroundStyle(.white)
                .padding(.leading, 14)

            Text(snap.conditionSummary)
                .font(.title3.weight(.medium))
                .foregroundStyle(.white.opacity(0.9))

            if let today = snap.daily.first {
                Text("H:\(Int(round(today.maxTempF)))°  L:\(Int(round(today.minTempF)))°")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.white)
            }
        }
        .padding(.vertical, 12)
    }

    // MARK: - Hourly Forecast Glass Card
    private func hourlyCard(_ snap: WeatherSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("HOURLY FORECAST • \(viewModel.selectedModel.shortBadge)", systemImage: "clock")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.7))

            Divider().overlay(.white.opacity(0.2))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 22) {
                    ForEach(Array(snap.hourly.enumerated()), id: \.element.id) { index, item in
                        VStack(spacing: 10) {
                            Text(index == 0 ? "Now" : item.time.formatted(.dateTime.hour()))
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.white)

                            VStack(spacing: 2) {
                                Image(systemName: WeatherSymbolHelper.sfSymbol(for: item.weatherCode))
                                    .symbolRenderingMode(.multicolor)
                                    .font(.title3)

                                if item.precipProbability >= 15 {
                                    Text("\(item.precipProbability)%")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(Color.cyan)
                                }
                            }
                            .frame(height: 36)

                            Text("\(Int(round(item.temperatureF)))°")
                                .font(.callout.weight(.semibold))
                                .foregroundStyle(.white)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - 10-Day Forecast Glass Card with Apple Temperature Range Bars
    private func tenDayCard(_ snap: WeatherSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("10-DAY FORECAST • \(viewModel.selectedModel.shortBadge)", systemImage: "calendar")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.7))

            Divider().overlay(.white.opacity(0.2))

            ForEach(Array(snap.daily.enumerated()), id: \.element.id) { index, day in
                HStack(spacing: 12) {
                    Text(index == 0 ? "Today" : day.date.formatted(.dateTime.weekday(.abbreviated)))
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 52, alignment: .leading)

                    VStack(spacing: 1) {
                        Image(systemName: WeatherSymbolHelper.sfSymbol(for: day.weatherCode))
                            .symbolRenderingMode(.multicolor)
                            .font(.body)
                        if day.precipProbability >= 15 {
                            Text("\(day.precipProbability)%")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.cyan)
                        }
                    }
                    .frame(width: 34)

                    Text("\(Int(round(day.minTempF)))°")
                        .font(.callout.weight(.medium))
                        .foregroundStyle(.white.opacity(0.65))
                        .frame(width: 34, alignment: .trailing)

                    TemperatureRangeBar(
                        minTemp: day.minTempF,
                        maxTemp: day.maxTempF,
                        globalMin: snap.globalMinTemp,
                        globalMax: snap.globalMaxTemp
                    )
                    .frame(height: 5)

                    Text("\(Int(round(day.maxTempF)))°")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 34, alignment: .leading)
                }
                .padding(.vertical, 4)

                if index < snap.daily.count - 1 {
                    Divider().overlay(.white.opacity(0.12))
                }
            }
        }
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Backyard Station Sensor Tiles (2x3 Grid)
    private func stationMetricsGrid(_ snap: WeatherSnapshot) -> some View {
        let obs = snap.station
        let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

        return LazyVGrid(columns: columns, spacing: 12) {
            MetricTile(
                title: "WIND",
                icon: "wind",
                primary: "\(String(format: "%.1f", obs.windSpeedMph)) mph",
                secondary: "From \(WeatherSymbolHelper.cardinalDirection(from: obs.windDirectionDeg)) • Gusts \(String(format: "%.1f", obs.windGustMph ?? obs.windSpeedMph)) mph"
            )
            MetricTile(
                title: "FEELS LIKE",
                icon: "thermometer.medium",
                primary: "\(Int(round(obs.feelsLikeF ?? obs.temperatureF)))°",
                secondary: "Actual backyard temp \(String(format: "%.1f", obs.temperatureF))°F"
            )
            MetricTile(
                title: "HUMIDITY",
                icon: "humidity.fill",
                primary: "\(obs.humidity)%",
                secondary: "The dew point is \(Int(round(obs.dewPointF)))° right now."
            )
            MetricTile(
                title: "PRESSURE",
                icon: "gauge.with.dots.needle.50percent",
                primary: "\(String(format: "%.2f", obs.pressureInHg))",
                secondary: "inHg • Elevation \(snap.elevationFeet) ft"
            )
            MetricTile(
                title: "PRECIPITATION",
                icon: "drop.fill",
                primary: "\(String(format: "%.2f", obs.precipTodayIn))\"",
                secondary: "Measured today at Memorial Hill"
            )
            MetricTile(
                title: "UV INDEX",
                icon: "sun.max.fill",
                primary: "\(Int(round(obs.uvIndex)))",
                secondary: obs.uvIndex < 3 ? "Low for the rest of the day" : "Moderate mountain UV"
            )
        }
    }

    private func stationFooter(_ snap: WeatherSnapshot) -> some View {
        VStack(spacing: 4) {
            Text("Memorial Hill Weather (Gemini) • Midway, Utah")
                .font(.caption.weight(.medium))
                .foregroundStyle(.white.opacity(0.75))
            Text("Model: \(viewModel.selectedModel.displayName) • Updated \(snap.station.updatedAt.formatted(date: .omitted, time: .shortened))")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.55))
        }
        .padding(.top, 8)
    }
}

struct MetricTile: View {
    let title: String
    let icon: String
    let primary: String
    let secondary: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.7))

            Text(primary)
                .font(.system(size: 28, weight: .regular))
                .foregroundStyle(.white)

            Spacer(minLength: 0)

            Text(secondary)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.8))
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, minHeight: 130, alignment: .leading)
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct TemperatureRangeBar: View {
    let minTemp: Double
    let maxTemp: Double
    let globalMin: Double
    let globalMax: Double

    var body: some View {
        GeometryReader { geo in
            let span = max(globalMax - globalMin, 1)
            let startRatio = CGFloat((minTemp - globalMin) / span)
            let endRatio = CGFloat((maxTemp - globalMin) / span)
            let barWidth = max(geo.size.width * (endRatio - startRatio), 8)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.black.opacity(0.25))
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [.cyan, .green, .yellow, .orange],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: barWidth)
                    .offset(x: geo.size.width * startRatio)
            }
        }
    }
}
