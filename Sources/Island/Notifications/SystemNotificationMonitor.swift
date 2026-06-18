import CoreServices
import Foundation
import SQLite3

@MainActor
final class SystemNotificationMonitor {
    static let shared = SystemNotificationMonitor()

    var onNotification: ((SystemNotification) -> Void)?

    private(set) var canReadDatabase = false
    private(set) var accessDenied = false
    private(set) var lastError: String?

    private var pollTimer: Timer?
    private var fsEventStream: FSEventStreamRef?
    private var watchedDBPath: String?
    private var lastRecID: Int64 = 0
    private var hasSeeded = false

    private init() {}

    var statusSummary: String {
        guard AppSettings.shared.systemNotificationsEnabled else {
            return "Disabled"
        }
        if accessDenied {
            return "Needs Full Disk Access"
        }
        if !canReadDatabase {
            return "Waiting for database"
        }
        return "Active"
    }

    func start() {
        pollTimer?.invalidate()
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.poll()
            }
        }
        pollTimer = timer
        RunLoop.main.add(timer, forMode: .common)

        poll()
    }

    func stop() {
        pollTimer?.invalidate()
        pollTimer = nil
        stopWatchingDatabase()
    }

    func resetCursor() {
        hasSeeded = false
        lastRecID = 0
        poll()
    }

    private func poll() {
        guard AppSettings.shared.systemNotificationsEnabled else {
            canReadDatabase = false
            accessDenied = false
            lastError = nil
            stopWatchingDatabase()
            return
        }

        guard let path = resolveDatabasePath() else {
            canReadDatabase = false
            accessDenied = false
            lastError = "Notification database not found"
            stopWatchingDatabase()
            return
        }

        if !FileManager.default.isReadableFile(atPath: path) {
            canReadDatabase = false
            accessDenied = true
            lastError = "Full Disk Access required"
            stopWatchingDatabase()
            return
        }

        startWatchingDatabase(at: path)

        var db: OpaquePointer?
        let openResult = sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nil)
        guard openResult == SQLITE_OK, let db else {
            canReadDatabase = false
            accessDenied = openResult == SQLITE_CANTOPEN || openResult == SQLITE_PERM
            lastError = String(cString: sqlite3_errstr(openResult))
            return
        }
        defer { sqlite3_close(db) }

        canReadDatabase = true
        accessDenied = false
        lastError = nil

        if !hasSeeded {
            lastRecID = queryMaxRecID(db: db)
            hasSeeded = true
            return
        }

        let notifications = queryNewNotifications(db: db, after: lastRecID)
        for notification in notifications {
            guard notification.bundleID != "com.island.app" else { continue }
            lastRecID = max(lastRecID, notification.id)
            onNotification?(notification)
        }
    }

    private func resolveDatabasePath() -> String? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        var candidates = [
            "\(home)/Library/Group Containers/group.com.apple.usernoted/db2/db",
            legacyDarwinUserDatabasePath(),
            usernotedDatabasePathFromProcess()
        ].compactMap { $0 }

        var seen = Set<String>()
        candidates = candidates.filter { seen.insert($0).inserted }

        return candidates.first { FileManager.default.fileExists(atPath: $0) }
    }

    private func legacyDarwinUserDatabasePath() -> String? {
        guard let temp = getenv("TMPDIR") else { return nil }
        let tempPath = String(cString: temp)
        let zeroDir = (tempPath as NSString).deletingLastPathComponent
        let path = "\(zeroDir)/com.apple.notificationcenter/db2/db"
        return FileManager.default.fileExists(atPath: path) ? path : nil
    }

    private func usernotedDatabasePathFromProcess() -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = [
            "-c",
            "lsof -n -p $(pgrep -x usernoted | head -1) 2>/dev/null | awk '/db2\\/db$/ { print $NF; exit }'"
        ]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return nil
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        let path = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let path, !path.isEmpty, FileManager.default.fileExists(atPath: path) else {
            return nil
        }
        return path
    }

    private func startWatchingDatabase(at path: String) {
        guard watchedDBPath != path else { return }
        stopWatchingDatabase()
        watchedDBPath = path

        let paths = [path] as CFArray
        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )

        let callback: FSEventStreamCallback = { _, info, _, _, _, _ in
            guard let info else { return }
            let monitor = Unmanaged<SystemNotificationMonitor>.fromOpaque(info).takeUnretainedValue()
            Task { @MainActor in
                monitor.poll()
            }
        }

        guard let stream = FSEventStreamCreate(
            kCFAllocatorDefault,
            callback,
            &context,
            paths,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            0.2,
            UInt32(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagUseCFTypes)
        ) else { return }

        fsEventStream = stream
        FSEventStreamSetDispatchQueue(stream, .main)
        FSEventStreamStart(stream)
    }

    private func stopWatchingDatabase() {
        if let stream = fsEventStream {
            FSEventStreamStop(stream)
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
            fsEventStream = nil
        }
        watchedDBPath = nil
    }

    private func queryMaxRecID(db: OpaquePointer) -> Int64 {
        let sql = "SELECT COALESCE(MAX(rec_id), 0) FROM record;"
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }

        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK,
              sqlite3_step(statement) == SQLITE_ROW else {
            return 0
        }
        return sqlite3_column_int64(statement, 0)
    }

    private func queryNewNotifications(db: OpaquePointer, after recID: Int64) -> [SystemNotification] {
        let queries = [
            """
            SELECT r.rec_id, r.data, a.identifier, r.delivered_date
            FROM record r
            JOIN app a ON a.app_id = r.app_id
            WHERE r.rec_id > ?
            ORDER BY r.rec_id ASC
            LIMIT 20;
            """,
            """
            SELECT r.rec_id, r.data, a.bundleid, r.delivered_date
            FROM record r
            JOIN app a ON a.app_id = r.app_id
            WHERE r.rec_id > ?
            ORDER BY r.rec_id ASC
            LIMIT 20;
            """,
            """
            SELECT rec_id, data, app_id, delivered_date
            FROM record
            WHERE rec_id > ?
            ORDER BY rec_id ASC
            LIMIT 20;
            """
        ]

        for sql in queries {
            guard sqlitePrepares(db: db, sql: sql) else { continue }
            return runNotificationQuery(db: db, sql: sql, after: recID)
        }

        return []
    }

    private func sqlitePrepares(db: OpaquePointer, sql: String) -> Bool {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        return sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK
    }

    private func runNotificationQuery(db: OpaquePointer, sql: String, after recID: Int64) -> [SystemNotification] {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }

        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { return [] }
        sqlite3_bind_int64(statement, 1, recID)

        var appBundleCache: [Int64: String] = [:]
        var results: [SystemNotification] = []

        while sqlite3_step(statement) == SQLITE_ROW {
            let id = sqlite3_column_int64(statement, 0)
            guard let dataPtr = sqlite3_column_blob(statement, 1) else { continue }
            let dataSize = Int(sqlite3_column_bytes(statement, 1))
            let data = Data(bytes: dataPtr, count: dataSize)

            let bundleID: String
            if sqlite3_column_type(statement, 2) == SQLITE_TEXT,
               let bundleCString = sqlite3_column_text(statement, 2) {
                bundleID = String(cString: bundleCString)
            } else {
                let appID = sqlite3_column_int64(statement, 2)
                bundleID = lookupBundleID(db: db, appID: appID, cache: &appBundleCache)
            }

            let delivered = sqlite3_column_double(statement, 3)
            let deliveredAt = delivered > 0
                ? Date(timeIntervalSinceReferenceDate: delivered)
                : Date()

            let parsed = Self.decodeNotificationPayload(data)
            guard !parsed.title.isEmpty || parsed.subtitle != nil || parsed.body != nil else { continue }

            results.append(
                SystemNotification(
                    id: id,
                    bundleID: bundleID,
                    title: parsed.title,
                    subtitle: parsed.subtitle,
                    body: parsed.body,
                    deliveredAt: deliveredAt
                )
            )
        }

        return results
    }

    private func lookupBundleID(
        db: OpaquePointer,
        appID: Int64,
        cache: inout [Int64: String]
    ) -> String {
        if let cached = cache[appID] { return cached }

        let queries = [
            "SELECT identifier FROM app WHERE app_id = ? LIMIT 1;",
            "SELECT bundleid FROM app WHERE app_id = ? LIMIT 1;"
        ]

        for sql in queries {
            var statement: OpaquePointer?
            defer { sqlite3_finalize(statement) }
            guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { continue }
            sqlite3_bind_int64(statement, 1, appID)
            guard sqlite3_step(statement) == SQLITE_ROW,
                  let text = sqlite3_column_text(statement, 0) else { continue }
            let bundleID = String(cString: text)
            cache[appID] = bundleID
            return bundleID
        }

        let fallback = "unknown"
        cache[appID] = fallback
        return fallback
    }

    private static func decodeNotificationPayload(_ data: Data) -> (title: String, subtitle: String?, body: String?) {
        if let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) {
            let title = findString(in: plist, keys: ["titl", "title", "Title"]) ?? ""
            let subtitle = findString(in: plist, keys: ["subt", "subtitle", "Subtitle", "suct"])
            let body = findString(in: plist, keys: ["body", "Body", "msg", "message"])
            if !title.isEmpty || subtitle != nil || body != nil {
                return (title, subtitle, body)
            }
        }

        return ("", nil, nil)
    }

    private static func findString(in value: Any, keys: [String]) -> String? {
        if let dict = value as? [String: Any] {
            for key in keys {
                if let string = dict[key] as? String, !string.isEmpty {
                    return string
                }
            }
            for child in dict.values {
                if let found = findString(in: child, keys: keys) {
                    return found
                }
            }
        } else if let array = value as? [Any] {
            for child in array {
                if let found = findString(in: child, keys: keys) {
                    return found
                }
            }
        }
        return nil
    }
}
