# Surf Data Service Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

> [!IMPORTANT]
> Historical toolchain note: this plan was written against the author's local
> Xcode beta setup. If a learner or agent is running standard release Xcode at
> `/Applications/Xcode.app`, especially with iOS 26 rather than iOS 27, follow
> the current setup guidance in `README.md` and
> `docs/AGENT_XCODE_TEACHING_GUIDE.md`: inspect the installed SDKs, adapt
> `Project.swift` deployment targets and the Makefile `XCODE` default if needed,
> regenerate with Tuist, and do not edit generated Xcode files.

**Goal:** Build a reusable Tuist module that exposes an actor-based API for nearby beach discovery and surf/weather reports without requiring a custom backend.

**Architecture:** Add a `WavesDataService` framework target plus `WavesDataServiceTests`. The public API is a `SurfDataServing` protocol and `SurfDataService` actor that coordinate MapKit beach search, Open-Meteo marine forecasts, Open-Meteo weather forecasts, and optional NOAA CO-OPS tide predictions behind small provider protocols.

**Tech Stack:** Swift Concurrency, Swift Testing, Tuist, Foundation URLSession, CoreLocation, MapKit, Open-Meteo Marine API, Open-Meteo Forecast API, NOAA CO-OPS Data and Metadata APIs.

---

## Research Summary

### Recommended free data stack

- **Beach discovery:** Use native MapKit local search from the app/device. Apple explicitly supports place search within a bounded area and physical feature search. This keeps us off a third-party places API and avoids API keys in the mobile app.
- **Primary surf data:** Use Open-Meteo Marine API directly from the app. It is keyless, returns current and hourly wave/swell/wind-wave/SST/current data, supports `cell_selection=sea`, and can return imperial wave heights. It is free only for non-commercial use under Open-Meteo limits.
- **Primary weather data:** Use Open-Meteo Forecast API for keyless wind speed, wind direction, gusts, temperature, precipitation, cloud cover, visibility, UV, and weather code. This keeps the app functional without WeatherKit entitlement setup.
- **WeatherKit:** We know enough to add it later through native `WeatherService`, but do not wire it into v1. Open-Meteo already covers the weather fields this service needs, and adding WeatherKit now would require an explicit fallback/augmentation chain, entitlements, call-budget thinking, and Apple attribution UI before it changes the surf-data contract.
- **U.S. tide supplement:** Use NOAA CO-OPS for tide predictions where a nearby NOAA station exists. NOAA is station-based and U.S.-centric, so it should enrich reports opportunistically rather than block the report.
- **Not recommended as v1 primary:** NDBC buoy text files are useful for observations but station coverage is uneven for beach-specific forecast UX, parsing is more brittle, and NOAA asks clients to keep retrieval frequency minimal.

### Source constraints to encode in the API

- Open-Meteo free access is non-commercial, rate-limited, and requires attribution. `AGENTS.md` states this app is only for personal use, so the free hosted endpoint is acceptable for this project.
- Open-Meteo marine tide-like `sea_level_height_msl` is explicitly not suitable for coastal navigation. Treat it as context, not a safety/navigation value.
- NOAA tide predictions are available for stations, not arbitrary beaches. The service should return `tide: nil` when the nearest usable station is too far away or the API returns no predictions.
- Crowd level is explicitly out of scope for v1. None of the chosen free/public sources provide reliable beach crowd data, and the product decision is to show UV index instead.
- WeatherKit requires Apple Developer Program setup, entitlements/capability, call budgeting, and visible attribution when displaying Apple weather data. Local SDK type-checking confirmed `WeatherService.shared.weather(for:)`, current weather fields, hourly forecast access, and `WeatherService.shared.attribution`; if we add it later, `Wind.CompassDirection` must be mapped to compass midpoints because it has no degree property.
- The data module should not request current location permission. The app/UI module should own `CLLocationManager` authorization and pass coordinates into this service.

## Command Convention

Run all commands from the repository root. In the original implementation
session, raw Tuist and xcodebuild commands used the author's pinned beta
toolchain:

```bash
DEVELOPER_DIR="/Applications/Xcode-beta.app/Contents/Developer"
```

The command blocks below include this prefix as historical evidence from that
machine. For a learner's standard Xcode setup, replace it with
`/Applications/Xcode.app/Contents/Developer` only after also checking that
`Project.swift` deployment targets match the installed SDKs. Focused xcodebuild
selectors must use colon syntax, for example
`-only-testing:WavesDataServiceTests/SurfModelTests`.

## Example API Calls Verified

Open-Meteo Marine, Santa Cruz sample:

```text
https://marine-api.open-meteo.com/v1/marine?latitude=36.9516&longitude=-122.0269&current=wave_height,wave_direction,wave_period,swell_wave_height,swell_wave_direction,swell_wave_period,wind_wave_height,wind_wave_direction,wind_wave_period,sea_surface_temperature,ocean_current_velocity,ocean_current_direction&hourly=wave_height,wave_direction,wave_period,swell_wave_height,swell_wave_direction,swell_wave_period,wind_wave_height,wind_wave_direction,wind_wave_period,sea_surface_temperature,ocean_current_velocity,ocean_current_direction&forecast_hours=6&timezone=auto&timeformat=unixtime&length_unit=imperial&cell_selection=sea
```

NOAA CO-OPS tide prediction sample:

```text
https://api.tidesandcurrents.noaa.gov/api/prod/datagetter?station=9414290&product=predictions&begin_date=20260701&range=48&datum=MLLW&time_zone=gmt&units=english&interval=hilo&format=json&application=WavesApp
```

NOAA CO-OPS hourly tide curve sample:

```text
https://api.tidesandcurrents.noaa.gov/api/prod/datagetter?station=9414290&product=predictions&begin_date=20260701&range=48&datum=MLLW&time_zone=gmt&units=english&interval=h&format=json&application=WavesApp
```

Open-Meteo Forecast weather sample:

```text
https://api.open-meteo.com/v1/forecast?latitude=36.9516&longitude=-122.0269&current=temperature_2m,apparent_temperature,precipitation,weather_code,cloud_cover,wind_speed_10m,wind_direction_10m,wind_gusts_10m,uv_index&hourly=temperature_2m,precipitation_probability,weather_code,cloud_cover,visibility,wind_speed_10m,wind_direction_10m,wind_gusts_10m,uv_index&forecast_hours=24&temperature_unit=fahrenheit&wind_speed_unit=mph&precipitation_unit=inch&timezone=auto&timeformat=unixtime
```

## Public API Shape

Use this API as the first contract. The prototype is score-led: pins, list rows, and the detail rating ring all need a 0-100 score. The service should provide that score, but it must be honest about confidence because the free data stack does not know each beach's break orientation, bathymetry, or user skill. Keep raw metrics first-class, attach `.lowConfidenceSurfScore` where scoring is used, and treat UV index as the supported context chip instead of crowd level.

```swift
import CoreLocation
import Foundation

public protocol SurfDataServing: Sendable {
    func nearbyBeaches(
        near coordinate: SurfCoordinate,
        radiusMeters: Double,
        limit: Int
    ) async throws -> [BeachSummary]

    func searchBeaches(
        matching query: String,
        near coordinate: SurfCoordinate?,
        radiusMeters: Double?,
        limit: Int
    ) async throws -> [BeachSummary]

    func surfSummaries(
        for beaches: [BeachSummary],
        horizon: SurfForecastHorizon
    ) async throws -> [SurfSummary]

    func surfReport(
        for beach: BeachSummary,
        horizon: SurfForecastHorizon
    ) async throws -> SurfReport

    func surfReport(
        at coordinate: SurfCoordinate,
        named displayName: String?,
        horizon: SurfForecastHorizon
    ) async throws -> SurfReport
}

public actor SurfDataService: SurfDataServing {
    public init(
        beachSearch: any BeachSearching,
        marineProvider: any MarineForecastProviding,
        weatherProvider: any WeatherForecastProviding,
        tideProvider: (any TideProviding)?,
        clock: any SurfClock = SystemSurfClock()
    )
}

public struct SurfCoordinate: Codable, Equatable, Hashable, Sendable {
    public let latitude: Double
    public let longitude: Double
}

public struct BeachSummary: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let coordinate: SurfCoordinate
    public let distanceMeters: Double?
    public let locality: String?
    public let source: BeachSource
}

public struct SurfSummary: Codable, Equatable, Sendable {
    public let beach: BeachSummary
    public let fetchedAt: Date
    public let current: SurfConditions
    public let waveHeightRange: WaveHeightRange?
    public let score: SurfScore
    public let attribution: [DataAttribution]
    public let dataWarnings: [SurfDataWarning]
}

public struct SurfReport: Codable, Equatable, Sendable {
    public let location: SurfReportLocation
    public let fetchedAt: Date
    public let current: SurfConditions
    public let hourly: [SurfConditions]
    public let score: SurfScore
    public let bestWindow: SurfBestWindow?
    public let tide: TideReport?
    public let attribution: [DataAttribution]
    public let dataWarnings: [SurfDataWarning]
}
```

Core metric model:

```swift
public struct SurfConditions: Codable, Equatable, Sendable {
    public let time: Date
    public let wave: WaveComponent?
    public let primarySwell: WaveComponent?
    public let windWave: WaveComponent?
    public let seaSurfaceTemperatureCelsius: Double?
    public let oceanCurrent: DirectedSpeed?
    public let wind: DirectedSpeed?
    public let windGustMph: Double?
    public let airTemperatureFahrenheit: Double?
    public let apparentTemperatureFahrenheit: Double?
    public let precipitationProbability: Double?
    public let cloudCover: Double?
    public let visibilityMeters: Double?
    public let uvIndex: Double?
    public let weatherCode: Int?
}

public struct SurfScore: Codable, Equatable, Sendable {
    public let value: Int
    public let tier: SurfScoreTier
    public let confidence: SurfScoreConfidence
}

public enum SurfScoreTier: String, Codable, Equatable, Sendable {
    case epic
    case good
    case fair
    case flat
}

public enum SurfScoreConfidence: String, Codable, Equatable, Sendable {
    case low
    case medium
}

public struct SurfBestWindow: Codable, Equatable, Sendable {
    public let start: Date
    public let end: Date
}

public struct WaveHeightRange: Codable, Equatable, Sendable {
    public let minFeet: Double?
    public let maxFeet: Double?
}

public struct WaveComponent: Codable, Equatable, Sendable {
    public let heightFeet: Double?
    public let directionDegrees: Double?
    public let periodSeconds: Double?
}

public struct DirectedSpeed: Codable, Equatable, Sendable {
    public let speed: Double?
    public let unit: SpeedUnit
    public let directionDegrees: Double?
}
```

