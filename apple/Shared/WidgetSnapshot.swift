import Foundation

/// App Group used by the iPhone app and the WidgetKit extension. The widget never reads the
/// Documents backup; the app writes a small snapshot here after every history change.
enum WidgetAppGroup {
    static let identifier = "group.cz.martinpohl.overload"
    static let snapshotFileName = "widget-snapshot.json"
}

/// Compact last/today workout shown on the widget. Volume is stored in kilograms, like history.
struct WidgetWorkoutSummary: Codable, Hashable, Sendable {
    var id: String
    var name: String
    var startedAt: EpochMS
    var finishedAt: EpochMS?
    var exerciseCount: Int
    var workingSets: Int
    var volumeKg: Double
    /// True when `startedAt` falls on the same local calendar day as the snapshot.
    var isToday: Bool
}

/// Everything the widget needs, written by the iPhone app into the App Group container.
struct WidgetSnapshot: Codable, Hashable, Sendable {
    var generatedAt: EpochMS
    var unit: WeightUnit
    var hasWorkouts: Bool
    var weekWorkoutCount: Int
    var weeklyTarget: Int
    var weeklyStreak: Int
    var featuredWorkout: WidgetWorkoutSummary?
    var startURL: String
    var historyURL: String

    static let empty = WidgetSnapshot(
        generatedAt: 0,
        unit: .kg,
        hasWorkouts: false,
        weekWorkoutCount: 0,
        weeklyTarget: WidgetSnapshotBuilder.defaultWeeklyTarget,
        weeklyStreak: 0,
        featuredWorkout: nil,
        startURL: WidgetDeepLink.startURL.absoluteString,
        historyURL: WidgetDeepLink.historyURL.absoluteString
    )

    var isEmpty: Bool { !hasWorkouts || featuredWorkout == nil }

    var weekProgressLabel: String { "\(weekWorkoutCount)/\(weeklyTarget)" }
}

/// Deep links opened by the widget and by `StartTodayWorkoutIntent`.
enum WidgetDeepLink: String, Equatable, Sendable {
    case start
    case history

    static let scheme = "overload"
    static let startURL = URL(string: "overload://start")!
    static let historyURL = URL(string: "overload://history")!

    var url: URL {
        switch self {
        case .start: return Self.startURL
        case .history: return Self.historyURL
        }
    }

    /// Accepts `overload://start`, `overload://history`, and the same hosts as a path.
    static func parse(_ url: URL) -> WidgetDeepLink? {
        guard url.scheme?.lowercased() == scheme else { return nil }
        let host = (url.host ?? "").lowercased()
        let path = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")).lowercased()
        let token = host.isEmpty ? path : host
        return WidgetDeepLink(rawValue: token)
    }

    static func parse(_ string: String) -> WidgetDeepLink? {
        guard let url = URL(string: string) else { return nil }
        return parse(url)
    }
}

/// Monday-start weeks, matching `mondayOf()` in `js/views/history.js`.
enum WidgetWeek {
    static func calendar(_ base: Calendar = .current) -> Calendar {
        var cal = base
        cal.firstWeekday = 2
        return cal
    }

    static func start(of date: Date, calendar: Calendar = .current) -> Date {
        let cal = Self.calendar(calendar)
        let day = cal.startOfDay(for: date)
        let weekday = cal.component(.weekday, from: day)
        // weekday: 1 = Sunday … 7 = Saturday. Monday-start offset is (weekday + 5) % 7.
        let daysFromMonday = (weekday + 5) % 7
        return cal.date(byAdding: .day, value: -daysFromMonday, to: day) ?? day
    }

    static func end(ofWeekStarting start: Date, calendar: Calendar = .current) -> Date {
        Self.calendar(calendar).date(byAdding: .day, value: 7, to: start) ?? start
    }

    static func contains(_ startedAt: EpochMS, weekStarting start: Date, calendar: Calendar = .current) -> Bool {
        let t = startedAt.date
        return t >= start && t < end(ofWeekStarting: start, calendar: calendar)
    }

    static func workoutCount(in history: [Workout], weekStarting start: Date, calendar: Calendar = .current) -> Int {
        history.filter { contains($0.startedAt, weekStarting: start, calendar: calendar) }.count
    }
}

enum WidgetSnapshotBuilder {
    /// Used when backup settings do not name a weekly target. Basic tracking stays free.
    static let defaultWeeklyTarget = 3

    static func weeklyTarget(from backup: OverloadBackup) -> Int {
        if let n = backup.settings?["weeklyTarget"]?.numberValue, n >= 1 {
            return Int(n.rounded(.towardZero))
        }
        return defaultWeeklyTarget
    }

