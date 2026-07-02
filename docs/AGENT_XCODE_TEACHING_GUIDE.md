# Waves Xcode Teaching And Agent Reference Guide

This document is a long-form reference for agents and humans who want to use
Waves as an example Xcode project. It is intentionally detailed and somewhat
redundant so it can be searched by another coding agent.

Use this guide for two related jobs:

- Get this repository generated, opened, built, tested, and run on a new Mac.
- Use the project as a reference when creating a new SwiftUI, Tuist, Xcode, and
  Swift concurrency app.

The short version: Waves is a small personal surf and beach conditions app. It
uses Tuist to generate the Xcode workspace, SwiftUI for the UI, MapKit and
CoreLocation for maps and user location, and a separate `WavesDataService`
framework for surf, weather, tide, and beach data. The project is intentionally
not a commercial surf data platform. It favors free public data sources, simple
client-side integration, and teachable architecture.

## How Another Agent Should Use This File

If you are an agent reading this repository for the first time, start here:

1. Read `AGENTS.md` for collaboration and project intent.
2. Read this file end-to-end once.
3. Inspect `Project.swift`, `Makefile`, `Waves/ContentView.swift`, and
   `Modules/WavesDataService/Sources/WavesDataService/Public/SurfDataService.swift`.
4. Run `tuist version`, `xcodebuild -version`, and `make help`.
5. Generate the workspace with `make generate`.
6. Build or test with the Makefile, overriding `XCODE` or `DESTINATION` only
   when the local machine needs it.

Do not assume a checked-in `.xcodeproj` or `.xcworkspace` is missing by mistake.
This is a generated Tuist project. The generated Xcode artifacts are ignored by
Git on purpose.

## Project Goals

Waves is a personal surf and beach conditions app. The user should be able to:

- See nearby beaches.
- Inspect locations on a map.
- Open a beach detail view.
- Read useful surf, marine, tide, UV, weather, wind, water temperature, and air
  temperature context.
- Use the app with live public data or deterministic fixture data.

The project is scoped for personal use. That matters. The right engineering
choice here is not a server-side ingestion platform, a paid data broker, a user
account system, or a large persistence layer. The durable choice is a clear
SwiftUI app, a separate data-service module, testable provider protocols, and
free public data sources.

## Repository Map

Important root files:

```text
AGENTS.md       Agent and collaboration instructions for this repo.
Makefile        Main command surface for generate/open/build/test/clean.
Project.swift   Tuist project manifest. This is the source of Xcode truth.
Tuist.swift     Minimal Tuist root config.
Config/         Debug and Release xcconfig files.
Waves/          The SwiftUI application target.
WavesTests/     Unit tests for the app target and UI-adjacent behavior.
Modules/        Local framework modules. Currently contains WavesDataService.
docs/           Project documentation, generated assets, and planning notes.
```

Important app files:

```text
Waves/ContentView.swift
Waves/Location/AppLocationProvider.swift
Waves/Map/MapScreen.swift
Waves/Map/MapViewModel.swift
Waves/Map/NearbySheet.swift
Waves/Map/BeachRow.swift
Waves/Map/ScoreAnnotation.swift
Waves/Detail/BeachDetailScreen.swift
Waves/Detail/BeachDetailViewModel.swift
Waves/DesignSystem/WavesStyle.swift
Waves/DesignSystem/SurfPresentation.swift
Waves/DesignSystem/AppFontRegistry.swift
Waves/PreviewSupport/FixtureSurfDataService.swift
Waves/Resources/
```

Important data-service files:

```text
Modules/WavesDataService/Sources/WavesDataService/Public/SurfModels.swift
Modules/WavesDataService/Sources/WavesDataService/Public/SurfDataServing.swift
Modules/WavesDataService/Sources/WavesDataService/Public/SurfDataService.swift
Modules/WavesDataService/Sources/WavesDataService/Providers/OpenMeteoMarineClient.swift
Modules/WavesDataService/Sources/WavesDataService/Providers/OpenMeteoWeatherClient.swift
Modules/WavesDataService/Sources/WavesDataService/Providers/NOAACoopsTideClient.swift
Modules/WavesDataService/Sources/WavesDataService/Providers/SurfSpotCatalog.swift
Modules/WavesDataService/Sources/WavesDataService/Providers/MapKitBeachSearchClient.swift
Modules/WavesDataService/Sources/WavesDataService/Infrastructure/HTTPClient.swift
Modules/WavesDataService/Sources/WavesDataService/Infrastructure/InMemorySurfReportCache.swift
Modules/WavesDataService/Sources/WavesDataService/Scoring/SurfScoreProvider.swift
```

Important tests:

```text
WavesTests/WavesTests.swift
Modules/WavesDataService/Tests/WavesDataServiceTests/SurfDataServiceTests.swift
Modules/WavesDataService/Tests/WavesDataServiceTests/OpenMeteoMarineClientTests.swift
Modules/WavesDataService/Tests/WavesDataServiceTests/OpenMeteoWeatherClientTests.swift
Modules/WavesDataService/Tests/WavesDataServiceTests/NOAACoopsTideClientTests.swift
Modules/WavesDataService/Tests/WavesDataServiceTests/BeachSearchMappingTests.swift
Modules/WavesDataService/Tests/WavesDataServiceTests/SurfScoreProviderTests.swift
Modules/WavesDataService/Tests/WavesDataServiceTests/DateParsingTests.swift
Modules/WavesDataService/Tests/WavesDataServiceTests/FixtureLoadingTests.swift
```

## Toolchain Overview

This project uses:

- Xcode and `xcodebuild`.
- Tuist to generate Xcode project/workspace files.
- Swift 6 language settings.
- SwiftUI.
- Swift Testing (`import Testing`, `@Test`, `#expect`) rather than XCTest-style
  test cases.
- MapKit.
- CoreLocation.
- CoreText for custom font registration.
- Foundation concurrency with `async`, `await`, actors, `Sendable`, and
  cancellation-aware view models.

