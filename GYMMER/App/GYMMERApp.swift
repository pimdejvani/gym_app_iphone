import SwiftUI

@main
struct GYMMERApp: App {
    @StateObject private var container = AppContainer.makeLive()

    var body: some Scene {
        WindowGroup {
            WorkoutScreen(state: container.workoutScreenState)
                .preferredColorScheme(.dark)
        }
    }
}
