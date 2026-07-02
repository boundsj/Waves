# Waves Design Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

> [!IMPORTANT]
> Historical toolchain note: this plan was written against the author's local
> Xcode/Tuist setup. If a learner or agent is running standard release Xcode at
> `/Applications/Xcode.app`, especially with iOS 26 rather than iOS 27, follow
> the current setup guidance in `README.md` and
> `docs/AGENT_XCODE_TEACHING_GUIDE.md`: inspect the installed SDKs, adapt
> `Project.swift` deployment targets and the Makefile `XCODE` default if needed,
> regenerate with Tuist, and do not edit generated Xcode files.

**Goal:** Replace the surf-service harness with the full Map + Nearby sheet + Beach detail experience specified in `/Users/jesse/Developer/contexts/Waves/design_handoff`.

**Architecture:** Keep the app SwiftUI-native: `WavesApp` wires one `SurfDataServing`, `MapScreen` owns a `@State` `MapViewModel`, and detail navigation loads a `SurfReport` through `BeachDetailViewModel`. Presentation mapping lives in small formatter/style files so views bind real `WavesDataService` models without reimplementing service scoring rules.

**Tech Stack:** Swift 6, SwiftUI Observation, MapKit, CoreLocation, Charts, Tuist, `WavesDataService`, Swift Testing, Xcode simulator.

---

## File Structure

- Modify `Project.swift`: iOS and macOS location usage strings, bundled font resources, and app target source/resource wiring if needed.
- Modify `Waves/Waves.entitlements`: macOS sandbox location entitlement.
- Replace `Waves/ContentView.swift` with `WavesApp.swift` and feature files under `Waves/App`, `Waves/DesignSystem`, `Waves/Location`, `Waves/Map`, `Waves/Detail`, and `Waves/PreviewSupport`.
- Modify `WavesTests/WavesTests.swift` and add focused tests for formatting, weather/UV lookup, fixture service, and view-model state transitions.
- Add font files under `Waves/Resources/Fonts` if the Google Fonts download succeeds; otherwise use the same font API with system fallback and leave the app runnable.

## Task 1: Design Tokens, Formatting, and Location Bootstrap

**Files:**
- Create: `Waves/DesignSystem/WavesStyle.swift`
- Create: `Waves/DesignSystem/SurfPresentation.swift`
- Create: `Waves/Location/AppLocationProvider.swift`
- Modify: `Project.swift`
- Test: `WavesTests/WavesTests.swift`

- [ ] **Step 1: Write failing formatter and lookup tests**

```swift
@Test func formattersMatchDesignHandoffExamples() {
    #expect(SurfFormat.distance(1_287.472) == "0.8 mi")
    #expect(SurfFormat.temperatureFahrenheit(fromCelsius: 15) == "59°")
    #expect(SurfFormat.waveRange(WaveHeightRange(minFeet: 3.6, maxFeet: 5.7)) == "4–6 ft")
    #expect(SurfFormat.compass(315) == "NW")
}

@Test func weatherAndUvPresentationMatchesHandoffBands() {
    #expect(WeatherPresentation(code: 0).label == "Sunny")
    #expect(WeatherPresentation(code: 45).symbolName == "cloud.fog.fill")
    #expect(UVPresentation(index: 8.2).label == "Very high")
}
```

- [ ] **Step 2: Verify RED**

Run: `make test DESTINATION='platform=macOS'`

Expected: compile/test failure because `SurfFormat`, `WeatherPresentation`, and `UVPresentation` do not exist.

- [ ] **Step 3: Implement minimal presentation helpers**

Create `SurfFormat`, `WeatherPresentation`, `UVPresentation`, `SurfScoreTier` presentation extension, and color/font namespace matching the handoff tokens.

- [ ] **Step 4: Add app-start location request plumbing**

Create `AppLocationProvider` wrapping `CLLocationManager`, request when-in-use authorization on app start, and expose `.santaCruzFallback` for simulator and denied/unavailable states. Add `NSLocationWhenInUseUsageDescription` for iOS/iPadOS, `NSLocationUsageDescription` for macOS, and the `com.apple.security.personal-information.location` entitlement in `Waves/Waves.entitlements` so the default macOS verification path and the iOS simulator both exercise a valid permission setup.

- [ ] **Step 5: Verify GREEN, autoreview, commit**

Run: `make test DESTINATION='platform=macOS'`

Run: `/Users/jesse/Developer/SkillRefs/agent-skills/autoreview/scripts/autoreview --mode local`

Commit: `git add Project.swift Waves WavesTests docs/superpowers/plans/2026-07-01-waves-design-implementation.md && git commit -m "feat: add Waves design foundations"`

## Task 2: Fakeable Surf Data and Map View Model

**Files:**
- Create: `Waves/PreviewSupport/FixtureSurfDataService.swift`
- Create: `Waves/Map/MapViewModel.swift`
- Test: `WavesTests/WavesTests.swift`

- [ ] **Step 1: Write failing view-model tests**

```swift
@MainActor
@Test func mapViewModelLoadsNearbySummariesSortedByDistance() async throws {
    let viewModel = MapViewModel(service: FixtureSurfDataService(), locationProvider: .previewSantaCruz)
    await viewModel.loadNearby()
    #expect(viewModel.summaries.map(\.beach.name).prefix(2) == ["Twin Lakes Beach", "Steamer Lane"])
    #expect(viewModel.phase == .loaded)
}

@MainActor
@Test func mapViewModelFallsBackToSantaCruzWhenLocationUnavailable() async throws {
    let viewModel = MapViewModel(service: FixtureSurfDataService(), locationProvider: .unavailablePreview)
    await viewModel.loadNearby()
    #expect(viewModel.localityName == "Santa Cruz")
    #expect(viewModel.summaries.count == 6)
}
```