At the time this guide was written in this checkout, local observations were:

```text
tuist version -> 4.116.2
xcodebuild -version with xcode-select default -> Xcode 26.6
DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer xcodebuild -version -> Xcode 27.0
```

Do not hard-code those versions as universal truth. Treat them as examples of
what this repo was developed against. Always verify the current machine.

> [!IMPORTANT]
> Agent/toolchain callout: many learners will have standard release Xcode at
> `/Applications/Xcode.app`, not `/Applications/Xcode-beta.app`. They may also
> have an iOS 26 simulator/runtime rather than iOS 27. In that situation, do not
> force the learner to install the original author's beta toolchain just to use
> this as a teaching project. Inspect `xcodebuild -version`,
> `xcodebuild -showsdks`, and `xcrun simctl list runtimes`, then deliberately
> adapt `Project.swift` and `Makefile` to the installed Xcode. The important
> lesson is that Tuist manifests are the source of truth and should match the
> toolchain in front of you.

## Tuist Is The Source Of Xcode Truth

There is no committed `Waves.xcodeproj` or `Waves.xcworkspace`. That is correct.
The `.gitignore` intentionally ignores generated Xcode artifacts:

```text
*.xcodeproj
*.xcworkspace
Derived/
DerivedData/
*.xcresult
.tuist/
```

The authoritative project definition is `Project.swift`. If a generated
workspace is missing, stale, or broken, regenerate it. Do not manually edit the
generated Xcode project as a source of truth.

Useful commands:

```bash
make help
make install
make generate
make open
make build
make test
make test SCHEME=WavesDataService
make clean
```

Equivalent direct Tuist commands:

```bash
tuist install
tuist generate --no-open
tuist edit
tuist clean
```

Prefer the Makefile for normal use because it encodes the repo's current Xcode
and destination assumptions. If those assumptions do not match the learner's
machine, update the Makefile and manifest explicitly, regenerate, and explain
why.

## Project.swift Targets

`Project.swift` defines four targets:

```text
Waves                 App target.
WavesTests            Unit tests for the app target.
WavesDataService      Local framework target for surf data.
WavesDataServiceTests Unit tests for the data-service framework.
```

The project declares these destinations:

```swift
let destinations: Destinations = [.iPhone, .iPad, .mac, .appleVision]
```

The project declares these deployment targets:

```swift
let deploymentTargets: DeploymentTargets = .multiplatform(
    iOS: "27.0",
    macOS: "26.5.1",
    visionOS: "27.0"
)
```

This is important for setup. A Mac with older Xcode or older simulator runtimes
may not be able to build all destinations. That is a toolchain mismatch, not
necessarily a source-code bug. Verify Xcode first.

> [!IMPORTANT]
> For a standard release Xcode setup, the right fix may be to change this
> manifest, not the generated workspace. If `xcodebuild -showsdks` shows iOS 26
> but not iOS 27, lower the iOS deployment target to a supported 26.x value. Do
> the same for visionOS if that destination remains enabled. If the learner's
> Xcode does not include a needed platform SDK, temporarily remove that
> destination from `destinations` for the lesson. Regenerate with
> `make generate` afterward.

The app target uses:

```swift
sources: ["Waves/**"]
resources: ["Waves/Resources/**"]
dependencies: [.target(name: "WavesDataService")]
```

The data-service target uses:

```swift
buildableFolders: ["Modules/WavesDataService/Sources"]
```

That contrast is a useful teaching point. For new Tuist targets, prefer
`buildableFolders` when possible because it keeps the generated project in sync
with the filesystem without repeatedly editing source globs. The existing app
target still uses explicit source and resource globs.

## Makefile Behavior

The Makefile is the normal command surface:

```make
WORKSPACE := Waves.xcworkspace
SCHEME := Waves
CONFIGURATION ?= Debug
DESTINATION ?= platform=macOS
XCODE ?= /Applications/Xcode-beta.app
export DEVELOPER_DIR := $(XCODE)/Contents/Developer
```

> [!IMPORTANT]
> If `/Applications/Xcode-beta.app` does not exist and the learner is using
> standard Xcode, change the Makefile default to:
>
> ```make
> XCODE ?= /Applications/Xcode.app
> ```
>
> If release Xcode is also older than the deployment targets in `Project.swift`,
> update the manifest too. Overriding `XCODE` on the command line is fine for a
> one-off build; changing the Makefile is clearer when the goal is to teach a
> reproducible setup for that learner's machine.

The default build destination is macOS. The comment explains why: on the
original machine, iOS 27 simulator runtime availability could lag the manifest,
while macOS builds were the reliable local path.

This is a good pragmatic default. Do not change it just because the app is
surfaced as an iOS-style app. A multiplatform SwiftUI app can use macOS as a
fast compile and test destination while simulator runtime setup catches up.

Common command examples:

```bash
# Generate the workspace without opening Xcode.
make generate

# Open the generated workspace in the Makefile's selected Xcode.
make open

# Build using the default Xcode beta and macOS destination.
make build

# Test using the default Xcode beta and macOS destination.
make test

# Use release Xcode instead of beta if it supports the manifest targets.
make build XCODE=/Applications/Xcode.app

# For a learner whose release Xcode is the intended baseline, first confirm
# what it supports. Then edit Makefile and Project.swift if needed.
xcodebuild -version
xcodebuild -showsdks
xcrun simctl list runtimes

# Try an iOS simulator destination when the correct runtime exists.
make test DESTINATION='platform=iOS Simulator,name=iPhone 17 Pro'
```

If `make build` fails before compiling Swift, inspect `XCODE`, `DEVELOPER_DIR`,
the deployment targets, and installed simulator runtimes before editing app
source. For learning-project setup, it is acceptable to lower deployment targets
or remove unavailable destinations when that is the explicit adaptation needed
for the user's installed Xcode.

## Fresh Mac Setup Checklist

For a new Mac, do this in order:

1. Install Xcode from Apple.
2. Decide whether this checkout should target the installed release Xcode or a
   beta Xcode. For most learners, prefer adapting `Project.swift` and
   `Makefile` to the installed release Xcode instead of requiring the beta.
3. Launch Xcode once and accept license prompts.
4. Install command line tools if needed.
5. Install Tuist.
6. Clone the repository.
7. Run `tuist version`.
8. Run `xcodebuild -version`, `xcodebuild -showsdks`, and
   `xcrun simctl list runtimes`.
9. If needed, update `Makefile` from `/Applications/Xcode-beta.app` to
   `/Applications/Xcode.app`.
10. If needed, update `Project.swift` deployment targets from iOS/visionOS 27 to
    versions supported by the installed Xcode, often iOS 26.x for Xcode 26.
11. Run `make help`.
12. Run `make generate`.
13. Open with `make open`.
14. Build with `make build`.
15. Test the app scheme with `make test`.
16. Test the data-service scheme with `make test SCHEME=WavesDataService`.

Commands:

```bash
xcodebuild -version
xcodebuild -showsdks
xcrun simctl list runtimes
xcode-select -p
tuist version
make help
make generate
make open
make build
make test
make test SCHEME=WavesDataService
```

If Xcode license acceptance is needed:

```bash
sudo xcodebuild -license
```

If command line tools need to be selected:

```bash
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
```

For this repo, the Makefile can override Xcode without changing global
`xcode-select`. Use the path that matches the learner's installed toolchain:

```bash
make build XCODE=/Applications/Xcode.app
make test XCODE=/Applications/Xcode.app
make build XCODE=/Applications/Xcode-beta.app
make test XCODE=/Applications/Xcode-beta.app
```

That local override is usually safer than changing the global developer
directory for the whole machine. If release Xcode is the intended baseline for
the lesson, change the Makefile default instead of repeating the override in
every command.

## Getting The App Running

The usual path:

```bash
make generate
make open
```

Then in Xcode:

1. Select the `Waves` scheme.
2. Select a destination that matches the installed toolchain.
3. Run the app.

Recommended first run for another agent:

1. Prefer a destination that compiles quickly.
2. Use fixture data when debugging UI.
3. Use a fixed Santa Cruz location when location permissions would slow down
   feedback.

Runtime switches are defined in `Waves/ContentView.swift`:

```swift
let useFixtureData = arguments.contains("--use-fixture-surf-data")
    || environment["WAVES_USE_FIXTURE_SURF_DATA"] == "1"
let useSantaCruzLocation = arguments.contains("--use-santa-cruz-location")
    || environment["WAVES_USE_SANTA_CRUZ_LOCATION"] == "1"
```

Useful launch arguments:

```text
--use-fixture-surf-data
--use-santa-cruz-location
```

Useful environment variables:

```text
WAVES_USE_FIXTURE_SURF_DATA=1
WAVES_USE_SANTA_CRUZ_LOCATION=1
```

Use these for deterministic UI work, screenshots, demos, and debugging on
machines where location prompts or live network calls are distracting.

## What The App Does At Runtime

At startup:

1. `WavesApp` registers bundled fonts through `AppFontRegistry`.
2. `AppRuntimeConfiguration.current` reads process arguments and environment.
3. The app chooses either `SurfDataService()` or `FixtureSurfDataService()`.
4. The app chooses either a live `AppLocationProvider()` or fixed Santa Cruz.
5. `ContentView` displays `MapScreen`.
6. A `.task` asks the location provider to request location on app start.

The runtime composition happens in `Waves/ContentView.swift`. This is a good
teaching pattern because dependency decisions are made near the app root rather
than hidden inside screens.

## Architecture In One Diagram

```mermaid
flowchart TD
    A["WavesApp"] --> B["AppRuntimeConfiguration"]
    B --> C["ContentView"]
    C --> D["MapScreen"]
    D --> E["MapViewModel"]
    D --> F["NearbySheet and Map annotations"]
    E --> G["SurfDataServing protocol"]
    G --> H["SurfDataService actor"]
    G --> I["FixtureSurfDataService"]
    H --> J["OpenMeteoMarineClient"]
    H --> K["OpenMeteoWeatherClient"]
    H --> L["NOAACoopsTideClient"]
    H --> M["SurfSpotCatalog"]
    D --> N["BeachDetailScreen"]
    N --> O["BeachDetailViewModel"]
    O --> G
```

The key lesson: the UI depends on `SurfDataServing`, not on concrete network
clients. The service layer owns provider details, merging, scoring, caching, and
warnings. The UI owns presentation, navigation, location state, and loading
states.

## App Target Teaching Notes

The app target is a compact SwiftUI app. It demonstrates:

- Root-level dependency selection.
- SwiftUI `@StateObject`, `@ObservedObject`, and `@State`.
- The newer Observation framework with `@Observable`.
- MapKit SwiftUI `Map`.
- Location authorization and fallback behavior.
- Navigation through `NavigationStack`.
- Platform-specific UI with `#if os(iOS)`.
- Custom fonts and design tokens.
- Testable formatting and presentation helpers.

The app target intentionally keeps domain data out of the views. Views render
`SurfSummary`, `SurfReport`, and presentation structs. They should not build
URLs, parse provider JSON, or know NOAA/Open-Meteo details.

## Data-Service Target Teaching Notes

`WavesDataService` is a local framework target. It is a strong reference point
for new projects because it separates:

- Public models.
- Public service protocol.
- Provider protocols.
- Concrete provider clients.
- Infrastructure helpers.
- Scoring logic.
- Cache behavior.
- Tests and fixtures.

The main public entry points are:

```swift
public protocol SurfDataServing: Sendable
public actor SurfDataService: SurfDataServing
```

The service is an actor because it owns mutable cache state and coordinates
async provider calls. Provider protocols are `Sendable`, and public models are
mostly `Codable`, `Equatable`, and `Sendable`.

This is the right shape for a small app with live data. It avoids the common
mistake of letting SwiftUI views call unrelated APIs directly.

