import XCTest
#if canImport(OverloadShared)
@testable import OverloadShared
#endif

final class WidgetSnapshotTests: XCTestCase {
    private var calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        cal.locale = Locale(identifier: "en_US_POSIX")
        cal.firstWeekday = 2
        return cal
    }()

    /// Friday 25 Dec 2026 12:00 UTC. The Monday-start week begins 21 Dec 2026.
    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 12))!
    }

    func testEmptySnapshotBeforeFirstWorkout() {
        let snapshot = WidgetSnapshotBuilder.make(history: [], unit: .kg, now: now, calendar: calendar)
        XCTAssertFalse(snapshot.hasWorkouts)
        XCTAssertTrue(snapshot.isEmpty)
        XCTAssertNil(snapshot.featuredWorkout)
        XCTAssertEqual(snapshot.weekWorkoutCount, 0)
        XCTAssertEqual(snapshot.weeklyTarget, WidgetSnapshotBuilder.defaultWeeklyTarget)
        XCTAssertEqual(snapshot.weeklyStreak, 0)
        XCTAssertEqual(snapshot.startURL, "overload://start")
        XCTAssertEqual(WidgetSnapshot.empty.isEmpty, true)
    }

    func testSnapshotSerializationRoundTrip() throws {
        let workout = makeWorkout(id: "w1", name: "Push", day: 25, volumeKg: 100, reps: 5)
        let snapshot = WidgetSnapshotBuilder.make(history: [workout], unit: .lb, weeklyTarget: 4, now: now, calendar: calendar)
        let data = try WidgetSnapshotCoding.encode(snapshot)
        let decoded = try WidgetSnapshotCoding.decode(data)
        XCTAssertEqual(decoded, snapshot)
        XCTAssertEqual(decoded.unit, .lb)
        XCTAssertEqual(decoded.featuredWorkout?.name, "Push")
        XCTAssertEqual(decoded.featuredWorkout?.volumeKg, 500)
        XCTAssertEqual(decoded.featuredWorkout?.workingSets, 1)
        XCTAssertEqual(decoded.featuredWorkout?.isToday, true)
    }

    func testStoreSaveAndLoadFromDirectory() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("overload-widget-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        XCTAssertEqual(WidgetSnapshotStore.load(from: dir), .empty)

        let workout = makeWorkout(id: "w2", name: "Pull", day: 24, volumeKg: 80, reps: 8)
        let snapshot = WidgetSnapshotBuilder.make(history: [workout], unit: .kg, now: now, calendar: calendar)
        try WidgetSnapshotStore.save(snapshot, to: dir)
        XCTAssertEqual(WidgetSnapshotStore.load(from: dir), snapshot)
    }

    func testWeekCountUsesMondayStartAndIgnoresPreviousWeek() {
        let monday = makeWorkout(id: "mon", name: "Legs", day: 21, volumeKg: 60, reps: 5)
        let friday = makeWorkout(id: "fri", name: "Push", day: 25, volumeKg: 70, reps: 5)
        let previousSunday = makeWorkout(id: "sun", name: "Arms", day: 20, volumeKg: 40, reps: 5)
        let history = [friday, monday, previousSunday]

        let snapshot = WidgetSnapshotBuilder.make(history: history, unit: .kg, now: now, calendar: calendar)
        XCTAssertEqual(snapshot.weekWorkoutCount, 2)
        XCTAssertEqual(WidgetWeek.workoutCount(in: history, weekStarting: WidgetWeek.start(of: now, calendar: calendar), calendar: calendar), 2)
        XCTAssertEqual(snapshot.featuredWorkout?.id, "fri")
        XCTAssertEqual(snapshot.featuredWorkout?.isToday, true)
    }

    func testFeaturedWorkoutFallsBackToLastWhenNoneToday() {
        let earlier = makeWorkout(id: "wed", name: "Upper", day: 23, volumeKg: 50, reps: 6)
        let snapshot = WidgetSnapshotBuilder.make(history: [earlier], unit: .kg, now: now, calendar: calendar)
        XCTAssertEqual(snapshot.featuredWorkout?.name, "Upper")
        XCTAssertEqual(snapshot.featuredWorkout?.isToday, false)
        XCTAssertEqual(snapshot.weekWorkoutCount, 1)
    }

    func testWeeklyStreakCountsCompletedTargetWeeks() {
        // Target 2. Current week has 1 (in progress). Previous two weeks each have 2.
        var history: [Workout] = [
            makeWorkout(id: "c1", name: "Push", day: 22, volumeKg: 50, reps: 5),
        ]
        history += weekWorkouts(weekMondayDay: 14, count: 2, prefix: "p")
        history += weekWorkouts(weekMondayDay: 7, count: 2, prefix: "q")
        history += [makeWorkout(id: "old", name: "Easy", day: 2, month: 12, volumeKg: 20, reps: 5)]

        let streak = WidgetSnapshotBuilder.weeklyStreak(history: history, weeklyTarget: 2, now: now, calendar: calendar)
        XCTAssertEqual(streak, 2)

        let snapshot = WidgetSnapshotBuilder.make(history: history, unit: .kg, weeklyTarget: 2, now: now, calendar: calendar)
        XCTAssertEqual(snapshot.weekWorkoutCount, 1)
        XCTAssertEqual(snapshot.weeklyStreak, 2)
        XCTAssertEqual(snapshot.weekProgressLabel, "1/2")
    }

    func testWeeklyStreakIncludesCurrentWeekOnceTargetIsMet() {
        var history = weekWorkouts(weekMondayDay: 21, count: 3, prefix: "now")
        history += weekWorkouts(weekMondayDay: 14, count: 3, prefix: "prev")
        let streak = WidgetSnapshotBuilder.weeklyStreak(history: history, weeklyTarget: 3, now: now, calendar: calendar)
        XCTAssertEqual(streak, 2)
    }

    func testWeeklyStreakBreaksWhenAWeekMissesTarget() {
        var history = weekWorkouts(weekMondayDay: 14, count: 3, prefix: "ok")
        history += [makeWorkout(id: "miss", name: "Short", day: 8, volumeKg: 30, reps: 5)]
        history += weekWorkouts(weekMondayDay: 1, count: 3, prefix: "old") // December 2026 starts Tuesday; Monday of that week is 30 Nov
        let streak = WidgetSnapshotBuilder.weeklyStreak(history: history, weeklyTarget: 3, now: now, calendar: calendar)
        XCTAssertEqual(streak, 1)
    }

    func testDeepLinkParsing() {
        XCTAssertEqual(WidgetDeepLink.parse(URL(string: "overload://start")!), .start)
        XCTAssertEqual(WidgetDeepLink.parse(URL(string: "overload://history")!), .history)
        XCTAssertEqual(WidgetDeepLink.parse("overload://start"), .start)
        XCTAssertEqual(WidgetDeepLink.parse(URL(string: "OVERLOAD://START")!), .start)
        XCTAssertEqual(WidgetDeepLink.parse(URL(string: "overload:///history")!), .history)
        XCTAssertNil(WidgetDeepLink.parse(URL(string: "https://example.com/start")!))
        XCTAssertNil(WidgetDeepLink.parse(URL(string: "overload://settings")!))
        XCTAssertNil(WidgetDeepLink.parse("not a url"))
        XCTAssertEqual(WidgetDeepLink.start.url.absoluteString, "overload://start")
        XCTAssertEqual(WidgetDeepLink.history.url.absoluteString, "overload://history")
    }

    func testWeeklyTargetReadsBackupSettings() {
        var backup = OverloadBackup.empty
        backup.settings = .object(["weeklyTarget": .number(5), "unit": .string("kg")])
        XCTAssertEqual(WidgetSnapshotBuilder.weeklyTarget(from: backup), 5)
        XCTAssertEqual(WidgetSnapshotBuilder.weeklyTarget(from: .empty), 3)
    }

    // MARK: Fixtures

    private func weekWorkouts(weekMondayDay: Int, count: Int, prefix: String) -> [Workout] {
        (0..<count).map { i in
            makeWorkout(id: "\(prefix)\(i)", name: "Day \(i)", day: weekMondayDay + i, volumeKg: 40, reps: 5)
        }
    }

    private func makeWorkout(id: String, name: String, day: Int, month: Int = 12, volumeKg: Double, reps: Double) -> Workout {
        let date = calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 18))!
        let started = EpochMS(date.timeIntervalSince1970 * 1000)
        return Workout(
            id: id,
            name: name,
            split: nil,
            startedAt: started,
            finishedAt: started + 45 * 60_000,
            exercises: [
                WorkoutExercise(exId: "bench", name: "Bench", min: 8, max: 12, rest: 90,
                                sets: [SetEntry(w: volumeKg, r: reps, s: nil, wu: false)]),
            ],
            records: nil,
            health: nil
        )
    }
}
