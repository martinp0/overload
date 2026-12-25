import AppIntents
import SwiftUI
import WidgetKit

struct OverloadEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct OverloadTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> OverloadEntry {
        OverloadEntry(date: Date(), snapshot: .preview)
    }

    func getSnapshot(in context: Context, completion: @escaping (OverloadEntry) -> Void) {
        let snapshot = context.isPreview ? WidgetSnapshot.preview : WidgetSnapshotStore.loadFromAppGroup()
        completion(OverloadEntry(date: Date(), snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<OverloadEntry>) -> Void) {
        let now = Date()
        let snapshot = WidgetSnapshotStore.loadFromAppGroup()
        let nextMidnight = Calendar.current.nextDate(
            after: now,
            matching: DateComponents(hour: 0, minute: 1),
            matchingPolicy: .nextTime
        ) ?? now.addingTimeInterval(60 * 60)
        completion(Timeline(entries: [OverloadEntry(date: now, snapshot: snapshot)], policy: .after(nextMidnight)))
    }
}

struct OverloadWidget: Widget {
    let kind = "OverloadWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: OverloadTimelineProvider()) { entry in
            OverloadWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetBackground() }
        }
        .configurationDisplayName("Overload")
        .description("Weekly streak, last workout, and a quick start.")
        .supportedFamilies([
            .systemSmall, .systemMedium,
            .accessoryCircular, .accessoryRectangular, .accessoryInline,
        ])
    }
}

extension WidgetSnapshot {
    /// Gallery preview before the app has written a real snapshot.
    static let preview = WidgetSnapshot(
        generatedAt: 0,
        unit: .kg,
        hasWorkouts: true,
        weekWorkoutCount: 2,
        weeklyTarget: 3,
        weeklyStreak: 4,
        featuredWorkout: WidgetWorkoutSummary(
            id: "preview",
            name: "Push",
            startedAt: EpochMS(Date().timeIntervalSince1970 * 1000),
            finishedAt: nil,
            exerciseCount: 6,
            workingSets: 18,
            volumeKg: 8420,
            isToday: true
        ),
        startURL: WidgetDeepLink.startURL.absoluteString,
        historyURL: WidgetDeepLink.historyURL.absoluteString
    )
}