## Public Data Model

The public model file is:

```text
Modules/WavesDataService/Sources/WavesDataService/Public/SurfModels.swift
```

Important public types:

```text
SurfCoordinate
BeachSummary
SurfReportLocation
SurfForecastHorizon
DirectedSpeed
WaveComponent
SurfConditions
SurfScore
SurfScoreTier
SurfScoreConfidence
SurfBestWindow
WaveHeightRange
TideEvent
TideReport
TideReading
CurrentTide
DataAttribution
SurfDataWarning
SurfSummary
SurfReport
```

The model design is intentionally plain. It favors value types, optionals for
missing data, and explicit attribution/warning fields.

That is a good teaching choice. Public weather and marine APIs can be sparse or
partially unavailable. A durable model should represent missing data without
crashing or inventing false precision.

## SurfDataServing API

`SurfDataServing` exposes five async methods:

```swift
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
```

This is a useful app-service API because it supports both list screens and detail
screens:

- `nearbyBeaches` finds candidate locations.
- `surfSummaries` gets lightweight list data for multiple beaches.
- `surfReport` gets full detail for one beach.
- The manual coordinate overload supports dropped pins or non-catalog spots.

## Live Data Sources

The project uses free public or platform-provided data sources:

- Open-Meteo Marine API for wave, swell, sea surface temperature, and ocean
  current fields.
- Open-Meteo Weather API for air temperature, wind, gusts, UV, visibility,
  precipitation, cloud cover, and weather code fields.
- NOAA CO-OPS for tide stations, tide predictions, tide events, and current
  tide interpolation.
- A curated in-code `SurfSpotCatalog` for beach/surf spot discovery.
- A `MapKitBeachSearchClient` exists, but the current default service uses the
  curated `SurfSpotCatalog`.

The current live `SurfDataService.nearbyBeaches` path uses `SurfSpotCatalog`,
not MapKit search. That keeps nearby results surf-specific and avoids random
local businesses or generic map search noise.

Tests explicitly protect this behavior. For example, the data-service tests
expect that searching near Solana Beach does not return unrelated places such as
restaurants.

## SurfSpotCatalog

`SurfSpotCatalog` is in:

```text
Modules/WavesDataService/Sources/WavesDataService/Providers/SurfSpotCatalog.swift
```

It contains a curated California surf-spot list. Each spot becomes a
`BeachSummary` with source `.surfSpotCatalog`.

It supports:

- Nearby lookup by haversine distance.
- Search by normalized text.
- Radius filtering.
- Limit clamping by the public service.

This is a deliberate product decision. For a personal surf app, a curated
catalog is simpler, more relevant, cheaper, and more deterministic than relying
on broad local search for every map move.

## MapKitBeachSearchClient

`MapKitBeachSearchClient` is in:

```text
Modules/WavesDataService/Sources/WavesDataService/Providers/MapKitBeachSearchClient.swift
```

It implements `BeachSearching` and can search for physical features and points
of interest using `MKLocalSearch`.

However, it is not the default live search path in `SurfDataService` today. Use
it as an example of:

- Wrapping a platform API behind a protocol.
- Mapping platform results into app-owned models.
- Keeping MapKit search quirks out of SwiftUI views.

If you switch the app back to MapKit search, add or update tests to protect the
quality of search results.

## Open-Meteo Clients

Marine client:

```text
Modules/WavesDataService/Sources/WavesDataService/Providers/OpenMeteoMarineClient.swift
```

Weather client:

```text
Modules/WavesDataService/Sources/WavesDataService/Providers/OpenMeteoWeatherClient.swift
```

Both clients:

- Build URLs with `URLComponents`.
- Request current and hourly fields.
- Use `timezone=auto`.
- Use `timeformat=unixtime`.
- Support batch forecast calls for multiple coordinates.
- Decode into provider response structs.
- Convert provider responses into `SurfConditions`.

The marine client requests values such as:

```text
wave_height
wave_direction
wave_period
swell_wave_height
swell_wave_direction
swell_wave_period
wind_wave_height
wind_wave_direction
wind_wave_period
sea_surface_temperature
ocean_current_velocity
ocean_current_direction
```

The weather client requests values such as:

```text
temperature_2m
apparent_temperature
precipitation_probability
weather_code
cloud_cover
visibility
wind_speed_10m
wind_direction_10m
wind_gusts_10m
uv_index
```

The clients are tested with fixture JSON and fake HTTP clients. That pattern is
worth copying.

## NOAA CO-OPS Client

The NOAA tide client is:

```text
Modules/WavesDataService/Sources/WavesDataService/Providers/NOAACoopsTideClient.swift
```

It:

- Downloads tide prediction stations.
- Selects nearby stations by distance.
- Caps maximum station distance.
- Caps fallback station attempts.
- Fetches hourly predictions and high/low events.
- Interpolates current tide from hourly readings.
- Handles stations where hourly predictions are unsupported.
- Throws `noaaStationTooFar` when no acceptable station exists.

`SurfDataService` treats tide as optional. If tide fails, the whole report does
not fail. Instead, the report includes warnings such as:

```text
tideUnavailable
noaaStationTooFar
```

That is the correct failure mode for this app. A missing tide station should not
hide wave and weather data.

## HTTP Infrastructure

The HTTP abstraction is:

```text
Modules/WavesDataService/Sources/WavesDataService/Infrastructure/HTTPClient.swift
```

Tests use `FakeHTTPClient` from:

```text
Modules/WavesDataService/Tests/WavesDataServiceTests/HTTPClientTests.swift
```

The pattern is simple and effective:

- Production clients depend on `any HTTPClient`.
- Tests inject fake URL-to-Data responses.
- Provider URL construction is testable without network access.
- Provider decoding is testable with JSON fixtures.

This is a better teaching pattern than stubbing `URLSession` globally.

## Caching

The report cache is:

```text
Modules/WavesDataService/Sources/WavesDataService/Infrastructure/InMemorySurfReportCache.swift
```

It is an actor with:

- A TTL.
- A dictionary of cached reports.
- A dictionary of in-flight tasks.
- Request coalescing so duplicate concurrent calls share one provider load.

Cache keys include:

- Optional beach ID.
- Rounded coordinate thousandths.
- Forecast horizon.
- Local day start for `.today` horizons.

The cache also replaces the location on cache hits so a caller using a nearby
manual coordinate can keep its own display name and coordinate even when the
underlying provider fetch is shared.

This is a good example of a small cache with clear correctness tests. Avoid
making it persistent unless the app actually needs offline behavior.

## Scoring

Surf scoring lives in:

```text
Modules/WavesDataService/Sources/WavesDataService/Scoring/SurfScoreProvider.swift
```

The score is intentionally simple:

- Wave height contributes points.
- Swell period contributes points.
- Wind speed contributes points or penalties.
- Gusts can penalize.
- The result is clamped to 0 through 100.
- Tiers are `epic`, `good`, `fair`, and `flat`.
- Confidence is currently low.

This is not a scientific surf forecast. The project should be honest about that.
For a personal app and a teaching repo, a transparent, tested heuristic is better
than pretending to be a professional surf model.

If improving scoring, write tests first. Good tests should cover:

- Flat conditions.
- Small fun surf.
- Long-period swell.
- Too-large surf.
- Clean wind.
- Strong wind.
- Gust penalties.
- Best-window selection across hourly conditions.

## Fixture Mode

Fixture mode is implemented in:

```text
Waves/PreviewSupport/FixtureSurfDataService.swift
```

It implements `SurfDataServing` with deterministic Santa Cruz sample beaches and
reports. It supports:

- Nearby beaches.
- Search.
- Surf summaries.
- Surf report for a known beach.
- Surf report for a manual coordinate.

Fixture mode is useful for:

- SwiftUI previews.
- Screenshots.
- UI development without network calls.
- Agent-driven debugging.
- Running the app without granting location permission.

Use:

```text
--use-fixture-surf-data
WAVES_USE_FIXTURE_SURF_DATA=1
```

Pair with:

```text
--use-santa-cruz-location
WAVES_USE_SANTA_CRUZ_LOCATION=1
```

Fixture data should not silently force Santa Cruz location by itself. Tests
protect that distinction.

## Location Behavior

Location behavior is in:

```text
Waves/Location/AppLocationProvider.swift
```

It wraps `CLLocationManager` and exposes the app-facing
`SurfLocationProviding` protocol.

Important concepts:

- `searchCoordinate` is the coordinate the app can use to search.
- `visibleUserCoordinate` is the coordinate the map can render as the user's
  visible location.
- Fallback Santa Cruz can be used for searching when permission is denied.
- Fallback Santa Cruz should not always be drawn as the user's real location.
- Fixed Santa Cruz mode is intentionally presented as a simulated location.

This is a subtle but important product detail. A fallback coordinate is useful
for keeping the app functional, but it should not misrepresent where the user is.

Tests in `WavesTests/WavesTests.swift` cover:

- Fallback behavior.
- Transient CoreLocation failures.
- Recoverable location failures.
- Keeping the last known coordinate.
- Fixed-location accessibility labels.

## Map Screen

The map screen is:

```text
Waves/Map/MapScreen.swift
```

It owns:

- `MapCameraPosition`.
- Nearby sheet presentation.
- Map annotations.
- User location marker.
- Load task cancellation.
- Navigation to beach detail.
- Map-camera reload policy.
- Refresh behavior.

The corresponding view model is:

```text
Waves/Map/MapViewModel.swift
```

`MapViewModel` owns:

- Loading phase.
- Surf summaries.
- Selected summary.
- Detail summary.
- Navigation path.
- Locality name.
- Active load center.

The view model is annotated:

```swift
@MainActor
@Observable
final class MapViewModel
```

This keeps UI state on the main actor and makes the async loading behavior easier
to reason about.

## Map Reload Policy

Map reload behavior is intentionally factored into small policy enums:

```swift
enum MapCameraReloadPolicy
enum MapRefreshPolicy
```

This is good teaching code. It keeps important behavior testable without
requiring a UI automation test:

- Do not reload for programmatic camera movement.
- Do not reload while a detail route is active.
- Do not reload before the map surface is available.
- Do not reload if the new center is too close to the last requested center.
- Refresh a panned map from the panned center.
- Recenter after refresh only when there is no explicit panned center.

If adding more map behavior, prefer small testable policy types over burying
every condition inside a SwiftUI modifier chain.

## Nearby Sheet And Rows

Nearby list UI lives in:

```text
Waves/Map/NearbySheet.swift
Waves/Map/BeachRow.swift
Waves/Map/ScoreAnnotation.swift
```

The sheet renders:

- Skeleton rows while idle, locating, or loading.
- Empty state.
- Failure state.
- Loaded beach rows.
- Pull-to-refresh.

`BeachRow` uses centralized presentation helpers:

```swift
SurfFormat.beachRowLocationLine(for:)
SurfFormat.beachRowConditionsLine(for:)
```

That keeps formatting behavior testable and avoids spreading string formatting
through views.

## Detail Screen

The detail screen is:

```text
Waves/Detail/BeachDetailScreen.swift
Waves/Detail/BeachDetailViewModel.swift
```

It renders:

- Hero header.
- Score ring.
- Weather and UV chips.
- Main condition blurb.
- Stat tile row.
- Surf rating card.
- Tide curve.
- Wave forecast card.
- Attribution footer.
- Loading skeleton.
- Failure card.

`BeachDetailViewModel` is small. It stores the selected summary, loads the full
report, and tracks phase. That is the right level of responsibility.

If this screen grows, extract view subcomponents before extracting clever state
abstractions. The risk in SwiftUI screens is usually oversized bodies and hidden
side effects, not too few protocols.

## Design System

Design tokens and formatting live in:

```text
Waves/DesignSystem/WavesStyle.swift
Waves/DesignSystem/SurfPresentation.swift
Waves/DesignSystem/AppFontRegistry.swift
```

`WavesStyle.swift` centralizes:

- Colors.
- `Color(hex:)`.
- Custom font helpers.

`SurfPresentation.swift` centralizes:

- Distance formatting.
- Temperature formatting.
- Wave range formatting.
- Wind formatting.
- Compass direction formatting.
- Nearby-sheet subtitle text.
- Beach-row condition lines.
- Weather code presentation.
- UV presentation.
- Surf score tier labels and colors.

`AppFontRegistry.swift` registers bundled fonts:

```text
BricolageGrotesque-Bold.ttf
HankenGrotesk-Regular.ttf
HankenGrotesk-Medium.ttf
HankenGrotesk-SemiBold.ttf
HankenGrotesk-Bold.ttf
```

The app target also declares those fonts in generated Info.plist entries through
`Project.swift`.

## Resources

Resources are under:

```text
Waves/Resources/
```

Current resources include:

- Custom font files.
- Font license text files.
- App icon assets in `.icon` format.

The app icon assets are also represented in documentation assets:

```text
docs/assets/app-icon/
```

For GitHub publishing, keep font licenses and generated icon previews visible.
This makes the project easier to trust and reuse.

## Testing Strategy

The project uses Swift Testing. Look for:

```swift
import Testing
@Test
#expect(...)
#require(...)
Issue.record(...)
```

The tests are not just smoke tests. They cover:

- App view creation.
- Map surface state.
- Map reload policy.
- Refresh policy.
- Location fallback behavior.
- CoreLocation failure behavior.
- Formatting examples.
- Presentation labels.
- Font resource availability.
- Info.plist metadata.
- Fixture service behavior.
- Map view model loading.
- Detail view model loading.
- Data-service search behavior.
- Open-Meteo URL construction and decoding.
- NOAA station selection, URL construction, decoding, interpolation, fallback,
  and error behavior.
- Cache coalescing and cache key behavior.
- Surf score behavior.
- Fixture loading.

This is the test style to copy: test domain and state policies directly, use
network fixtures for provider mapping, and avoid UI automation unless the
interaction truly requires it.

## Running Tests

Use this for the app scheme:

```bash
make test
```

The Makefile runs:

```bash
xcodebuild test \
  -workspace Waves.xcworkspace \
  -scheme Waves \
  -configuration Debug \
  -destination 'platform=macOS'
```

That runs the `Waves` scheme. In this repository, it exercises the app target
and `WavesTests`.

Use this for the data-service scheme:

```bash
make test SCHEME=WavesDataService
```

That runs the `WavesDataService` scheme. In this repository, it exercises
`WavesDataServiceTests`, including provider, fixture, scoring, cache, date
parsing, and service behavior.

For a whole-project validation, run both commands:

```bash
make test
make test SCHEME=WavesDataService
```

This distinction matters. Do not say "all tests pass" after only running the
default app scheme.

If the workspace is missing, the Makefile generates it first.

If you want to run a focused test through `xcodebuild`, first generate the
workspace:

```bash
make generate
```

Then use an `-only-testing` filter:

```bash
xcodebuild test \
  -workspace Waves.xcworkspace \
  -scheme Waves \
  -configuration Debug \
  -destination 'platform=macOS' \
  -only-testing:WavesDataServiceTests/SurfDataServiceTests
```

When using an iOS simulator, the destination must match an installed runtime:

```bash
xcodebuild test \
  -workspace Waves.xcworkspace \
  -scheme Waves \
  -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

If that fails with a destination or runtime error, do not edit app code first.
Check installed simulators and Xcode version first.

## Build Troubleshooting

Common setup failures and likely causes:

```text
tuist: command not found
```

Tuist is not installed or not on `PATH`. Install Tuist and reopen the shell.

```text
Waves.xcworkspace does not exist
```

Run `make generate`. The workspace is generated and ignored by Git.

```text
Xcode path does not exist
```

The Makefile default `XCODE=/Applications/Xcode-beta.app` may not exist on the
machine. Override it:

```bash
make build XCODE=/Applications/Xcode.app
```

If that Xcode version does not support the deployment targets in
`Project.swift`, make an explicit learning-toolchain adaptation:

1. Set `XCODE ?= /Applications/Xcode.app` in `Makefile`.
2. Lower unsupported deployment targets in `Project.swift`, usually from
   iOS/visionOS 27 to the installed 26.x SDK line for Xcode 26.
3. Remove unsupported destinations only if the lesson does not need them.
4. Run `make generate`.

```text
Unable to find a destination matching the provided destination specifier
```

The simulator runtime is missing or the destination name is wrong. Use macOS
destination or install the matching simulator runtime.

```text
The iOS deployment target is newer than this Xcode supports
```

For this learning project, prefer deliberately lowering deployment targets in
`Project.swift` to match the learner's installed release Xcode. Installing the
matching Xcode beta is valid when the lesson is specifically about that beta
SDK, but it should not be the default requirement for setup. Do not lower
deployment targets as a hidden fix; name it as a project/toolchain adaptation
and regenerate the workspace.

```text
No such module 'WavesDataService'
```

Regenerate the workspace and build the `Waves` scheme. Verify the target
dependency in `Project.swift` still includes `.target(name: "WavesDataService")`.

```text
Font tests fail
```

Verify files exist under `Waves/Resources/` and the target resources declaration
still includes `Waves/Resources/**`.

```text
Location permission prompt blocks manual testing
```

Use fixed Santa Cruz location:

```text
--use-santa-cruz-location
```

or:

```text
WAVES_USE_SANTA_CRUZ_LOCATION=1
```

```text
Live data makes UI debugging slow or flaky
```

Use fixture surf data:

```text
--use-fixture-surf-data
```

or:

```text
WAVES_USE_FIXTURE_SURF_DATA=1
```

## How To Add A New Feature

Use this sequence:

1. Decide whether the feature belongs in UI, data service, or both.
2. Add or update tests at the lowest useful level.
3. If the feature needs new data, add it to `WavesDataService` models and
   provider mapping first.
4. If the feature needs presentation, add formatting or presentation helpers in
   `SurfPresentation.swift`.
5. Inject dependencies through `SurfDataServing` or small protocols.
6. Keep SwiftUI screens focused on rendering and interaction.
7. Run focused tests.
8. Run `make test` for app behavior.
9. Run `make test SCHEME=WavesDataService` for data-service behavior or
   whole-project confidence.

Example: adding sunrise and sunset to the detail screen.

Recommended path:

1. Add optional sunrise/sunset fields to `SurfConditions` or a separate weather
   model if the data belongs at report level.
2. Update `OpenMeteoWeatherClient` request fields.
3. Add fixture JSON expectations.
4. Update `FixtureSurfDataService`.
5. Add formatting in `SurfPresentation.swift`.
6. Add UI in `BeachDetailScreen`.
7. Test provider decoding, fixture behavior, and formatting.

Avoid the tempting shortcut: do not call Open-Meteo directly from
`BeachDetailScreen`.

## How To Add A New Data Provider

Use this pattern:

1. Define a provider protocol if one does not already exist.
2. Create a concrete client that depends on `any HTTPClient`.
3. Build URLs with `URLComponents`.
4. Keep provider response structs private.
5. Convert provider response structs into app-owned public models.
6. Add JSON fixtures.
7. Test URL construction.
8. Test decoding.
9. Inject the provider into `SurfDataService`.
10. Keep provider failures scoped. Decide whether the entire report should fail
    or whether the report should return with warnings.

For example, the tide provider can fail without failing the whole surf report.
That is correct because surf and weather data are still useful.

## How To Add A New App Module

This project currently has one local framework module:

```text
Modules/WavesDataService
```

For a new module:

1. Add a new target to `Project.swift`.
2. Prefer `buildableFolders` for the module source folder.
3. Add a matching unit test target.
4. Add the module as a dependency to the app or another target.
5. Run `make generate`.
6. Run focused tests.
7. Run `make test`.
8. Run `make test SCHEME=WavesDataService` when the change affects the data
   service or whole-project confidence.

Example target shape:

```swift
.target(
    name: "NewFeatureKit",
    destinations: destinations,
    product: .framework,
    bundleId: "devplaceholder.$(PROJECT_UNIQUE_VALUE:identifier).$(PRODUCT_NAME:identifier)",
    deploymentTargets: deploymentTargets,
    buildableFolders: ["Modules/NewFeatureKit/Sources"],
    settings: .settings(base: serviceSettings),
    metadata: .metadata(tags: [
        "tag:feature:new-feature",
        "tag:layer:data",
    ])
)
```

Then add tests:

```swift
.target(
    name: "NewFeatureKitTests",
    destinations: destinations,
    product: .unitTests,
    bundleId: "devplaceholder.$(PROJECT_UNIQUE_VALUE:identifier).$(PRODUCT_NAME:identifier)",
    deploymentTargets: deploymentTargets,
    sources: ["Modules/NewFeatureKit/Tests/NewFeatureKitTests/**/*.swift"],
    dependencies: [.target(name: "NewFeatureKit")]
)
```

If this project evolves, consider moving the existing app target to
`buildableFolders` too. Do that as a deliberate manifest cleanup, not as a side
effect of an unrelated feature.

## How To Use Waves As A Template For A New Project

If creating a new Xcode project based on Waves, copy the patterns, not the surf
domain.

Keep these patterns:

- Use Tuist manifests as source of truth.
- Ignore generated `.xcodeproj` and `.xcworkspace`.
- Provide a Makefile with `generate`, `open`, `build`, `test`, and `clean`.
- Put app code in one app target.
- Put reusable data/domain code in one or more framework targets.
- Use public protocols for app-facing services.
- Use concrete actors or structs behind those protocols.
- Use fake services for fixture mode and UI development.
- Keep network clients behind an HTTP abstraction.
- Use JSON fixtures for provider decoding tests.
- Keep formatting helpers testable.
- Centralize colors, fonts, and presentation labels.
- Add runtime arguments or environment variables for deterministic demo mode.

Change these project-specific pieces:

- App name.
- Bundle IDs.
- Destinations and deployment targets.
- Data providers.
- Domain models.
- UI screens.
- App icon and fonts.
- Location permission strings.
- Runtime fixture data.
- Tests that encode surf-specific behavior.

Do not blindly copy:

- Surf scoring heuristics.
- California surf spot catalog.
- NOAA tide behavior unless your domain needs tides.
- Open-Meteo field lists unless your domain needs those fields.
- Xcode beta deployment targets unless your new app truly targets those OS
  versions.
- The `/Applications/Xcode-beta.app` Makefile default unless the learner is
  actually using beta Xcode.

## Reference Architecture For A New App

A good new app based on this structure might look like:

```text
MyApp/
  ContentView.swift
  FeatureA/
  FeatureB/
  DesignSystem/
  PreviewSupport/
Modules/
  MyAppDataService/
    Sources/
      MyAppDataService/
        Public/
        Providers/
        Infrastructure/
        Scoring/
    Tests/
      MyAppDataServiceTests/
