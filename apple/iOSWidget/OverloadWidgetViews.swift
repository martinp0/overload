import AppIntents
import SwiftUI
import WidgetKit

/// Design tokens from `css/app.css` and `OverloadApp` (light greys, dark ink, --blue accent).
enum WidgetPalette {
    static let accent = Color(red: 0x25 / 255, green: 0x63 / 255, blue: 0xd8 / 255)
    static let accentDark = Color(red: 0x32 / 255, green: 0x70 / 255, blue: 0xde / 255)
    static let ink = Color(red: 0x16 / 255, green: 0x19 / 255, blue: 0x1d / 255)
    static let inkDark = Color(red: 0xed / 255, green: 0xeb / 255, blue: 0xe5 / 255)
    static let ink2 = Color(red: 0x4a / 255, green: 0x51 / 255, blue: 0x5a / 255)
    static let ink2Dark = Color(red: 0xb3 / 255, green: 0xb8 / 255, blue: 0xbf / 255)
    static let bg = Color(red: 0xe8 / 255, green: 0xeb / 255, blue: 0xee / 255)
    static let bgDark = Color(red: 0x1c / 255, green: 0x1f / 255, blue: 0x24 / 255)
    static let surface = Color.white
    static let surfaceDark = Color(red: 0x26 / 255, green: 0x2a / 255, blue: 0x30 / 255)

    static func background(_ scheme: ColorScheme) -> Color { scheme == .dark ? bgDark : bg }
    static func primary(_ scheme: ColorScheme) -> Color { scheme == .dark ? inkDark : ink }
    static func secondary(_ scheme: ColorScheme) -> Color { scheme == .dark ? ink2Dark : ink2 }
    static func accent(_ scheme: ColorScheme) -> Color { scheme == .dark ? accentDark : accent }
    static func card(_ scheme: ColorScheme) -> Color { scheme == .dark ? surfaceDark : surface }
}

struct WidgetBackground: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryCircular, .accessoryRectangular, .accessoryInline:
            Color.clear
        default:
            WidgetPalette.background(scheme)
        }
    }
}

struct OverloadWidgetView: View {
    var entry: OverloadEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Group {
            switch family {
            case .systemSmall: SmallWidgetView(snapshot: entry.snapshot, scheme: scheme)
            case .systemMedium: MediumWidgetView(snapshot: entry.snapshot, scheme: scheme)
            case .accessoryCircular: AccessoryCircularView(snapshot: entry.snapshot)
            case .accessoryRectangular: AccessoryRectangularView(snapshot: entry.snapshot)
            case .accessoryInline: AccessoryInlineView(snapshot: entry.snapshot)
            default: SmallWidgetView(snapshot: entry.snapshot, scheme: scheme)
            }
        }
        .widgetURL(WidgetDeepLink.parse(entry.snapshot.startURL)?.url ?? WidgetDeepLink.startURL)
    }
}

private struct SmallWidgetView: View {
    let snapshot: WidgetSnapshot
    let scheme: ColorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            header
            if snapshot.isEmpty {
                emptyCopy
            } else {
                weekLine
                featured
            }
            Spacer(minLength: 0)
            startControl
        }
        .padding(2)
    }

    private var header: some View {
        HStack(spacing: 4) {
            Image(systemName: "dumbbell.fill")
                .foregroundStyle(WidgetPalette.accent(scheme))
            Text("Overload")
                .font(.caption.weight(.semibold))
                .foregroundStyle(WidgetPalette.secondary(scheme))
            Spacer(minLength: 0)
            if snapshot.weeklyStreak > 0 {
                Text("\(snapshot.weeklyStreak)w")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(WidgetPalette.accent(scheme))
            }
        }
    }

    private var weekLine: some View {
        Text("\(snapshot.weekProgressLabel) this week")
            .font(.headline)
            .foregroundStyle(WidgetPalette.primary(scheme))
    }

    @ViewBuilder private var featured: some View {
        if let w = snapshot.featuredWorkout {
            Text(w.isToday ? "Today · \(w.name)" : w.name)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(WidgetPalette.primary(scheme))
                .lineLimit(1)
            Text(featuredDetail(w, unit: snapshot.unit))
                .font(.caption2)
                .foregroundStyle(WidgetPalette.secondary(scheme))
                .lineLimit(1)
        }
    }

    private var emptyCopy: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("No workouts yet")
                .font(.headline)
                .foregroundStyle(WidgetPalette.primary(scheme))
            Text("Log one on Apple Watch, or import a backup.")
                .font(.caption2)
                .foregroundStyle(WidgetPalette.secondary(scheme))
        }
    }

    private var startControl: some View {
        Button(intent: StartTodayWorkoutIntent()) {
            Label(snapshot.isEmpty ? "Start workout" : "Start", systemImage: "play.fill")
                .font(.caption.weight(.semibold))
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(WidgetPalette.accent(scheme))
    }
}

