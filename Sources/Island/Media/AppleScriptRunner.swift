import Foundation

enum AppleScriptRunner {
    @discardableResult
    static func run(_ source: String) -> String? {
        var error: NSDictionary?
        guard let script = NSAppleScript(source: source) else { return nil }
        let output = script.executeAndReturnError(&error)
        if error != nil { return nil }
        return output.stringValue
    }

    static func runNumber(_ source: String) -> Double? {
        guard let value = run(source) else { return nil }
        let normalized = value.replacingOccurrences(of: ",", with: ".")
        return Double(normalized.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    static func runBool(_ source: String) -> Bool? {
        guard let value = run(source)?.lowercased() else { return nil }
        return value == "true" || value == "1"
    }
}
