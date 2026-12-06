import Foundation
@testable import PluckKit

/// Settings in memory: every `UserDefaults` suite a test makes leaves a file in `~/Library/Preferences` that
/// nothing deletes (#60).
final class MemoryDefaults: DefaultsStore, @unchecked Sendable {  // The lock guards `values`.
    private let lock = NSLock()
    private var values: [String: Any] = [:]

    func object(forKey defaultName: String) -> Any? {
        lock.withLock { values[defaultName] }
    }

    func string(forKey defaultName: String) -> String? {
        object(forKey: defaultName) as? String
    }

    func array(forKey defaultName: String) -> [Any]? {
        object(forKey: defaultName) as? [Any]
    }

    func bool(forKey defaultName: String) -> Bool {
        (object(forKey: defaultName) as? NSNumber)?.boolValue ?? false
    }

    func double(forKey defaultName: String) -> Double {
        (object(forKey: defaultName) as? NSNumber)?.doubleValue ?? 0
    }

    func set(_ value: Any?, forKey defaultName: String) {
        lock.withLock { values[defaultName] = value }
    }

    func removeObject(forKey defaultName: String) {
        set(nil, forKey: defaultName)
    }
}
