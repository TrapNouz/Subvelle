import Foundation

/// File naming, retention and freshness rules for automatic folder backups (for example, a folder in
/// iCloud Drive). Kept free of file-system access so it can be tested on any platform.
public enum BackupPlan {
    public static let latestFileName = "Subvelle Backup.json"
    public static let snapshotsKept = 14
    public static let overdueAfterDays = 7

    /// One dated copy per local calendar day, e.g. "Subvelle Backup 2026-11-26.json".
    public static func snapshotName(for date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return "Subvelle Backup " + String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0) + ".json"
    }
    public static func isSnapshot(_ name: String) -> Bool {
        name.range(of: #"^Subvelle Backup \d{4}-\d{2}-\d{2}\.json$"#, options: .regularExpression) != nil
    }
    /// Dated copies beyond the newest `keep`, oldest first. Other files in the folder are never returned.
    public static func snapshotsToPrune(_ names: [String], keep: Int = snapshotsKept) -> [String] {
        // ISO dates sort chronologically as strings.
        Array(names.filter(isSnapshot).sorted(by: >).dropFirst(max(keep, 0))).sorted()
    }
    /// An automatic backup is due when none has completed in the last 24 hours.
    public static func isDue(lastBackup: Date?, now: Date = .now) -> Bool {
        guard let lastBackup else { return true }
        return now.timeIntervalSince(lastBackup) >= 86_400
    }
    /// At launch or on return to the app: back up now when a change never reached the backup, the last
    /// attempt failed, or a day has passed.
    public static func shouldCatchUp(lastBackup: Date?, pending: Bool, failed: Bool, now: Date = .now) -> Bool {
        pending || failed || isDue(lastBackup: lastBackup, now: now)
    }
    /// The name Files shows for a location; Apple's folders have internal names on disk.
    public static func locationName(_ name: String) -> String {
        name.replacingOccurrences(of: "com~apple~CloudDocs", with: "iCloud Drive")
            .replacingOccurrences(of: "File Provider Storage", with: "On My iPhone")
    }
    /// Warn when no backup of any kind has completed for `overdueAfterDays` calendar days.
    public static func isOverdue(lastBackup: Date?, now: Date = .now, calendar: Calendar = .current) -> Bool {
        guard let lastBackup else { return true }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: lastBackup), to: calendar.startOfDay(for: now)).day ?? 0
        return days >= overdueAfterDays
    }
}
