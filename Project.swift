import ProjectDescription

let destinations: Destinations = [.iPhone, .iPad, .mac, .appleVision]
let deploymentTargets: DeploymentTargets = .multiplatform(
    iOS: "27.0",
    macOS: "26.5.1",
    visionOS: "27.0"
)

let swiftLanguageSettings: SettingsDictionary = [
    "SWIFT_VERSION": "6.0",
]

let baseAppSettings: SettingsDictionary = [
    "CODE_SIGN_STYLE": "Automatic",
    "CODE_SIGN_ENTITLEMENTS[sdk=macosx*]": "Waves/Waves.entitlements",
    "CURRENT_PROJECT_VERSION": "1",
    "ENABLE_APP_SANDBOX": "YES",
    "ENABLE_PREVIEWS": "YES",
    "ENABLE_USER_SELECTED_FILES": "readonly",
    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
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
        base: swiftLanguageSettings,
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
            infoPlist: .extendingDefault(with: [
                "UIAppFonts": .array([
                    .string("BricolageGrotesque-Bold.ttf"),
                    .string("HankenGrotesk-Regular.ttf"),
                    .string("HankenGrotesk-Medium.ttf"),
                    .string("HankenGrotesk-SemiBold.ttf"),
                    .string("HankenGrotesk-Bold.ttf"),
                ]),
                "NSLocationUsageDescription": "Waves uses your location to find nearby beaches and surf conditions.",
                "NSLocationWhenInUseUsageDescription": "Waves uses your location to find nearby beaches and surf conditions.",
                "UILaunchScreen": .dictionary([:]),
            ]),
            sources: ["Waves/**"],
            resources: ["Waves/Resources/**"],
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
