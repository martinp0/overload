import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Writes the App Group snapshot the WidgetKit extension reads, then asks WidgetKit to refresh.
enum WidgetBridge {
    static func publish(from backup: OverloadBackup, now: Date = Date()) {
        let snapshot = WidgetSnapshotBuilder.make(from: backup, now: now)
        guard let directory = WidgetSnapshotStore.appGroupDirectory() else { return }
        do {
            try WidgetSnapshotStore.save(snapshot, to: directory)
        } catch {
            print("Overload: widget snapshot save failed: \(error.localizedDescription)")
            return
        }
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }
}