## File Structure

- Modify: `Project.swift`
  - Add reusable constants for destinations/deployment targets if that keeps the manifest readable.
  - Add `WavesDataService` framework target.
  - Add `WavesDataServiceTests` unit test target.
  - Add `WavesDataService` as a dependency of `Waves`.
- Create: `Modules/WavesDataService/Sources/WavesDataService/Public/SurfDataServing.swift`
  - Public protocol and actor initializer.
- Create: `Modules/WavesDataService/Sources/WavesDataService/Public/SurfModels.swift`
  - Public coordinate, beach, report, conditions, tide, warning, and attribution models.
- Create: `Modules/WavesDataService/Sources/WavesDataService/Providers/BeachSearching.swift`
  - Provider protocol plus `MapKitBeachSearchClient`, including nearby and text search.
- Create: `Modules/WavesDataService/Sources/WavesDataService/Providers/MarineForecastProviding.swift`
  - Provider protocol plus `OpenMeteoMarineClient`, including batched summary requests.
- Create: `Modules/WavesDataService/Sources/WavesDataService/Providers/WeatherForecastProviding.swift`
  - Provider protocol plus `OpenMeteoWeatherClient`, including batched summary requests.
- Create: `Modules/WavesDataService/Sources/WavesDataService/Providers/TideProviding.swift`
  - Provider protocol plus `NOAACoopsTideClient`.
- Create: `Modules/WavesDataService/Sources/WavesDataService/Infrastructure/HTTPClient.swift`
  - Small URL-loading protocol and `URLSessionHTTPClient`.
- Create: `Modules/WavesDataService/Sources/WavesDataService/Infrastructure/DateParsing.swift`
  - Centralized parsing for NOAA GMT tide timestamps. Open-Meteo endpoints use `timeformat=unixtime`.
- Create: `Modules/WavesDataService/Sources/WavesDataService/Infrastructure/InMemorySurfReportCache.swift`
  - Short-lived report-only actor cache to reduce duplicate full-report calls when users tap around a map.
- Create: `Modules/WavesDataService/Sources/WavesDataService/Scoring/SurfScoreProvider.swift`
  - Conservative 0-100 scoring helper with tier labels, best-window derivation, and explicit low-confidence warnings.
- Create: `Modules/WavesDataService/Tests/WavesDataServiceTests/*.swift`
  - Swift Testing suites for URL construction, decoding, date parsing, station selection, aggregation, caching, and actor concurrency.
- Create: `Modules/WavesDataService/Tests/WavesDataServiceTests/Fixtures/*.json`
  - Small fixture responses copied from verified API shapes with values reduced to the fields tests need.
- Create: `Modules/WavesDataService/Tests/WavesDataServiceTests/FixtureLoading.swift`
  - Shared test-bundle fixture loader anchored by a `BundleToken` class.

## Task 1: Add Tuist Module Targets

**Files:**
- Modify: `Project.swift`

- [ ] **Step 1: Write the failing manifest expectation**

Run:

```bash
DEVELOPER_DIR="/Applications/Xcode-beta.app/Contents/Developer" tuist generate --no-open
```

Expected before this task: generated workspace has only `Waves` and `WavesTests`; no `WavesDataService` scheme/target exists.

- [ ] **Step 2: Add shared constants and new targets**

Modify `Project.swift` so the target list has this shape. Keep existing app settings intact unless the local Tuist API requires small syntax adjustments.

```swift
import ProjectDescription

let destinations: Destinations = [.iPhone, .iPad, .mac, .appleVision]
let deploymentTargets: DeploymentTargets = .multiplatform(
    iOS: "27.0",
    macOS: "26.5.1",
    visionOS: "27.0"
)

let baseAppSettings: SettingsDictionary = [
    "CODE_SIGN_STYLE": "Automatic",
    "CURRENT_PROJECT_VERSION": "1",
    "ENABLE_APP_SANDBOX": "YES",
    "ENABLE_PREVIEWS": "YES",
    "ENABLE_USER_SELECTED_FILES": "readonly",
    "INFOPLIST_KEY_UIApplicationSceneManifest_Generation[sdk=iphoneos*]": "YES",
    "INFOPLIST_KEY_UIApplicationSceneManifest_Generation[sdk=iphonesimulator*]": "YES",
    "INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents[sdk=iphoneos*]": "YES",
    "INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents[sdk=iphonesimulator*]": "YES",
    "INFOPLIST_KEY_UILaunchScreen_Generation[sdk=iphoneos*]": "YES",
    "INFOPLIST_KEY_UILaunchScreen_Generation[sdk=iphonesimulator*]": "YES",
    "INFOPLIST_KEY_UIStatusBarStyle[sdk=iphoneos*]": "UIStatusBarStyleDefault",
    "INFOPLIST_KEY_UIStatusBarStyle[sdk=iphonesimulator*]": "UIStatusBarStyleDefault",
    "INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad": "UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight",
    "INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone": "UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight",
    "LD_RUNPATH_SEARCH_PATHS": "@executable_path/Frameworks",
    "LD_RUNPATH_SEARCH_PATHS[sdk=macosx*]": "@executable_path/../Frameworks",
    "MARKETING_VERSION": "1.0",
    "REGISTER_APP_GROUPS": "YES",
    "SWIFT_APPROACHABLE_CONCURRENCY": "YES",
    "SWIFT_DEFAULT_ACTOR_ISOLATION": "MainActor",
    "SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY": "YES",
]

let serviceSettings: SettingsDictionary = [
    "SWIFT_APPROACHABLE_CONCURRENCY": "YES",
    "SWIFT_DEFAULT_ACTOR_ISOLATION": "nonisolated",
    "SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY": "YES",
]

let project = Project(
    name: "Waves",
    settings: .settings(
        configurations: [
            .debug(name: "Debug", xcconfig: "Config/Debug.xcconfig"),
            .release(name: "Release", xcconfig: "Config/Release.xcconfig"),
        ]
    ),
    targets: [
        .target(
            name: "Waves",
            destinations: destinations,
            product: .app,
            bundleId: "devplaceholder.$(PROJECT_UNIQUE_VALUE:identifier).$(PRODUCT_NAME:identifier)",
            deploymentTargets: deploymentTargets,
            infoPlist: .extendingDefault(with: [:]),
            sources: ["Waves/**"],
            dependencies: [.target(name: "WavesDataService")],
            settings: .settings(base: baseAppSettings)
        ),
        .target(
            name: "WavesTests",
            destinations: destinations,
            product: .unitTests,
            bundleId: "devplaceholder.$(PROJECT_UNIQUE_VALUE:identifier).$(PRODUCT_NAME:identifier)",
            deploymentTargets: deploymentTargets,
            sources: ["WavesTests/**"],
            dependencies: [.target(name: "Waves")]
        ),
        .target(
            name: "WavesDataService",
            destinations: destinations,
            product: .framework,
            bundleId: "devplaceholder.$(PROJECT_UNIQUE_VALUE:identifier).$(PRODUCT_NAME:identifier)",
            deploymentTargets: deploymentTargets,
            buildableFolders: ["Modules/WavesDataService/Sources"],
            settings: .settings(base: serviceSettings),
            metadata: .metadata(tags: [
                "tag:feature:surf-data",
                "tag:layer:data",
            ])
        ),
        .target(
            name: "WavesDataServiceTests",
            destinations: destinations,
            product: .unitTests,
            bundleId: "devplaceholder.$(PROJECT_UNIQUE_VALUE:identifier).$(PRODUCT_NAME:identifier)",
            deploymentTargets: deploymentTargets,
            sources: ["Modules/WavesDataService/Tests/WavesDataServiceTests/**/*.swift"],
            resources: ["Modules/WavesDataService/Tests/WavesDataServiceTests/Fixtures/**"],
            dependencies: [.target(name: "WavesDataService")],
            settings: .settings(base: serviceSettings)
        ),
    ]
)
```

- [ ] **Step 3: Generate**

Run:

```bash
DEVELOPER_DIR="/Applications/Xcode-beta.app/Contents/Developer" tuist generate --no-open
```

Expected: workspace generation succeeds and includes `WavesDataService`.

- [ ] **Step 4: Verify test fixture resource membership**

After generation, inspect the generated project or run the first fixture-loading test in Task 3. The `WavesDataServiceTests` target must copy JSON files from `Modules/WavesDataService/Tests/WavesDataServiceTests/Fixtures` into the test bundle. Keep `resources:` explicit on the test target; do not overlap those fixture paths with `buildableFolders`.

- [ ] **Step 5: Commit**

Run:

```bash
git add Project.swift
git commit -m "chore: add surf data service targets"
```

## Task 2: Define Public Models and Service Contract

**Files:**
- Create: `Modules/WavesDataService/Sources/WavesDataService/Public/SurfModels.swift`
- Create: `Modules/WavesDataService/Sources/WavesDataService/Public/SurfDataServing.swift`
- Test: `Modules/WavesDataService/Tests/WavesDataServiceTests/SurfModelTests.swift`

- [ ] **Step 1: Write model tests**

Create `SurfModelTests.swift`:

```swift
import Foundation
import Testing
@testable import WavesDataService

struct SurfModelTests {
    @Test func beachSummaryHasStableID() {
        let beach = BeachSummary(
            id: "mapkit:abc",
            name: "Cowell Beach",
            coordinate: SurfCoordinate(latitude: 36.9614, longitude: -122.0255),
            distanceMeters: 1200,
            locality: "Santa Cruz",
            source: .mapKit
        )

        #expect(beach.id == "mapkit:abc")
        #expect(beach.coordinate.latitude == 36.9614)
        #expect(beach.source == .mapKit)
    }

    @Test func reportCarriesAttributionAndWarnings() {
        let score = SurfScore(value: 78, tier: .good, confidence: .low)
        let report = SurfReport(
            location: SurfReportLocation(
                name: "Cowell Beach",
                coordinate: SurfCoordinate(latitude: 36.9614, longitude: -122.0255)
            ),
            fetchedAt: Date(timeIntervalSince1970: 1_788_200_000),
            current: SurfConditions.empty(at: Date(timeIntervalSince1970: 1_788_200_000)),
            hourly: [],
            score: score,
            bestWindow: nil,
            tide: nil,
            attribution: [.openMeteo],
            dataWarnings: [.tideUnavailable, .lowConfidenceSurfScore]
        )

        #expect(report.score == score)
        #expect(report.attribution == [.openMeteo])
        #expect(report.dataWarnings.contains(.lowConfidenceSurfScore))
    }

    @Test func summaryCarriesBeachScoreAndUVContext() {
        let summary = SurfSummary(
            beach: BeachSummary(
                id: "mapkit:abc",
                name: "Cowell Beach",
                coordinate: SurfCoordinate(latitude: 36.9614, longitude: -122.0255),
                distanceMeters: 1200,
                locality: "Santa Cruz",
                source: .mapKit
            ),
            fetchedAt: Date(timeIntervalSince1970: 1_788_200_000),
            current: SurfConditions.empty(at: Date(timeIntervalSince1970: 1_788_200_000)),
            waveHeightRange: WaveHeightRange(minFeet: 3, maxFeet: 5),
            score: SurfScore(value: 72, tier: .good, confidence: .low),
            attribution: [.openMeteo],
            dataWarnings: [.lowConfidenceSurfScore]
        )

        #expect(summary.score.value == 72)
        #expect(summary.waveHeightRange?.maxFeet == 5)
    }
}
```

- [ ] **Step 2: Run tests to verify failure**

Run:

```bash
DEVELOPER_DIR="/Applications/Xcode-beta.app/Contents/Developer" xcodebuild test -workspace Waves.xcworkspace -scheme WavesDataService -destination 'platform=macOS' -only-testing:WavesDataServiceTests/SurfModelTests
```

Expected: FAIL to build because model types do not exist.

- [ ] **Step 3: Add public models**

Create `SurfModels.swift`:

```swift
import Foundation

public struct SurfCoordinate: Codable, Equatable, Hashable, Sendable {
    public let latitude: Double
    public let longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }
}

public enum BeachSource: String, Codable, Equatable, Sendable {
    case mapKit
    case manualCoordinate
}

public struct BeachSummary: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let coordinate: SurfCoordinate
    public let distanceMeters: Double?
    public let locality: String?
    public let source: BeachSource

    public init(
        id: String,
        name: String,
        coordinate: SurfCoordinate,
        distanceMeters: Double?,
        locality: String?,
        source: BeachSource
    ) {
        self.id = id
        self.name = name
        self.coordinate = coordinate
        self.distanceMeters = distanceMeters
        self.locality = locality
        self.source = source
    }
}

public struct SurfReportLocation: Codable, Equatable, Sendable {
    public let name: String?
    public let coordinate: SurfCoordinate

    public init(name: String?, coordinate: SurfCoordinate) {
        self.name = name
        self.coordinate = coordinate
    }
}

public enum SurfForecastHorizon: Hashable, Sendable {
    case nextHours(Int)
    case today
}

public enum SpeedUnit: String, Codable, Equatable, Sendable {
    case milesPerHour
    case kilometersPerHour
}

public struct DirectedSpeed: Codable, Equatable, Sendable {
    public let speed: Double?
    public let unit: SpeedUnit
    public let directionDegrees: Double?

    public init(speed: Double?, unit: SpeedUnit, directionDegrees: Double?) {
        self.speed = speed
        self.unit = unit
        self.directionDegrees = directionDegrees
    }
}

public struct WaveComponent: Codable, Equatable, Sendable {
    public let heightFeet: Double?
    public let directionDegrees: Double?
    public let periodSeconds: Double?

    public init(heightFeet: Double?, directionDegrees: Double?, periodSeconds: Double?) {
        self.heightFeet = heightFeet
        self.directionDegrees = directionDegrees
        self.periodSeconds = periodSeconds
    }
}

public struct SurfConditions: Codable, Equatable, Sendable {
    public let time: Date
    public let wave: WaveComponent?
    public let primarySwell: WaveComponent?
    public let windWave: WaveComponent?
    public let seaSurfaceTemperatureCelsius: Double?
    public let oceanCurrent: DirectedSpeed?
    public let wind: DirectedSpeed?
    public let windGustMph: Double?
    public let airTemperatureFahrenheit: Double?
    public let apparentTemperatureFahrenheit: Double?
    public let precipitationProbability: Double?
    public let cloudCover: Double?
    public let visibilityMeters: Double?
    public let uvIndex: Double?
    public let weatherCode: Int?

    public init(
        time: Date,
        wave: WaveComponent?,
        primarySwell: WaveComponent?,
        windWave: WaveComponent?,
        seaSurfaceTemperatureCelsius: Double?,
        oceanCurrent: DirectedSpeed?,
        wind: DirectedSpeed?,
        windGustMph: Double?,
        airTemperatureFahrenheit: Double?,
        apparentTemperatureFahrenheit: Double?,
        precipitationProbability: Double?,
        cloudCover: Double?,
        visibilityMeters: Double?,
        uvIndex: Double?,
        weatherCode: Int?
    ) {
        self.time = time
        self.wave = wave
        self.primarySwell = primarySwell
        self.windWave = windWave
        self.seaSurfaceTemperatureCelsius = seaSurfaceTemperatureCelsius
        self.oceanCurrent = oceanCurrent
        self.wind = wind
        self.windGustMph = windGustMph
        self.airTemperatureFahrenheit = airTemperatureFahrenheit
        self.apparentTemperatureFahrenheit = apparentTemperatureFahrenheit
        self.precipitationProbability = precipitationProbability
        self.cloudCover = cloudCover
        self.visibilityMeters = visibilityMeters
        self.uvIndex = uvIndex
        self.weatherCode = weatherCode
    }

    public static func empty(at time: Date) -> SurfConditions {
        SurfConditions(
            time: time,
            wave: nil,
            primarySwell: nil,
            windWave: nil,
            seaSurfaceTemperatureCelsius: nil,
            oceanCurrent: nil,
            wind: nil,
            windGustMph: nil,
            airTemperatureFahrenheit: nil,
            apparentTemperatureFahrenheit: nil,
            precipitationProbability: nil,
            cloudCover: nil,
            visibilityMeters: nil,
            uvIndex: nil,
            weatherCode: nil
        )
    }
}

public struct SurfScore: Codable, Equatable, Sendable {
    public let value: Int
    public let tier: SurfScoreTier
    public let confidence: SurfScoreConfidence

    public init(value: Int, tier: SurfScoreTier, confidence: SurfScoreConfidence) {
        self.value = value
        self.tier = tier
        self.confidence = confidence
    }
}

public enum SurfScoreTier: String, Codable, Equatable, Sendable {
    case epic
    case good
    case fair
    case flat
}

public enum SurfScoreConfidence: String, Codable, Equatable, Sendable {
    case low
    case medium
}

public struct SurfBestWindow: Codable, Equatable, Sendable {
    public let start: Date
    public let end: Date

    public init(start: Date, end: Date) {
        self.start = start
        self.end = end
    }
}

public struct WaveHeightRange: Codable, Equatable, Sendable {
    public let minFeet: Double?
    public let maxFeet: Double?

    public init(minFeet: Double?, maxFeet: Double?) {
        self.minFeet = minFeet
        self.maxFeet = maxFeet
    }
}

public enum TideEventKind: String, Codable, Equatable, Sendable {
    case high
    case low
}

public struct TideEvent: Codable, Equatable, Sendable {
    public let time: Date
    public let heightFeet: Double
    public let kind: TideEventKind

    public init(time: Date, heightFeet: Double, kind: TideEventKind) {
        self.time = time
        self.heightFeet = heightFeet
        self.kind = kind
    }
}

public struct TideReport: Codable, Equatable, Sendable {
    public let stationID: String
    public let stationName: String?
    public let events: [TideEvent]
    public let readings: [TideReading]
    public let current: CurrentTide?

    public init(
        stationID: String,
        stationName: String?,
        events: [TideEvent],
        readings: [TideReading],
        current: CurrentTide?
    ) {
        self.stationID = stationID
        self.stationName = stationName
        self.events = events
        self.readings = readings
        self.current = current
    }
}

public struct TideReading: Codable, Equatable, Sendable {
    public let time: Date
    public let heightFeet: Double

    public init(time: Date, heightFeet: Double) {
        self.time = time
        self.heightFeet = heightFeet
    }
}

public struct CurrentTide: Codable, Equatable, Sendable {
    public let time: Date
    public let heightFeet: Double
    public let trend: TideTrend

    public init(time: Date, heightFeet: Double, trend: TideTrend) {
        self.time = time
        self.heightFeet = heightFeet
        self.trend = trend
    }
}

public enum TideTrend: String, Codable, Equatable, Sendable {
    case rising
    case falling
    case steady
}

public enum DataAttribution: String, Codable, Equatable, Sendable {
    case openMeteo
    case noaaCoops
    case mapKit
}

public enum SurfDataWarning: String, Codable, Equatable, Sendable {
    case tideUnavailable
    case lowConfidenceSurfScore
    case noaaStationTooFar
}

public struct SurfSummary: Codable, Equatable, Sendable {
    public let beach: BeachSummary
    public let fetchedAt: Date
    public let current: SurfConditions
    public let waveHeightRange: WaveHeightRange?
    public let score: SurfScore
    public let attribution: [DataAttribution]
    public let dataWarnings: [SurfDataWarning]

    public init(
        beach: BeachSummary,
        fetchedAt: Date,
        current: SurfConditions,
        waveHeightRange: WaveHeightRange?,
        score: SurfScore,
        attribution: [DataAttribution],
        dataWarnings: [SurfDataWarning]
    ) {
        self.beach = beach
        self.fetchedAt = fetchedAt
        self.current = current
        self.waveHeightRange = waveHeightRange
        self.score = score
        self.attribution = attribution
        self.dataWarnings = dataWarnings
    }
}

public struct SurfReport: Codable, Equatable, Sendable {
    public let location: SurfReportLocation
    public let fetchedAt: Date
    public let current: SurfConditions
    public let hourly: [SurfConditions]
    public let score: SurfScore
    public let bestWindow: SurfBestWindow?
    public let tide: TideReport?
    public let attribution: [DataAttribution]
    public let dataWarnings: [SurfDataWarning]

    public init(
        location: SurfReportLocation,
        fetchedAt: Date,
        current: SurfConditions,
        hourly: [SurfConditions],
        score: SurfScore,
        bestWindow: SurfBestWindow?,
        tide: TideReport?,
        attribution: [DataAttribution],
        dataWarnings: [SurfDataWarning]
    ) {
        self.location = location
        self.fetchedAt = fetchedAt
        self.current = current
        self.hourly = hourly
        self.score = score
        self.bestWindow = bestWindow
        self.tide = tide
        self.attribution = attribution
        self.dataWarnings = dataWarnings
    }
}
```

