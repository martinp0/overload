import AppIntents
import Foundation

/// Opens Overload on the Saved tab so today's workout can be started on Apple Watch.
/// Used by the home-screen widget button, Shortcuts, and the `overload://start` deep link.
struct StartTodayWorkoutIntent: AppIntent {
    static var title: LocalizedStringResource = "Start Today's Workout"
    static var description = IntentDescription("Opens Overload so you can start today's workout on Apple Watch.")
    static var openAppWhenRun = true

    func perform() async throws -> some IntentResult & OpensIntent {
        .result(opensIntent: OpenURLIntent(WidgetDeepLink.startURL))
    }
}