- [ ] **Step 2: Verify RED**

Run: `make test DESTINATION='platform=macOS'`

Expected: compile failure because fixture service and map view model do not exist.

- [ ] **Step 3: Implement fixture service and view model**

Use the six prototype beaches, realistic Santa Cruz coordinates, score tiers from fixtures, and report fixtures with hourly/tide data. Keep fixture injection available for simulator debugging without changing the production `SurfDataService` default.

- [ ] **Step 4: Verify GREEN, autoreview, commit**

Run: `make test DESTINATION='platform=macOS'`

Run: `/Users/jesse/Developer/SkillRefs/agent-skills/autoreview/scripts/autoreview --mode local`

Commit: `git add Waves WavesTests && git commit -m "feat: load nearby surf summaries"`

## Task 3: Map Screen and Permanent Nearby Sheet

**Files:**
- Create: `Waves/Map/MapScreen.swift`
- Create: `Waves/Map/NearbySheet.swift`
- Create: `Waves/Map/BeachRow.swift`
- Create: `Waves/Map/ScoreAnnotation.swift`
- Modify: `Waves/WavesApp.swift`
- Test: `WavesTests/WavesTests.swift`

- [ ] **Step 1: Write failing smoke tests**

```swift
@MainActor
@Test func mapScreenCanBeCreatedWithFixtureDependencies() {
    _ = MapScreen(service: FixtureSurfDataService(), locationProvider: .previewSantaCruz)
}
```

- [ ] **Step 2: Verify RED**

Run: `make test DESTINATION='platform=macOS'`

Expected: compile failure because `MapScreen` does not exist.

- [ ] **Step 3: Implement map UI**

Build a full-screen MapKit map with score annotations, pulsing user marker, search pill, locate button, permanent sheet with `.fraction(0.22)`, `.fraction(0.5)`, `.large`, skeleton rows, empty state, and row/pin navigation.

- [ ] **Step 4: Simulator verify, autoreview, commit**

Run: `make test DESTINATION='platform=macOS'`

Run: XcodeBuildMCP simulator build/run for scheme `Waves`, then inspect screenshot for map, top controls, and nearby sheet.

Run: `/Users/jesse/Developer/SkillRefs/agent-skills/autoreview/scripts/autoreview --mode local`

Commit: `git add Waves WavesTests && git commit -m "feat: build Waves map screen"`

## Task 4: Beach Detail Screen

**Files:**
- Create: `Waves/Detail/BeachDetailViewModel.swift`
- Create: `Waves/Detail/BeachDetailScreen.swift`
- Create: `Waves/Detail/TideCurveView.swift`
- Create: `Waves/Detail/WaveForecastBars.swift`
- Test: `WavesTests/WavesTests.swift`

- [ ] **Step 1: Write failing detail tests**

```swift
@MainActor
@Test func detailViewModelLoadsReportForSelectedBeach() async throws {
    let summary = FixtureSurfDataService.sampleSummaries[1]
    let viewModel = BeachDetailViewModel(summary: summary, service: FixtureSurfDataService())
    await viewModel.load()
    #expect(viewModel.report?.location.name == "Steamer Lane")
    #expect(viewModel.phase == .loaded)
}
```

- [ ] **Step 2: Verify RED**

Run: `make test DESTINATION='platform=macOS'`

Expected: compile failure because the detail view model does not exist.

- [ ] **Step 3: Implement detail UI**

Build the 342pt gradient hero, glass top buttons, score ring, weather/UV chips, blurb lookup, 4-up stat tiles, surf rating card, optional tide card empty state, tide curve, six-bucket wave forecast bars, and attribution footer.

- [ ] **Step 4: Simulator verify, autoreview, commit**

Run: `make test DESTINATION='platform=macOS'`

Run simulator build, tap a beach row/pin, and inspect screenshot for hero, cards, tide, forecast bars, and back navigation.

Run: `/Users/jesse/Developer/SkillRefs/agent-skills/autoreview/scripts/autoreview --mode local`

Commit: `git add Waves WavesTests && git commit -m "feat: build beach detail screen"`

## Task 5: Full Simulator QA and Polish

**Files:**
- Modify: touched app files only.
- Test: all app and data-service tests.

- [ ] **Step 1: Run full tests**

Run: `make test DESTINATION='platform=macOS'`

- [ ] **Step 2: Run iOS simulator with fake location**

Use XcodeBuildMCP to set the simulator location near Santa Cruz or rely on `AppLocationProvider.santaCruzFallback` when simulator location is unavailable. Launch the app and verify initial permission request path, map recentering, sheet detents, row navigation, detail load, and back navigation.

- [ ] **Step 3: Fix visual or runtime issues with test-first coverage where behavior changed**

Add or adjust tests before production changes for formatters, state transitions, service fallback, and navigation model behavior.

- [ ] **Step 4: Final autoreview and readiness commit**

Run: `/Users/jesse/Developer/SkillRefs/agent-skills/autoreview/scripts/autoreview --mode local` if there are dirty changes, otherwise review `HEAD` with `--mode commit --commit HEAD`.

Commit any final polish as `git commit -m "polish: prepare Waves design for QA"`.

## Self-Review

- Spec coverage: map, permanent nearby sheet, score pins, location pulse, top controls, data-bound rows, detail hero, cards, tide empty state, forecast bars, permissions, and attribution are covered.
- Open questions resolved for v1: search pill remains placeholder, favorite heart remains decorative, blurb uses a tier-keyed lookup, low-confidence score is not an alert, imperial units are used, attribution appears as footer copy.
- Placeholder scan: no task uses TBD/TODO/fill-later language.