```

Use this dependency direction:

```text
App target -> Data service protocol -> Data service implementation -> Providers
```

Avoid this direction:

```text
Provider clients -> SwiftUI views
SwiftUI views -> URLSession
SwiftUI views -> provider JSON response structs
```

The app target should render domain models and handle interaction. The data
service should fetch, decode, merge, cache, score, and warn.

## Teaching Exercises

Good exercises for someone learning from this repo:

1. Generate the workspace with Tuist and explain why generated Xcode files are
   ignored.
2. Run the app with fixture data and fixed Santa Cruz location.
3. Trace how `MapScreen` loads nearby beaches.
4. Trace how `BeachDetailScreen` loads a full report.
5. Add a new surf spot to `SurfSpotCatalog` and test search behavior.
6. Add a new weather code presentation case and test it.
7. Add a new field from Open-Meteo weather response and display it in detail.
8. Write a new JSON fixture and decode it through a fake HTTP client.
9. Change scoring thresholds and update tests.
10. Add a new runtime switch for a different fixture location.
11. Add a new local framework target with Tuist.
12. Run focused tests with `-only-testing`.
13. Explain why tide failure returns warnings instead of failing the full report.
14. Explain why fallback location is not always drawn as the user location.
15. Explain why `SurfDataService` is an actor.

## Agent Prompt Example

Here is a prompt someone could give another agent after publishing this repo:

```text
Read this repository as a teaching Xcode project. Start with AGENTS.md and
docs/AGENT_XCODE_TEACHING_GUIDE.md. Set it up locally with Tuist and Xcode,
generate the workspace, identify the correct Xcode destination for this machine,
build or test it, and then explain the architecture. After that, create a small
new SwiftUI/Tuist project that copies the useful patterns: generated workspace,
Makefile, app target, data-service target, fake fixture service, HTTP abstraction,
and Swift Testing coverage.
```

## Opinionated Guidance For Agents

When working in this repository:

- Read `Project.swift` before changing build settings.
- Use `make generate`, not manual Xcode project editing.
- Use `make test` and `make test SCHEME=WavesDataService` before claiming the
  repo passes all tests.
- Prefer fixture mode for UI iteration.
- Keep live data code out of SwiftUI views.
- Keep provider response types private.
- Prefer small provider protocols over a giant service object.
- Prefer targeted tests over snapshot-heavy UI testing.
- Do not add commercial data licensing machinery unless the project goal
  changes.
- Do not add accounts, subscriptions, servers, or persistence until a real
  product requirement exists.
- Do not silently lower deployment targets. Do lower them deliberately when the
  task is to make the teaching project work with the learner's installed release
  Xcode, and explain the toolchain evidence.
- Do not commit generated Xcode workspaces or derived data.

## Main Tradeoffs In This Project

Curated surf catalog instead of broad MapKit search:

- Better for a personal surf app.
- More deterministic.
- Easier to test.
- Less complete globally.

Fixture service instead of mocking every view:

- Better for previews and manual testing.
- Gives the UI realistic data shape.
- Needs maintenance when public models change.

Actor data service:

- Good fit for async provider calls and cache state.
- Slightly more ceremony in tests.
- Avoids accidental shared mutable state.

Optional tide data:

- Keeps reports useful when NOAA fails.
- Requires explicit warnings.
- Avoids turning a partial provider outage into a blank app.

Tuist-generated workspace:

- Keeps project structure reproducible.
- Makes target configuration reviewable as Swift code.
- Requires developers to install Tuist and regenerate intentionally.

macOS default destination:

- Speeds local build/test when simulator runtimes lag.
- May hide some iOS-only UI issues.
- Should be complemented with simulator runs when the runtime is available.

## Glossary

`Project.swift`

The Tuist manifest that defines the generated Xcode project, targets,
destinations, deployment targets, settings, sources, resources, dependencies, and
test targets.

`Tuist.swift`

The root Tuist config file. It is minimal in this repository.

`Waves.xcworkspace`

The generated Xcode workspace. It should not be committed.

`Waves`

The app target and scheme name.

`WavesDataService`

The local framework target that owns surf, weather, tide, beach, scoring, cache,
and provider code.

`SurfDataServing`

The public protocol the app uses to request beaches, summaries, and reports.

`SurfDataService`

The live actor implementation of `SurfDataServing`.

`FixtureSurfDataService`

The deterministic fixture implementation of `SurfDataServing` used for previews,
demos, tests, and stable UI work.

`SurfSpotCatalog`

The curated in-code surf spot catalog used by the current live nearby/search
path.

`OpenMeteoMarineClient`

The provider client for marine forecast data.

`OpenMeteoWeatherClient`

The provider client for weather forecast data.

`NOAACoopsTideClient`

The provider client for tide predictions and tide station selection.

`SurfScoreProvider`

The simple heuristic score calculator for surf conditions.

`InMemorySurfReportCache`

The actor cache that coalesces duplicate report requests and expires reports by
TTL.

`AppLocationProvider`

The app's CoreLocation wrapper and fallback-location policy holder.

`MapViewModel`

The main map screen state object. It loads nearby beaches and summaries.

`BeachDetailViewModel`

The detail screen state object. It loads a full surf report for one beach.

`SurfFormat`

UI formatting helpers for distances, temperatures, wave ranges, wind, compass,
and row strings.

## Final Setup Checklist For Agents

Before saying the project is set up:

1. Confirm `tuist version`.
2. Confirm `xcodebuild -version`.
3. Confirm `xcodebuild -showsdks`.
4. Confirm `xcrun simctl list runtimes` if an iOS simulator destination is
   involved.
5. Confirm the selected Xcode supports `Project.swift` deployment targets, or
   explicitly adapt `Project.swift` and `Makefile` to the installed Xcode.
6. Run `make help`.
7. Run `make generate`.
8. Confirm `Waves.xcworkspace` exists locally.
9. Run `make build` or explain exactly why it cannot run on the current machine.
10. Run `make test` or explain exactly why it cannot run on the current machine.
11. Run `make test SCHEME=WavesDataService` or explain exactly why it cannot run
   on the current machine.
12. Report the exact command outputs that prove setup status.
13. Do not commit generated workspace, derived data, or `.xcresult` bundles.

Before saying a code change is complete:

1. Identify the behavior changed.
2. Identify the tests that cover it.
3. Run focused tests if appropriate.
4. Run `make test` if the change affects app behavior.
5. Run `make test SCHEME=WavesDataService` if the change affects data-service
   behavior or shared models.
6. Check `git status --short`.
7. Summarize verified facts separately from assumptions.