private struct MediumWidgetView: View {
    let snapshot: WidgetSnapshot
    let scheme: ColorScheme

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Label("This week", systemImage: "calendar")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WidgetPalette.secondary(scheme))
                Text(snapshot.weekProgressLabel)
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(WidgetPalette.primary(scheme))
                Text(streakLabel)
                    .font(.caption)
                    .foregroundStyle(WidgetPalette.secondary(scheme))
                Spacer(minLength: 0)
                Button(intent: StartTodayWorkoutIntent()) {
                    Label("Start workout", systemImage: "play.fill")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(WidgetPalette.accent(scheme))
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 6) {
                Text(snapshot.featuredWorkout?.isToday == true ? "Today" : "Last workout")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WidgetPalette.secondary(scheme))
                if snapshot.isEmpty {
                    Text("No workouts yet")
                        .font(.headline)
                        .foregroundStyle(WidgetPalette.primary(scheme))
                    Text("Finish a session on Apple Watch or import a backup from the Data tab.")
                        .font(.caption)
                        .foregroundStyle(WidgetPalette.secondary(scheme))
                } else if let w = snapshot.featuredWorkout {
                    Link(destination: WidgetDeepLink.historyURL) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(w.name)
                                .font(.headline)
                                .foregroundStyle(WidgetPalette.primary(scheme))
                                .lineLimit(2)
                            Text(w.startedAt.date, format: .dateTime.weekday(.abbreviated).day().month().hour().minute())
                                .font(.caption)
                                .foregroundStyle(WidgetPalette.secondary(scheme))
                            Text(featuredDetail(w, unit: snapshot.unit))
                                .font(.caption)
                                .foregroundStyle(WidgetPalette.secondary(scheme))
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(WidgetPalette.card(scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private var streakLabel: String {
        if snapshot.weeklyStreak == 0 { return "No weekly streak yet" }
        return snapshot.weeklyStreak == 1 ? "1-week streak" : "\(snapshot.weeklyStreak)-week streak"
    }
}

private struct AccessoryCircularView: View {
    let snapshot: WidgetSnapshot

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Text(snapshot.isEmpty ? "–" : snapshot.weekProgressLabel)
                    .font(.headline)
                Text(snapshot.weeklyStreak > 0 ? "\(snapshot.weeklyStreak)w" : "week")
                    .font(.caption2)
            }
        }
    }
}

private struct AccessoryRectangularView: View {
    let snapshot: WidgetSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Overload")
                .font(.caption.weight(.semibold))
            if snapshot.isEmpty {
                Text("No workouts yet")
                Text("Start today's workout")
                    .font(.caption2)
            } else {
                Text("\(snapshot.weekProgressLabel) this week · \(snapshot.weeklyStreak)w streak")
                    .font(.caption)
                if let w = snapshot.featuredWorkout {
                    Text(w.isToday ? "Today: \(w.name)" : w.name)
                        .font(.caption2)
                        .lineLimit(1)
                }
            }
        }
    }
}

private struct AccessoryInlineView: View {
    let snapshot: WidgetSnapshot

    var body: some View {
        if snapshot.isEmpty {
            Text("Overload · Start workout")
        } else if let w = snapshot.featuredWorkout {
            Text("\(snapshot.weekProgressLabel) · \(w.name)")
        } else {
            Text("Overload · \(snapshot.weekProgressLabel) this week")
        }
    }
}

private func featuredDetail(_ w: WidgetWorkoutSummary, unit: WeightUnit) -> String {
    var parts = ["\(w.workingSets) sets"]
    if w.volumeKg > 0 { parts.append(volumeText(w.volumeKg, unit)) }
    parts.append(w.startedAt.date.formatted(.dateTime.month(.abbreviated).day()))
    return parts.joined(separator: " · ")
}

private func volumeText(_ kg: Double, _ unit: WeightUnit) -> String {
    let v = unit.display(kg)
    let rounded = (v * 10).rounded() / 10
    return rounded.formatted(.number.precision(.fractionLength(0...1))) + " " + unit.rawValue
}