- [ ] **Step 4: Add service protocol and clock**

Create `SurfDataServing.swift`:

```swift
import Foundation

public protocol SurfDataServing: Sendable {
    func nearbyBeaches(
        near coordinate: SurfCoordinate,
        radiusMeters: Double,
        limit: Int
    ) async throws -> [BeachSummary]

    func searchBeaches(
        matching query: String,
        near coordinate: SurfCoordinate?,
        radiusMeters: Double?,
        limit: Int
    ) async throws -> [BeachSummary]

    func surfSummaries(
        for beaches: [BeachSummary],
        horizon: SurfForecastHorizon
    ) async throws -> [SurfSummary]

    func surfReport(
        for beach: BeachSummary,
        horizon: SurfForecastHorizon
    ) async throws -> SurfReport

    func surfReport(
        at coordinate: SurfCoordinate,
        named displayName: String?,
        horizon: SurfForecastHorizon
    ) async throws -> SurfReport
}

public protocol SurfClock: Sendable {
    func now() -> Date
}

public struct SystemSurfClock: SurfClock {
    public init() {}

    public func now() -> Date {
        Date()
    }
}
```

- [ ] **Step 5: Run tests**

Run:

```bash
DEVELOPER_DIR="/Applications/Xcode-beta.app/Contents/Developer" xcodebuild test -workspace Waves.xcworkspace -scheme WavesDataService -destination 'platform=macOS' -only-testing:WavesDataServiceTests/SurfModelTests
```

Expected: PASS.

- [ ] **Step 6: Commit**

Run:

```bash
git add Modules/WavesDataService/Sources Modules/WavesDataService/Tests
git commit -m "feat: define surf data service contract"
```

## Task 3: Add HTTP and Date Infrastructure

**Files:**
- Create: `Modules/WavesDataService/Sources/WavesDataService/Infrastructure/HTTPClient.swift`
- Create: `Modules/WavesDataService/Sources/WavesDataService/Infrastructure/DateParsing.swift`
- Create: `Modules/WavesDataService/Tests/WavesDataServiceTests/FixtureLoading.swift`
- Create: `Modules/WavesDataService/Tests/WavesDataServiceTests/Fixtures/fixture_probe.json`
- Test: `Modules/WavesDataService/Tests/WavesDataServiceTests/HTTPClientTests.swift`
- Test: `Modules/WavesDataService/Tests/WavesDataServiceTests/DateParsingTests.swift`
- Test: `Modules/WavesDataService/Tests/WavesDataServiceTests/FixtureLoadingTests.swift`

- [ ] **Step 1: Write tests**

Create tests that verify:

Create `fixture_probe.json`:

```json
{"ok":true}
```

```swift
import Foundation
import Testing
@testable import WavesDataService

struct DateParsingTests {
    @Test func parsesNOAAGMTDateTime() throws {
        let date = try SurfDateParser.noaaGMT.date(from: "2026-07-01 21:41")
        #expect(date == Date(timeIntervalSince1970: 1_782_942_060))
    }

    @Test func mapsOpenMeteoUnixTimeDirectly() {
        #expect(SurfDateParser.openMeteoUnixDate(1_782_932_400) == Date(timeIntervalSince1970: 1_782_932_400))
    }
}
```

Create `FixtureLoadingTests.swift`:

```swift
import Foundation
import Testing

struct FixtureLoadingTests {
    @Test func loadsJSONFixtureFromTestBundle() throws {
        let data = try fixtureData("fixture_probe")
        #expect(data.isEmpty == false)
    }
}
```

```swift
import Foundation
import Testing
@testable import WavesDataService

struct HTTPClientTests {
    @Test func fakeHTTPClientReturnsConfiguredData() async throws {
        let url = URL(string: "https://example.com/report.json")!
        let client = FakeHTTPClient(responses: [url: Data(#"{"ok":true}"#.utf8)])
        let data = try await client.data(from: url)
        #expect(String(decoding: data, as: UTF8.self) == #"{"ok":true}"#)
    }
}
```

Create `FixtureLoading.swift`:

```swift
import Foundation

final class BundleToken {}

enum FixtureError: Error, Equatable {
    case missing(String)
}

func fixtureData(_ name: String) throws -> Data {
    guard let url = Bundle(for: BundleToken.self).url(forResource: name, withExtension: "json") else {
        throw FixtureError.missing(name)
    }
    return try Data(contentsOf: url)
}
```

- [ ] **Step 2: Run tests to verify failure**

Run:

```bash
DEVELOPER_DIR="/Applications/Xcode-beta.app/Contents/Developer" xcodebuild test -workspace Waves.xcworkspace -scheme WavesDataService -destination 'platform=macOS' -only-testing:WavesDataServiceTests/DateParsingTests -only-testing:WavesDataServiceTests/HTTPClientTests -only-testing:WavesDataServiceTests/FixtureLoadingTests
```

Expected: FAIL to build because infrastructure types do not exist.

- [ ] **Step 3: Implement infrastructure**

Create `HTTPClient.swift`:

```swift
import Foundation

public protocol HTTPClient: Sendable {
    func data(from url: URL) async throws -> Data
}

public struct URLSessionHTTPClient: HTTPClient {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func data(from url: URL) async throws -> Data {
        let (data, response) = try await session.data(from: url)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw SurfDataServiceError.invalidResponse
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            throw SurfDataServiceError.httpStatus(httpResponse.statusCode)
        }
        return data
    }
}

public enum SurfDataServiceError: Error, Equatable {
    case invalidResponse
    case httpStatus(Int)
    case invalidURL
    case dateParsingFailed(String)
    case missingRequiredField(String)
}
```

Create a test-only fake in `HTTPClientTests.swift`:

```swift
struct FakeHTTPClient: HTTPClient {
    let responses: [URL: Data]

    func data(from url: URL) async throws -> Data {
        guard let data = responses[url] else {
            throw SurfDataServiceError.httpStatus(404)
        }
        return data
    }
}
```

Create `DateParsing.swift`:

```swift
import Foundation

enum SurfDateParser {
    static let noaaGMT = FixedZoneDateParser(
        format: "yyyy-MM-dd HH:mm",
        timeZone: TimeZone(secondsFromGMT: 0)!
    )

    static func openMeteoUnixDate(_ seconds: TimeInterval) -> Date {
        Date(timeIntervalSince1970: seconds)
    }
}

struct FixedZoneDateParser: Sendable {
    let format: String
    let timeZone: TimeZone

    func date(from value: String) throws -> Date {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = format

        guard let date = formatter.date(from: value) else {
            throw SurfDataServiceError.dateParsingFailed(value)
        }
        return date
    }
}
```

- [ ] **Step 4: Run tests**

Run:

```bash
DEVELOPER_DIR="/Applications/Xcode-beta.app/Contents/Developer" xcodebuild test -workspace Waves.xcworkspace -scheme WavesDataService -destination 'platform=macOS' -only-testing:WavesDataServiceTests/DateParsingTests -only-testing:WavesDataServiceTests/HTTPClientTests -only-testing:WavesDataServiceTests/FixtureLoadingTests
```

Expected: PASS.

- [ ] **Step 5: Commit**

Run:

```bash
git add Modules/WavesDataService
git commit -m "feat: add surf data infrastructure"
```

## Task 4: Implement Open-Meteo Marine Provider

**Files:**
- Create: `Modules/WavesDataService/Sources/WavesDataService/Providers/MarineForecastProviding.swift`
- Create: `Modules/WavesDataService/Sources/WavesDataService/Providers/OpenMeteoMarineClient.swift`
- Test: `Modules/WavesDataService/Tests/WavesDataServiceTests/OpenMeteoMarineClientTests.swift`
- Create: `Modules/WavesDataService/Tests/WavesDataServiceTests/Fixtures/open_meteo_marine_santa_cruz.json`

- [ ] **Step 1: Add fixture**

Create a compact fixture with current and two hourly rows:

```json
{
  "latitude": 36.958336,
  "longitude": -122.04166,
  "utc_offset_seconds": -25200,
  "timezone": "America/Los_Angeles",
  "current_units": {
    "time": "iso8601",
    "interval": "seconds",
    "wave_height": "ft",
    "wave_direction": "deg",
    "wave_period": "s",
    "swell_wave_height": "ft",
    "swell_wave_direction": "deg",
    "swell_wave_period": "s",
    "wind_wave_height": "ft",
    "wind_wave_direction": "deg",
    "wind_wave_period": "s",
    "sea_surface_temperature": "degC",
    "ocean_current_velocity": "km/h",
    "ocean_current_direction": "deg"
  },
  "current": {
    "time": 1782935100,
    "interval": 900,
    "wave_height": 5.774,
    "wave_direction": 289,
    "wave_period": 9.45,
    "swell_wave_height": 5.315,
    "swell_wave_direction": 297,
    "swell_wave_period": 7.0,
    "wind_wave_height": 0.262,
    "wind_wave_direction": 247,
    "wind_wave_period": 0.75,
    "sea_surface_temperature": 15.5,
    "ocean_current_velocity": 0.3,
    "ocean_current_direction": 315
  },
  "hourly": {
    "time": [1782932400, 1782936000],
    "wave_height": [5.774, 5.709],
    "wave_direction": [289, 288],
    "wave_period": [9.50, 9.45],
    "swell_wave_height": [5.381, 5.249],
    "swell_wave_direction": [297, 297],
    "swell_wave_period": [7.0, 7.0],
    "wind_wave_height": [0.131, 0.328],
    "wind_wave_direction": [248, 246],
    "wind_wave_period": [0.45, 1.10],
    "sea_surface_temperature": [15.5, 15.5],
    "ocean_current_velocity": [0.3, 0.2],
    "ocean_current_direction": [315, 270]
  }
}
```

- [ ] **Step 2: Write tests**

```swift
import Foundation
import Testing
@testable import WavesDataService

struct OpenMeteoMarineClientTests {
    @Test func buildsExpectedMarineURL() throws {
        let client = OpenMeteoMarineClient(httpClient: FakeHTTPClient(responses: [:]))
        let url = try client.url(
            coordinate: SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
            request: SurfForecastRequest(
                horizon: .nextHours(6),
                referenceDate: Date(timeIntervalSince1970: 1_782_932_400)
            )
        )
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)

        #expect(url.host == "marine-api.open-meteo.com")
        #expect(components?.query?.contains("cell_selection=sea") == true)
        #expect(components?.query?.contains("length_unit=imperial") == true)
        #expect(components?.query?.contains("timeformat=unixtime") == true)
        #expect(components?.query?.contains("forecast_hours=6") == true)
    }

    @Test func buildsTodayMarineURLWithPastHours() throws {
        let client = OpenMeteoMarineClient(httpClient: FakeHTTPClient(responses: [:]))
        let url = try client.url(
            coordinate: SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
            request: SurfForecastRequest(
                horizon: .today,
                referenceDate: Date(timeIntervalSince1970: 1_782_932_400)
            )
        )
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)

        #expect(components?.query?.contains("past_hours=24") == true)
        #expect(components?.query?.contains("forecast_hours=36") == true)
    }

    @Test func buildsBatchMarineURL() throws {
        let client = OpenMeteoMarineClient(httpClient: FakeHTTPClient(responses: [:]))
        let url = try client.url(
            coordinates: [
                SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
                SurfCoordinate(latitude: 37.7594, longitude: -122.5107),
            ],
            request: SurfForecastRequest(
                horizon: .nextHours(6),
                referenceDate: Date(timeIntervalSince1970: 1_782_932_400)
            )
        )
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let latitude = components?.queryItems?.first { $0.name == "latitude" }?.value
        let longitude = components?.queryItems?.first { $0.name == "longitude" }?.value

        #expect(latitude == "36.9516,37.7594")
        #expect(longitude == "-122.0269,-122.5107")
    }

    @Test func decodesMarineFixture() async throws {
        let url = try OpenMeteoMarineClient(httpClient: FakeHTTPClient(responses: [:])).url(
            coordinate: SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
            request: SurfForecastRequest(
                horizon: .nextHours(6),
                referenceDate: Date(timeIntervalSince1970: 1_782_932_400)
            )
        )
        let data = try fixtureData("open_meteo_marine_santa_cruz")
        let client = OpenMeteoMarineClient(httpClient: FakeHTTPClient(responses: [url: data]))

        let forecast = try await client.forecast(
            coordinate: SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
            request: SurfForecastRequest(
                horizon: .nextHours(6),
                referenceDate: Date(timeIntervalSince1970: 1_782_932_400)
            )
        )

        #expect(forecast.current.wave?.heightFeet == 5.774)
        #expect(forecast.current.primarySwell?.directionDegrees == 297)
        #expect(forecast.current.oceanCurrent?.unit == .kilometersPerHour)
        #expect(forecast.hourly.count == 2)
    }
}
```

- [ ] **Step 3: Run tests to verify failure**

Run:

```bash
DEVELOPER_DIR="/Applications/Xcode-beta.app/Contents/Developer" xcodebuild test -workspace Waves.xcworkspace -scheme WavesDataService -destination 'platform=macOS' -only-testing:WavesDataServiceTests/OpenMeteoMarineClientTests
```

Expected: FAIL to build because provider does not exist.

- [ ] **Step 4: Implement provider**

Create protocol:

```swift
public protocol MarineForecastProviding: Sendable {
    func forecast(coordinate: SurfCoordinate, request: SurfForecastRequest) async throws -> MarineForecast
    func forecasts(coordinates: [SurfCoordinate], request: SurfForecastRequest) async throws -> [SurfCoordinate: MarineForecast]
}

public struct SurfForecastRequest: Hashable, Sendable {
    public let horizon: SurfForecastHorizon
    public let referenceDate: Date

    public init(horizon: SurfForecastHorizon, referenceDate: Date) {
        self.horizon = horizon
        self.referenceDate = referenceDate
    }
}

public struct MarineForecast: Equatable, Sendable {
    public let current: SurfConditions
    public let hourly: [SurfConditions]
    public let timezoneIdentifier: String?
}
```

Implement `OpenMeteoMarineClient` with:

```swift
public struct OpenMeteoMarineClient: MarineForecastProviding {
    private let httpClient: any HTTPClient
    private let decoder: JSONDecoder

    public init(httpClient: any HTTPClient = URLSessionHTTPClient()) {
        self.httpClient = httpClient
        self.decoder = JSONDecoder()
    }

    func url(coordinate: SurfCoordinate, request: SurfForecastRequest) throws -> URL {
        try url(coordinates: [coordinate], request: request)
    }

    func url(coordinates: [SurfCoordinate], request: SurfForecastRequest) throws -> URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "marine-api.open-meteo.com"
        components.path = "/v1/marine"
        components.queryItems = [
            URLQueryItem(name: "latitude", value: coordinates.map { String($0.latitude) }.joined(separator: ",")),
            URLQueryItem(name: "longitude", value: coordinates.map { String($0.longitude) }.joined(separator: ",")),
            URLQueryItem(name: "current", value: Self.marineVariables),
            URLQueryItem(name: "hourly", value: Self.marineVariables),
            URLQueryItem(name: "timezone", value: "auto"),
            URLQueryItem(name: "timeformat", value: "unixtime"),
            URLQueryItem(name: "length_unit", value: "imperial"),
            URLQueryItem(name: "cell_selection", value: "sea"),
        ] + request.openMeteoQueryItems
        guard let url = components.url else {
            throw SurfDataServiceError.invalidURL
        }
        return url
    }

    public func forecast(coordinate: SurfCoordinate, request: SurfForecastRequest) async throws -> MarineForecast {
        let data = try await httpClient.data(from: try url(coordinate: coordinate, request: request))
        let response = try decoder.decode(OpenMeteoMarineResponse.self, from: data)
        return try response.toMarineForecast(filteredBy: request)
    }

    public func forecasts(coordinates: [SurfCoordinate], request: SurfForecastRequest) async throws -> [SurfCoordinate: MarineForecast] {
        let data = try await httpClient.data(from: try url(coordinates: coordinates, request: request))
        let responses = try decoder.decode(OpenMeteoMarineEnvelope.self, from: data).responses
        let pairs = try zip(coordinates, responses).map { coordinate, response in
            (coordinate, try response.toMarineForecast(filteredBy: request))
        }
        return Dictionary(pairs, uniquingKeysWith: { existing, _ in existing })
    }

    private static let marineVariables = [
        "wave_height",
        "wave_direction",
        "wave_period",
        "swell_wave_height",
        "swell_wave_direction",
        "swell_wave_period",
        "wind_wave_height",
        "wind_wave_direction",
        "wind_wave_period",
        "sea_surface_temperature",
        "ocean_current_velocity",
        "ocean_current_direction",
    ].joined(separator: ",")
}
```

`SurfForecastRequest.openMeteoQueryItems` must map `.nextHours(n)` to `forecast_hours=min(max(n, 1), 72)`. It must map `.today` to `past_hours=24` and `forecast_hours=36`, then `toMarineForecast(filteredBy:)` must filter hourly rows to the calendar day containing `referenceDate` in the response's `timezone`. Decode `current.time` and `hourly.time` as Unix epoch seconds because the request uses `timeformat=unixtime`. Map ocean current velocity to `DirectedSpeed(unit: .kilometersPerHour)`; do not convert it to mph in v1 because the response unit is explicit and the public model carries units. `OpenMeteoMarineEnvelope` should decode both the single-location object shape and the multi-location array shape because Open-Meteo switches response shape when latitude/longitude are comma-separated. Use `Dictionary(_:uniquingKeysWith:)` for batch results so two beaches with the same exact coordinate reuse the first decoded forecast instead of crashing.

- [ ] **Step 5: Run tests**

Run:

```bash
DEVELOPER_DIR="/Applications/Xcode-beta.app/Contents/Developer" xcodebuild test -workspace Waves.xcworkspace -scheme WavesDataService -destination 'platform=macOS' -only-testing:WavesDataServiceTests/OpenMeteoMarineClientTests
```

Expected: PASS.

- [ ] **Step 6: Commit**

Run:

```bash
git add Modules/WavesDataService
git commit -m "feat: add open-meteo marine provider"
```

## Task 5: Implement Open-Meteo Weather Provider

**Files:**
- Create: `Modules/WavesDataService/Sources/WavesDataService/Providers/WeatherForecastProviding.swift`
- Create: `Modules/WavesDataService/Sources/WavesDataService/Providers/OpenMeteoWeatherClient.swift`
- Test: `Modules/WavesDataService/Tests/WavesDataServiceTests/OpenMeteoWeatherClientTests.swift`
- Create: `Modules/WavesDataService/Tests/WavesDataServiceTests/Fixtures/open_meteo_weather_santa_cruz.json`

- [ ] **Step 1: Write tests**

Verify URL construction includes:

```swift
#expect(components?.query?.contains("temperature_unit=fahrenheit") == true)
#expect(components?.query?.contains("wind_speed_unit=mph") == true)
#expect(components?.query?.contains("precipitation_unit=inch") == true)
#expect(components?.query?.contains("timeformat=unixtime") == true)
#expect(components?.query?.contains("forecast_hours=24") == true)
let current = components?.queryItems?.first { $0.name == "current" }?.value
#expect(current?.split(separator: ",").contains("uv_index") == true)
```

Add a second URL test for `.today` that expects `past_hours=24` and `forecast_hours=36`, and a batch URL test that expects comma-separated latitude and longitude query values.

Verify fixture mapping:

```swift
#expect(forecast.current.wind?.speed == 12.4)
#expect(forecast.current.wind?.unit == .milesPerHour)
#expect(forecast.current.uvIndex == 6.1)
#expect(forecast.hourly.first?.precipitationProbability == 20)
#expect(forecast.hourly.first?.uvIndex == 6.1)
```

- [ ] **Step 2: Run tests to verify failure**

Run:

```bash
DEVELOPER_DIR="/Applications/Xcode-beta.app/Contents/Developer" xcodebuild test -workspace Waves.xcworkspace -scheme WavesDataService -destination 'platform=macOS' -only-testing:WavesDataServiceTests/OpenMeteoWeatherClientTests
```

Expected: FAIL to build because provider does not exist.

- [ ] **Step 3: Implement provider**

Create protocol:

```swift
public protocol WeatherForecastProviding: Sendable {
    func forecast(coordinate: SurfCoordinate, request: SurfForecastRequest) async throws -> WeatherForecast
    func forecasts(coordinates: [SurfCoordinate], request: SurfForecastRequest) async throws -> [SurfCoordinate: WeatherForecast]
}

public struct WeatherForecast: Equatable, Sendable {
    public let current: SurfConditions
    public let hourly: [SurfConditions]
    public let attribution: [DataAttribution]
    public let timezoneIdentifier: String?
}
```

Implement `OpenMeteoWeatherClient` with the verified endpoint and map:

- Include `timeformat=unixtime` in the request and decode all response timestamps as Unix epoch seconds.
- Use this exact `current` variable list: `temperature_2m,apparent_temperature,precipitation,weather_code,cloud_cover,wind_speed_10m,wind_direction_10m,wind_gusts_10m,uv_index`.
- Use this exact `hourly` variable list: `temperature_2m,precipitation_probability,weather_code,cloud_cover,visibility,wind_speed_10m,wind_direction_10m,wind_gusts_10m,uv_index`.
- Reuse `SurfForecastRequest.openMeteoQueryItems`: `.nextHours(n)` maps to `forecast_hours=1...72`; `.today` maps to `past_hours=24&forecast_hours=36` and filters hourly rows to the local response day for `referenceDate`.
- Implement `forecasts(coordinates:request:)` using comma-separated latitude/longitude, decoding either the single-location object or multi-location array response shape. Use `Dictionary(_:uniquingKeysWith:)` for batch results so duplicate exact coordinates reuse the first decoded forecast instead of crashing.
- `temperature_2m` -> `airTemperatureFahrenheit`
- `apparent_temperature` -> `apparentTemperatureFahrenheit`
- `precipitation_probability` -> `precipitationProbability`
- `weather_code` -> `weatherCode`
- `cloud_cover` -> `cloudCover`
- `visibility` -> `visibilityMeters`
- `wind_speed_10m` and `wind_direction_10m` -> `DirectedSpeed(unit: .milesPerHour)`
- `wind_gusts_10m` -> `windGustMph`
- Include `uv_index` in both `current` and `hourly` request variables, and map both to `uvIndex`; this replaces the unsupported prototype crowd chip. Do not rely on nearest-hour backfill for summary UV unless Open-Meteo removes current UV support later.

- [ ] **Step 4: Run tests**

Run:

```bash
DEVELOPER_DIR="/Applications/Xcode-beta.app/Contents/Developer" xcodebuild test -workspace Waves.xcworkspace -scheme WavesDataService -destination 'platform=macOS' -only-testing:WavesDataServiceTests/OpenMeteoWeatherClientTests
```

Expected: PASS.

- [ ] **Step 5: Commit**

Run:

```bash
git add Modules/WavesDataService
git commit -m "feat: add open-meteo weather provider"
```

## Task 6: Implement NOAA CO-OPS Tide Provider

**Files:**
- Create: `Modules/WavesDataService/Sources/WavesDataService/Providers/TideProviding.swift`
- Create: `Modules/WavesDataService/Sources/WavesDataService/Providers/NOAACoopsTideClient.swift`
- Test: `Modules/WavesDataService/Tests/WavesDataServiceTests/NOAACoopsTideClientTests.swift`
- Create: `Modules/WavesDataService/Tests/WavesDataServiceTests/Fixtures/noaa_coops_stations.json`
- Create: `Modules/WavesDataService/Tests/WavesDataServiceTests/Fixtures/noaa_coops_tide_events.json`
- Create: `Modules/WavesDataService/Tests/WavesDataServiceTests/Fixtures/noaa_coops_tide_readings.json`

- [ ] **Step 1: Write station selection tests**

Use a fixture containing `9414290` San Francisco and at least one farther station. Verify Santa Cruz chooses San Francisco only when the maximum station distance allows it.

```swift
#expect(try selector.nearestStation(to: santaCruz, maximumDistanceMeters: 150_000)?.id == "9414290")
#expect(try selector.nearestStation(to: santaCruz, maximumDistanceMeters: 10_000) == nil)
```

- [ ] **Step 2: Write prediction decode tests**

Use a compact hi/lo fixture copied from the verified NOAA shape:

```json
{
  "predictions": [
    {"t": "2026-07-01 07:10", "v": "5.987", "type": "H"},
    {"t": "2026-07-01 14:13", "v": "-0.692", "type": "L"}
  ]
}
```

Use a compact hourly fixture copied from the same NOAA shape, but without `type`:

```json
{
  "predictions": [
    {"t": "2026-07-01 20:00", "v": "4.500"},
    {"t": "2026-07-01 21:00", "v": "4.800"},
    {"t": "2026-07-01 22:00", "v": "5.100"}
  ]
}
```

Assert both event labels and tide-curve fields:

```swift
let queryDate = Date(timeIntervalSince1970: 1_782_941_400) // 2026-07-01 21:30:00 GMT
let report = try await client.tideReport(
    coordinate: SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
    date: queryDate
)

#expect(report?.stationID == "9414290")
#expect(report?.events.count == 2)
#expect(report?.events.first?.kind == .high)
#expect(report?.events.first?.heightFeet == 5.987)
#expect(report?.events.first?.time == Date(timeIntervalSince1970: 1_782_889_800))
#expect(report?.readings.count == 3)
#expect(report?.current?.heightFeet == 4.95)
#expect(report?.current?.trend == .rising)
```

- [ ] **Step 3: Run tests to verify failure**

Run:

```bash
DEVELOPER_DIR="/Applications/Xcode-beta.app/Contents/Developer" xcodebuild test -workspace Waves.xcworkspace -scheme WavesDataService -destination 'platform=macOS' -only-testing:WavesDataServiceTests/NOAACoopsTideClientTests
```

Expected: FAIL to build because provider does not exist.

- [ ] **Step 4: Implement provider**

Create protocol:

```swift
public protocol TideProviding: Sendable {
    func tideReport(coordinate: SurfCoordinate, date: Date) async throws -> TideReport?
}
```

Implement:

- Fetch station metadata from `https://api.tidesandcurrents.noaa.gov/mdapi/prod/webapi/stations.json?type=tidepredictions`.
- Decode station `id`, `name`, `lat`, and `lng`.
- Cache station list in the provider actor for the process lifetime.
- Compute nearest station with `CLLocation.distance(from:)`.
- Reject stations farther than `150_000` meters in v1.
- Fetch two prediction payloads after station selection:
  - Events: `product=predictions`, `datum=MLLW`, `time_zone=gmt`, `units=english`, `interval=hilo`, `format=json`, and `application=WavesApp`.
  - Hourly readings: same query, but `interval=h`.
- Derive query time from `tideReport(coordinate:date:)` using `begin_date=yyyyMMdd` in GMT and `range=48`, so the passed date controls the tide window.
- Parse NOAA `t` values with `SurfDateParser.noaaGMT`.
- Parse NOAA `H` as `.high` and `L` as `.low`.
- Build `TideReport.events` from the hi/lo response and `TideReport.readings` from the hourly response.
- Derive `TideReport.current` by linearly interpolating between the nearest bracketing hourly readings for the passed `date`. Use `.rising` when the later reading is more than `0.05` feet above the earlier reading, `.falling` when it is more than `0.05` feet below, and `.steady` otherwise.
- Return `nil` for no nearby station, no prediction readings, or NOAA station responses outside the U.S. coverage path. If hourly readings exist but hi/lo events are missing, return the report with empty `events`; the curve is more important for the prototype's tide card than the labels.

