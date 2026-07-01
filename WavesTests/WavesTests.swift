import Testing
@testable import Waves

@MainActor
struct WavesTests {
    @Test func contentViewCanBeCreated() {
        _ = ContentView()
    }
}
