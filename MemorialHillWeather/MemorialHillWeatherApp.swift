import SwiftUI

@main
struct MemorialHillWeatherApp: App {
    var body: some Scene {
        WindowGroup {
            WeatherDashboardView()
                .preferredColorScheme(.dark)
        }
    }
}
