import SwiftUI
import WavesDataService

@main
struct WavesApp: App {
    @StateObject private var locationProvider: AppLocationProvider
    private let service: any SurfDataServing

    init() {
        AppFontRegistry.registerBundledFonts()
        let configuration = AppRuntimeConfiguration.current
        _locationProvider = StateObject(wrappedValue: configuration.locationProvider)
        service = configuration.service
    }

    var body: some Scene {
        WindowGroup {
            ContentView(service: service, locationProvider: locationProvider)
                .task {
                    locationProvider.requestOnAppStart()
                }
        }
    }
}

struct AppRuntimeConfiguration {
    let service: any SurfDataServing
    let locationProvider: AppLocationProvider

    static var current: AppRuntimeConfiguration {
        let processInfo = ProcessInfo.processInfo
        return make(arguments: processInfo.arguments, environment: processInfo.environment)
    }

    static func make(
        arguments rawArguments: [String],
        environment: [String: String]
    ) -> AppRuntimeConfiguration {
        let arguments = Set(rawArguments)
        let useFixtureData = arguments.contains("--use-fixture-surf-data")
            || environment["WAVES_USE_FIXTURE_SURF_DATA"] == "1"
        let useSantaCruzLocation = arguments.contains("--use-santa-cruz-location")
            || environment["WAVES_USE_SANTA_CRUZ_LOCATION"] == "1"

        return AppRuntimeConfiguration(
            service: useFixtureData ? FixtureSurfDataService() : SurfDataService(),
            locationProvider: useSantaCruzLocation ? .fixedSantaCruz : AppLocationProvider()
        )
    }
}

struct ContentView: View {
    private let service: any SurfDataServing
    @ObservedObject private var locationProvider: AppLocationProvider

    init(
        service: any SurfDataServing = SurfDataService(),
        locationProvider: AppLocationProvider = AppLocationProvider()
    ) {
        self.service = service
        _locationProvider = ObservedObject(wrappedValue: locationProvider)
    }

    var body: some View {
        MapScreen(service: service, locationProvider: locationProvider)
    }
}