- [ ] **Step 5: Run tests**

Run:

```bash
DEVELOPER_DIR="/Applications/Xcode-beta.app/Contents/Developer" xcodebuild test -workspace Waves.xcworkspace -scheme WavesDataService -destination 'platform=macOS' -only-testing:WavesDataServiceTests/NOAACoopsTideClientTests
```

Expected: PASS.

- [ ] **Step 6: Commit**

Run:

```bash
git add Modules/WavesDataService
git commit -m "feat: add noaa tide provider"
```

## Task 7: Implement MapKit Beach Search Provider

**Files:**
- Create: `Modules/WavesDataService/Sources/WavesDataService/Providers/BeachSearching.swift`
- Create: `Modules/WavesDataService/Sources/WavesDataService/Providers/MapKitBeachSearchClient.swift`
- Test: `Modules/WavesDataService/Tests/WavesDataServiceTests/BeachSearchMappingTests.swift`

- [ ] **Step 1: Write mapping and query-building tests around pure helpers**

Test the pure ID/name/coordinate mapping separately from live MapKit:

```swift
@Test func mapsSearchResultIntoBeachSummary() {
    let summary = MapKitBeachSearchMapper.summary(
        identifier: "I123",
        name: "Ocean Beach",
        latitude: 37.7594,
        longitude: -122.5107,
        locality: "San Francisco",
        distanceMeters: 340
    )

    #expect(summary.id == "mapkit:I123")
    #expect(summary.name == "Ocean Beach")
    #expect(summary.source == .mapKit)
}
```

Add a small pure helper for request configuration and test the text-search path without starting a live `MKLocalSearch`:

```swift
@Test func textSearchUsesUserQueryAndOptionalRegion() {
    let configuration = MapKitBeachSearchRequestConfiguration.textSearch(
        query: "Santa Cruz",
        near: SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
        radiusMeters: 25_000
    )

    #expect(configuration.naturalLanguageQuery == "Santa Cruz beach")
    #expect(configuration.radiusMeters == 25_000)
}
```

- [ ] **Step 2: Run tests to verify failure**

Run:

```bash
DEVELOPER_DIR="/Applications/Xcode-beta.app/Contents/Developer" xcodebuild test -workspace Waves.xcworkspace -scheme WavesDataService -destination 'platform=macOS' -only-testing:WavesDataServiceTests/BeachSearchMappingTests
```

Expected: FAIL to build because mapper/provider does not exist.

- [ ] **Step 3: Implement provider**

Create protocol:

```swift
public protocol BeachSearching: Sendable {
    func beaches(near coordinate: SurfCoordinate, radiusMeters: Double, limit: Int) async throws -> [BeachSummary]
    func searchBeaches(matching query: String, near coordinate: SurfCoordinate?, radiusMeters: Double?, limit: Int) async throws -> [BeachSummary]
}
```

Implement MapKit search:

```swift
import CoreLocation
import MapKit

public struct MapKitBeachSearchClient: BeachSearching {
    public init() {}

    public func beaches(near coordinate: SurfCoordinate, radiusMeters: Double, limit: Int) async throws -> [BeachSummary] {
        try await performSearch(
            configuration: .nearbyBeachSearch(near: coordinate, radiusMeters: radiusMeters),
            origin: coordinate,
            radiusMeters: radiusMeters,
            limit: limit
        )
    }

    public func searchBeaches(matching query: String, near coordinate: SurfCoordinate?, radiusMeters: Double?, limit: Int) async throws -> [BeachSummary] {
        try await performSearch(
            configuration: .textSearch(query: query, near: coordinate, radiusMeters: radiusMeters),
            origin: coordinate,
            radiusMeters: radiusMeters,
            limit: limit
        )
    }

    private func performSearch(
        configuration: MapKitBeachSearchRequestConfiguration,
        origin: SurfCoordinate?,
        radiusMeters: Double?,
        limit: Int
    ) async throws -> [BeachSummary] {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = configuration.naturalLanguageQuery
        if let region = configuration.region {
            request.region = region
        }
        request.resultTypes = [.physicalFeature, .pointOfInterest]

        let response = try await MKLocalSearch(request: request).start()
        let originLocation = origin.map { CLLocation(latitude: $0.latitude, longitude: $0.longitude) }

        return response.mapItems
            .compactMap { item in
                guard let name = item.name else { return nil }
                let itemLocation = CLLocation(
                    latitude: item.placemark.coordinate.latitude,
                    longitude: item.placemark.coordinate.longitude
                )
                let distance = originLocation?.distance(from: itemLocation)
                if let distance, let radiusMeters, distance > radiusMeters {
                    return nil
                }
                return MapKitBeachSearchMapper.summary(
                    identifier: item.identifier?.rawValue ?? "\(item.placemark.coordinate.latitude),\(item.placemark.coordinate.longitude),\(name)",
                    name: name,
                    latitude: item.placemark.coordinate.latitude,
                    longitude: item.placemark.coordinate.longitude,
                    locality: item.placemark.locality,
                    distanceMeters: distance
                )
            }
            .sorted { ($0.distanceMeters ?? .greatestFiniteMagnitude) < ($1.distanceMeters ?? .greatestFiniteMagnitude) }
            .prefix(limit)
            .map { $0 }
    }
}

struct MapKitBeachSearchRequestConfiguration {
    let naturalLanguageQuery: String
    let region: MKCoordinateRegion?
    let radiusMeters: Double?

    static func nearbyBeachSearch(near coordinate: SurfCoordinate, radiusMeters: Double) -> MapKitBeachSearchRequestConfiguration {
        let center = CLLocationCoordinate2D(latitude: coordinate.latitude, longitude: coordinate.longitude)
        return MapKitBeachSearchRequestConfiguration(
            naturalLanguageQuery: "beach",
            region: MKCoordinateRegion(center: center, latitudinalMeters: radiusMeters * 2, longitudinalMeters: radiusMeters * 2),
            radiusMeters: radiusMeters
        )
    }

    static func textSearch(query: String, near coordinate: SurfCoordinate?, radiusMeters: Double?) -> MapKitBeachSearchRequestConfiguration {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let searchText = trimmed.localizedCaseInsensitiveContains("beach") ? trimmed : "\(trimmed) beach"
        let region = coordinate.flatMap { coordinate -> MKCoordinateRegion? in
            guard let radiusMeters else { return nil }
            let center = CLLocationCoordinate2D(latitude: coordinate.latitude, longitude: coordinate.longitude)
            return MKCoordinateRegion(center: center, latitudinalMeters: radiusMeters * 2, longitudinalMeters: radiusMeters * 2)
        }
        return MapKitBeachSearchRequestConfiguration(
            naturalLanguageQuery: searchText,
            region: region,
            radiusMeters: radiusMeters
        )
    }
}

enum MapKitBeachSearchMapper {
    static func summary(
        identifier: String,
        name: String,
        latitude: Double,
        longitude: Double,
        locality: String?,
        distanceMeters: Double?
    ) -> BeachSummary {
        BeachSummary(
            id: "mapkit:\(identifier)",
            name: name,
            coordinate: SurfCoordinate(latitude: latitude, longitude: longitude),
            distanceMeters: distanceMeters,
            locality: locality,
            source: .mapKit
        )
    }
}
```

Clamp the caller's `limit` in the actor, not in the provider. Reject empty text queries in the actor before calling MapKit; returning `[]` is better than asking MapKit for every nearby beach-like place with no user intent.

- [ ] **Step 4: Run tests**

Run:

```bash
DEVELOPER_DIR="/Applications/Xcode-beta.app/Contents/Developer" xcodebuild test -workspace Waves.xcworkspace -scheme WavesDataService -destination 'platform=macOS' -only-testing:WavesDataServiceTests/BeachSearchMappingTests
```

Expected: PASS.

- [ ] **Step 5: Commit**

Run:

```bash
git add Modules/WavesDataService
git commit -m "feat: add mapkit beach search provider"
```

## Task 8: Implement Aggregating Actor and Cache

**Files:**
- Modify: `Modules/WavesDataService/Sources/WavesDataService/Public/SurfDataServing.swift`
- Create: `Modules/WavesDataService/Sources/WavesDataService/Infrastructure/InMemorySurfReportCache.swift`
- Create: `Modules/WavesDataService/Sources/WavesDataService/Scoring/SurfScoreProvider.swift`
- Test: `Modules/WavesDataService/Tests/WavesDataServiceTests/SurfDataServiceTests.swift`
- Test: `Modules/WavesDataService/Tests/WavesDataServiceTests/SurfScoreProviderTests.swift`

- [ ] **Step 1: Write aggregation tests**

Use fake providers to assert:

- `nearbyBeaches` delegates to `BeachSearching`.
- `searchBeaches(matching:)` delegates to `BeachSearching` and returns `[]` for empty trimmed queries.
- `surfSummaries(for:horizon:)` uses provider batch APIs and does not request tides.
- `surfReport(for:)` fetches marine and weather concurrently.
- NOAA tide failure returns a report with `.tideUnavailable` instead of failing the whole report.
- Reports and summaries carry a 0-100 `SurfScore`, tier, and `.lowConfidenceSurfScore`.
- Reports carry a `bestWindow` derived from hourly scores when at least two scored hours exist.
- Repeated calls within cache TTL do not hit providers twice.

Test shape:

```swift
@Test func reportCombinesMarineWeatherAndTide() async throws {
    let beach = BeachSummary(
        id: "mapkit:I123",
        name: "Ocean Beach",
        coordinate: SurfCoordinate(latitude: 37.7594, longitude: -122.5107),
        distanceMeters: nil,
        locality: "San Francisco",
        source: .mapKit
    )
    let service = SurfDataService(
        beachSearch: FakeBeachSearch(beaches: [beach]),
        marineProvider: FakeMarineProvider.sample,
        weatherProvider: FakeWeatherProvider.sample,
        tideProvider: FakeTideProvider.sample,
        clock: FixedSurfClock(date: Date(timeIntervalSince1970: 1_788_200_000))
    )

    let report = try await service.surfReport(for: beach, horizon: .nextHours(24))

    #expect(report.location.name == "Ocean Beach")
    #expect(report.current.wave?.heightFeet == 4.2)
    #expect(report.current.wind?.speed == 8)
    #expect(report.score.value > 0)
    #expect(report.score.tier == .fair)
    #expect(report.bestWindow != nil)
    #expect(report.tide?.events.count == 2)
    #expect(report.attribution.contains(.openMeteo))
    #expect(report.attribution.contains(.noaaCoops))
}

@Test func summariesUseBatchProvidersAndIncludeUV() async throws {
    let beaches = [
        BeachSummary(
            id: "mapkit:I123",
            name: "Ocean Beach",
            coordinate: SurfCoordinate(latitude: 37.7594, longitude: -122.5107),
            distanceMeters: nil,
            locality: "San Francisco",
            source: .mapKit
        )
    ]
    let service = SurfDataService(
        beachSearch: FakeBeachSearch(beaches: beaches),
        marineProvider: FakeMarineProvider.sample,
        weatherProvider: FakeWeatherProvider.sample,
        tideProvider: FakeTideProvider.sample,
        clock: FixedSurfClock(date: Date(timeIntervalSince1970: 1_788_200_000))
    )

    let summaries = try await service.surfSummaries(for: beaches, horizon: .today)

    #expect(summaries.count == 1)
    #expect(summaries[0].current.uvIndex == 6.1)
    #expect(summaries[0].waveHeightRange?.maxFeet == 4.8)
    #expect(summaries[0].score.value > 0)
}
```

Use counter-based fake providers in the real test file to assert `surfSummaries(for:horizon:)` calls the marine and weather batch methods once each and never calls `TideProviding`.

- [ ] **Step 2: Run tests to verify failure**

Run:

```bash
DEVELOPER_DIR="/Applications/Xcode-beta.app/Contents/Developer" xcodebuild test -workspace Waves.xcworkspace -scheme WavesDataService -destination 'platform=macOS' -only-testing:WavesDataServiceTests/SurfDataServiceTests -only-testing:WavesDataServiceTests/SurfScoreProviderTests
```

Expected: FAIL to build because actor/cache/scoring do not exist.

- [ ] **Step 3: Implement actor**

Implementation rules:

- Clamp `limit` to `1...50`.
- Clamp `radiusMeters` to `500...100_000`.
- Convert `.nextHours(Int)` to `1...72` forecast hours for initial app use.
- Convert `.today` to the Open-Meteo `past_hours=24&forecast_hours=36` request window and filter provider hourly arrays to the response-local calendar day.
- Use `async let` for marine, weather, and tide.
- Let marine failures fail the report because surf data is the core payload.
- Let weather failures fail the report because v1 has exactly one weather provider.
- Treat tide failures as optional warnings.
- Merge hourly marine and weather points by exact `Date`; if no exact match exists, merge nearest weather within 30 minutes.
- Implement `surfSummaries(for:horizon:)` with batched marine and weather provider calls. Do not fetch NOAA tides for summaries; the list/map needs fast score, wave range, UV, wind, and attribution, not station-specific tide detail.
- Derive `SurfSummary.waveHeightRange` from non-nil `hourly.map(\.wave?.heightFeet)` values after horizon filtering. Use the minimum and maximum over the returned hourly points; set `waveHeightRange` to `nil` when no hourly wave heights are available.
- Generate `SurfScore` for current conditions and hourly conditions with `SurfScoreProvider`. Use tier thresholds `>=80 epic`, `>=65 good`, `>=45 fair`, otherwise `flat`, matching the prototype's `rate()` threshold for the headline tier.
- Score inputs are wave height, swell period, and wind speed/gust. Do not pretend to know offshore/onshore wind without beach orientation; set `confidence: .low` and add `.lowConfidenceSurfScore`.
- Derive `SurfBestWindow` inside `SurfScoreProvider` by picking the best contiguous two-hour or three-hour span from hourly scored conditions. Return `nil` when fewer than two hourly scores can be computed.
- Keep UV as ordinary weather context on `SurfConditions.uvIndex`; do not add a crowd field or fake crowd derivation.

- [ ] **Step 4: Implement cache**

Cache key:

```swift
struct SurfReportCacheKey: Hashable, Sendable {
    let beachID: String?
    let roundedLatitudeThousandths: Int
    let roundedLongitudeThousandths: Int
    let horizon: SurfForecastHorizon
}
```

Use `BeachSummary.id` when `surfReport(for:)` is called. For raw map coordinates, round latitude and longitude to three decimal places before multiplying into the integer fields. Three decimals is roughly 110 meters of latitude, which is coarse enough to catch repeated taps around the same surf spot while still keeping distinct nearby beaches separate. Store completed reports with a 10-minute TTL and store in-flight `Task<SurfReport, Error>` values so concurrent duplicate requests coalesce instead of firing duplicate network calls.

Do not cache `surfSummaries(for:horizon:)` in v1. Summary calls are already batched and lower-cost than full reports, and caching arbitrary beach arrays creates noisy invalidation/key-order questions. Let the UI debounce list refreshes; add a separate summary cache later only if profiling shows repeated identical summary calls are a real problem.

- [ ] **Step 5: Run tests**

Run:

```bash
DEVELOPER_DIR="/Applications/Xcode-beta.app/Contents/Developer" xcodebuild test -workspace Waves.xcworkspace -scheme WavesDataService -destination 'platform=macOS' -only-testing:WavesDataServiceTests/SurfDataServiceTests -only-testing:WavesDataServiceTests/SurfScoreProviderTests
```

Expected: PASS.

- [ ] **Step 6: Commit**

Run:

```bash
git add Modules/WavesDataService
git commit -m "feat: aggregate surf reports"
```

## Task 9: Add Module-Level Verification and App Compile Integration

**Files:**
- Modify: `Waves/ContentView.swift` only if a compile-only import smoke test is useful.
- Test: existing test targets.

- [ ] **Step 1: Run focused data-service tests**

Run:

```bash
DEVELOPER_DIR="/Applications/Xcode-beta.app/Contents/Developer" xcodebuild test -workspace Waves.xcworkspace -scheme WavesDataService -destination 'platform=macOS'
```

Expected: PASS.

- [ ] **Step 2: Run app tests**

Run:

```bash
make test
```

Expected: PASS on the default macOS destination.

- [ ] **Step 3: Run an optional live smoke check outside unit tests**

Add a temporary local Swift snippet or use a debugger expression to call:

```swift
let service = SurfDataService(
    beachSearch: MapKitBeachSearchClient(),
    marineProvider: OpenMeteoMarineClient(),
    weatherProvider: OpenMeteoWeatherClient(),
    tideProvider: NOAACoopsTideClient()
)
let report = try await service.surfReport(
    at: SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
    named: "Santa Cruz",
    horizon: .nextHours(6)
)
```

Expected: report has non-empty marine conditions and Open-Meteo attribution. Tide may be nil if the station-distance threshold rejects available NOAA stations.

- [ ] **Step 4: Commit**

Run:

```bash
git add Project.swift Modules/WavesDataService Waves/ContentView.swift
git commit -m "test: verify surf data service integration"
```

## Decisions Before Implementation

- `AGENTS.md` says Waves is personal-use only, so Open-Meteo's free hosted APIs are acceptable for this project.
- Keep the surf/weather report global where Open-Meteo and MapKit work; treat NOAA tide data as U.S.-only enrichment that may be absent.
- Do not wire WeatherKit in v1. Add it later only if the UI needs Apple-specific weather features such as alerts or if we design a real fallback/augmentation chain.
- The service owns a 0-100 surf score and tier because the prototype's pins, list rows, and detail ring need it. This score is intentionally low-confidence until we model beach orientation, break type, and user skill. Use the prototype-aligned tier cutoffs: `>=80 epic`, `>=65 good`, `>=45 fair`, otherwise `flat`.
- The service owns `surfSummaries(for:horizon:)` for list/map performance. Summaries use batched marine/weather calls, skip NOAA tides, and are intentionally not cached in v1. The prototype should pass `.today` so list/pin scores and wave ranges agree with the detail chart.
- Crowd data is not part of the API. The prototype's context chip should use `uvIndex` from Open-Meteo weather instead.

## Verification Checklist

- `DEVELOPER_DIR="/Applications/Xcode-beta.app/Contents/Developer" tuist generate --no-open` succeeds.
- `DEVELOPER_DIR="/Applications/Xcode-beta.app/Contents/Developer" xcodebuild test -workspace Waves.xcworkspace -scheme WavesDataService -destination 'platform=macOS'` passes.
- `make test` passes.
- Unit tests do not make live network calls.
- Live API smoke checks are manual/integration-only and never gate local unit test stability.
- No secrets, API keys, or backend assumptions are added.
- Public types are `Sendable` and usable from other modules.
- Report payload always carries attribution and warnings for partial/low-confidence data.

## References

- Open-Meteo Marine API: https://open-meteo.com/en/docs/marine-weather-api
- Open-Meteo Forecast API: https://open-meteo.com/en/docs
- Open-Meteo Terms: https://open-meteo.com/en/terms
- Apple WeatherKit overview and attribution: https://developer.apple.com/weatherkit/
- Apple WeatherKit data attribution: https://developer.apple.com/weatherkit/data-source-attribution/
- NOAA CO-OPS Data API: https://api.tidesandcurrents.noaa.gov/api/prod/
- NOAA CO-OPS Metadata API: https://api.tidesandcurrents.noaa.gov/mdapi/prod/
- NOAA NDBC realtime access: https://www.ndbc.noaa.gov/faq/rt_data_access.shtml
- Apple MapKit places/search overview: https://developer.apple.com/videos/play/wwdc2024/10097/
