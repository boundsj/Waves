# Waves

Waves is a small personal surf and beach conditions app built as a learning
project. The app shows nearby beaches, lets the user inspect locations on a
map, and presents surf, marine, tide, and weather context for those spots.

This repo is also meant to be a reference for setting up a modern Xcode project
without committing generated Xcode files. The important idea is simple:
`Project.swift` is the source of truth, Tuist generates the Xcode workspace, and
the Makefile gives you a repeatable command surface.

## What This Project Teaches

- How to define an Xcode project with Tuist.
- How to keep generated `.xcodeproj` and `.xcworkspace` files out of source
  control.
- How to structure a small SwiftUI app with a separate local framework target.
- How to use `xcodebuild` from repeatable commands instead of relying only on
  Xcode UI state.
- How to test app code and service-layer code independently.
- How to keep public data integration simple for a personal project.

The strong recommendation: do not manually edit the generated Xcode project.
Edit `Project.swift`, regenerate the workspace, and let Tuist do the mechanical
work.

## Prerequisites

Install:

- Xcode
- Tuist
- Command line tools for Xcode

This project currently declares these deployment targets in `Project.swift`:

```swift
iOS: "27.0"
macOS: "26.5.1"
visionOS: "27.0"
```

Use an Xcode installation that supports those SDKs. The Makefile defaults to
`/Applications/Xcode-beta.app` and builds for macOS because simulator runtime
availability can lag behind the manifest targets.

> [!IMPORTANT]
> Agent/toolchain callout: if the learner has standard release Xcode installed
> at `/Applications/Xcode.app` and not the beta, do not treat the current iOS 27
> settings as sacred. First inspect the installed SDKs with
> `xcodebuild -version`, `xcodebuild -showsdks`, and
> `xcrun simctl list runtimes`. If the machine only supports iOS 26 or another
> earlier SDK, deliberately update the Tuist settings in `Project.swift` to
> deployment targets that Xcode understands, usually iOS 26.x for release Xcode
> 26, and point the Makefile's `XCODE` default at `/Applications/Xcode.app`.
> Then run `make generate` again. The durable lesson is adapting the generated
> project to the user's actual toolchain, not forcing every learner onto the
> original author's beta setup.

Verify your local tools:

```bash
xcodebuild -version
xcodebuild -showsdks
xcrun simctl list runtimes
xcode-select -p
tuist version
make help
```

## Quick Start

From the repo root:

```bash
make generate
make open
```

Then in Xcode:

1. Select the `Waves` scheme.
2. Pick a supported destination.
3. Build and run.

You can also build and test without opening Xcode:

```bash
make build
make test
```

If you want to use a different Xcode installation for one command:

```bash
make build XCODE=/Applications/Xcode.app
make test XCODE=/Applications/Xcode.app
```

For a learning setup where release Xcode is the intended toolchain, prefer
making that permanent in the sample project:

```make
XCODE ?= /Applications/Xcode.app
```

If release Xcode does not support the current deployment targets, update
`Project.swift` before generating the workspace. For example, an Xcode 26 setup
will usually need iOS and visionOS targets lowered from `27.0` to a supported
`26.x` value, or unsupported destinations removed while the learner is getting
started.

If you have the matching iOS simulator runtime installed:

```bash
make test DESTINATION='platform=iOS Simulator,name=iPhone 17 Pro'
```

## Project Structure

```text
Project.swift   Tuist project manifest. This defines the Xcode targets.
Tuist.swift     Minimal Tuist config.
Makefile        Main command surface for generate/open/build/test/clean.
Config/         Debug and Release xcconfig files.
Waves/          SwiftUI app target.
WavesTests/     App target tests.
Modules/        Local framework modules.
docs/           Longer reference docs and planning notes.
```

The main targets are:

```text
Waves                 SwiftUI app target.
WavesTests            Tests for app-level behavior.
WavesDataService      Local framework for surf, weather, tide, and beach data.
WavesDataServiceTests Tests for the data-service framework.
```

The app target depends on `WavesDataService`. That split is intentional. The UI
should present data and own interaction state; it should not parse NOAA or
Open-Meteo responses directly.

## How Xcode Setup Works