    /// Consecutive Monday-start weeks that reached `weeklyTarget`. The current week counts
    /// once it has already hit the target; otherwise the streak is the run of previous weeks.
    static func weeklyStreak(history: [Workout], weeklyTarget: Int, now: Date = Date(),
                             calendar: Calendar = .current) -> Int {
        let target = max(1, weeklyTarget)
        let cal = WidgetWeek.calendar(calendar)
        var cursor = WidgetWeek.start(of: now, calendar: cal)
        let thisWeek = WidgetWeek.workoutCount(in: history, weekStarting: cursor, calendar: cal)
        if thisWeek < target {
            guard let previous = cal.date(byAdding: .day, value: -7, to: cursor) else { return 0 }
            cursor = previous
        }
        var streak = 0
        while WidgetWeek.workoutCount(in: history, weekStarting: cursor, calendar: cal) >= target {
            streak += 1
            guard let previous = cal.date(byAdding: .day, value: -7, to: cursor) else { break }
            cursor = previous
        }
        return streak
    }

    static func make(history: [Workout], unit: WeightUnit, weeklyTarget: Int = defaultWeeklyTarget,
                     now: Date = Date(), calendar: Calendar = .current) -> WidgetSnapshot {
        let target = max(1, weeklyTarget)
        let cal = calendar
        let weekStart = WidgetWeek.start(of: now, calendar: cal)
        let weekCount = WidgetWeek.workoutCount(in: history, weekStarting: weekStart, calendar: cal)
        let sorted = history.sorted { $0.startedAt > $1.startedAt }
        let todayStart = cal.startOfDay(for: now)
        let tomorrow = cal.date(byAdding: .day, value: 1, to: todayStart) ?? now
        let today = sorted.first { $0.startedAt.date >= todayStart && $0.startedAt.date < tomorrow }
        let featured = today ?? sorted.first
        let summary = featured.map { workout -> WidgetWorkoutSummary in
            let stats = Engine.stats(workout)
            return WidgetWorkoutSummary(
                id: workout.id,
                name: workout.name,
                startedAt: workout.startedAt,
                finishedAt: workout.finishedAt,
                exerciseCount: workout.exercises.count,
                workingSets: stats.sets,
                volumeKg: stats.volume,
                isToday: today?.id == workout.id
            )
        }
        return WidgetSnapshot(
            generatedAt: EpochMS(now.timeIntervalSince1970 * 1000),
            unit: unit,
            hasWorkouts: !sorted.isEmpty,
            weekWorkoutCount: weekCount,
            weeklyTarget: target,
            weeklyStreak: weeklyStreak(history: history, weeklyTarget: target, now: now, calendar: cal),
            featuredWorkout: summary,
            startURL: WidgetDeepLink.startURL.absoluteString,
            historyURL: WidgetDeepLink.historyURL.absoluteString
        )
    }

    static func make(from backup: OverloadBackup, now: Date = Date(), calendar: Calendar = .current) -> WidgetSnapshot {
        make(history: backup.history, unit: backup.unit, weeklyTarget: weeklyTarget(from: backup),
             now: now, calendar: calendar)
    }
}

enum WidgetSnapshotCoding {
    static func encode(_ snapshot: WidgetSnapshot) throws -> Data {
        try JSONCoding.encoder.encode(snapshot)
    }

    static func decode(_ data: Data) throws -> WidgetSnapshot {
        try JSONCoding.decoder.decode(WidgetSnapshot.self, from: data)
    }
}

/// JSON file in a directory (App Group container in the apps, a temp folder in tests).
enum WidgetSnapshotStore {
    static func fileURL(in directory: URL) -> URL {
        directory.appendingPathComponent(WidgetAppGroup.snapshotFileName)
    }

    static func appGroupDirectory() -> URL? {
        #if os(iOS) || os(watchOS) || os(macOS) || os(tvOS) || os(visionOS)
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: WidgetAppGroup.identifier)
        #else
        nil
        #endif
    }

    @discardableResult
    static func save(_ snapshot: WidgetSnapshot, to directory: URL) throws -> URL {
        let url = fileURL(in: directory)
        try WidgetSnapshotCoding.encode(snapshot).write(to: url, options: [.atomic])
        return url
    }

    static func load(from directory: URL) -> WidgetSnapshot {
        let url = fileURL(in: directory)
        guard let raw = try? Data(contentsOf: url),
              let snapshot = try? WidgetSnapshotCoding.decode(raw) else { return .empty }
        return snapshot
    }

    static func loadFromAppGroup() -> WidgetSnapshot {
        guard let directory = appGroupDirectory() else { return .empty }
        return load(from: directory)
    }
}
