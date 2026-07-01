import ProjectDescription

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
            destinations: [.iPhone, .iPad, .mac, .appleVision],
            product: .app,
            bundleId: "devplaceholder.$(PROJECT_UNIQUE_VALUE:identifier).$(PRODUCT_NAME:identifier)",
            deploymentTargets: .multiplatform(iOS: "27.0", macOS: "26.5.1", visionOS: "27.0"),
            infoPlist: .extendingDefault(with: [:]),
            sources: ["Waves/**"],
            settings: .settings(base: [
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
            ])
        ),
        .target(
            name: "WavesTests",
            destinations: [.iPhone, .iPad, .mac, .appleVision],
            product: .unitTests,
            bundleId: "devplaceholder.$(PROJECT_UNIQUE_VALUE:identifier).$(PRODUCT_NAME:identifier)",
            deploymentTargets: .multiplatform(iOS: "27.0", macOS: "26.5.1", visionOS: "27.0"),
            sources: ["WavesTests/**"],
            dependencies: [.target(name: "Waves")]
        )
    ]
)