Generated Xcode files are ignored by Git:

```text
*.xcodeproj
*.xcworkspace
Derived/
DerivedData/
*.xcresult
```

That means a fresh checkout may not have a workspace until you generate one.
This is expected.

The usual workflow is:

```bash
make generate   # tuist generate --no-open
make open       # open Waves.xcworkspace in the configured Xcode
```

When changing targets, build settings, resources, entitlements, or dependencies,
edit `Project.swift` and regenerate:

```bash
make generate
```

If the generated workspace seems stale or broken:

```bash
make clean
make generate
```

## Useful Commands

```bash
make help       # Show available commands
make install    # Resolve Tuist dependencies
make generate   # Generate Waves.xcworkspace
make open       # Open the generated workspace
make edit       # Edit Tuist manifests in a temporary Xcode project
make clean      # Remove generated project/build artifacts
make build      # Build the Waves scheme
make test       # Run tests for the Waves scheme
```

To run the data-service test scheme:

```bash
make test SCHEME=WavesDataService
```

## Runtime Toggles

The app has a couple of launch switches that make local learning and UI work
easier:

```text
--use-fixture-surf-data
--use-santa-cruz-location
```

Equivalent environment variables:

```text
WAVES_USE_FIXTURE_SURF_DATA=1
WAVES_USE_SANTA_CRUZ_LOCATION=1
```

These are useful when you want deterministic UI behavior without depending on
live location prompts or network responses.

## Learning Path

If you are using this repo as a reference for your own Xcode project, read these
files in this order:

1. `Project.swift` to see how Tuist defines targets, destinations, settings,
   resources, and dependencies.
2. `Makefile` to see how generation, opening, building, and testing are wrapped
   in repeatable commands.
3. `Waves/ContentView.swift` to see app-root dependency selection.
4. `Modules/WavesDataService/Sources/WavesDataService/Public/SurfDataServing.swift`
   to see the service boundary the UI depends on.
5. `Modules/WavesDataService/Sources/WavesDataService/Public/SurfDataService.swift`
   to see how the actor coordinates provider calls, caching, scoring, and
   warnings.
6. `docs/AGENT_XCODE_TEACHING_GUIDE.md` for the longer reference guide.

The durable pattern to copy is not the surf domain. It is the project shape:
small app target, separate service module, clear public protocol, test fixtures,
and generated Xcode artifacts treated as build output.

## Data Sources

Waves is scoped for personal use, so it favors free public data and simple
client-side integration. The current service layer uses provider clients for:

- Open-Meteo marine forecasts
- Open-Meteo weather forecasts
- NOAA CO-OPS tide data
- MapKit beach/location search

Do not add commercial licensing machinery, account systems, or backend data
ingestion unless the project direction changes. For this app, that would be
premature complexity.

## Troubleshooting

If generation fails, run:

```bash
tuist version
make install
make generate
```

If build fails before Swift compilation starts, check the selected Xcode and
destination first:

```bash
xcodebuild -version
xcodebuild -showsdks
xcrun simctl list runtimes
xcode-select -p
make build XCODE=/Applications/Xcode.app
```

If simulator builds fail but macOS builds work, you probably have a simulator
runtime mismatch. Use a supported simulator destination or build the default
macOS destination while you sort out Xcode runtimes.

If `/Applications/Xcode-beta.app` does not exist, or if release Xcode only
supports iOS 26, change the project configuration intentionally:

1. Set `XCODE ?= /Applications/Xcode.app` in `Makefile`.
2. Lower `Project.swift` deployment targets to versions supported by
   `xcodebuild -showsdks`.
3. Remove destinations such as `.appleVision` only if the installed Xcode cannot
   support them and they are not needed for the lesson.
4. Run `make generate`.

Do not edit the generated `.xcodeproj` or `.xcworkspace` to paper over this.

If Xcode behaves strangely after manifest changes, regenerate rather than
manually repairing the workspace:

```bash
make clean
make generate
make open
```

## More Detail

For a deeper walkthrough of the Xcode/Tuist setup, architecture, runtime
toggles, and teaching notes, see:

```text
docs/AGENT_XCODE_TEACHING_GUIDE.md
```
