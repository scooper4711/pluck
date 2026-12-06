import Foundation

/// Where Pluck keeps its settings: `UserDefaults` in the app. The requirements are the `UserDefaults` methods
/// Pluck calls, so it conforms as it is; tests pass a store kept in memory, since every `UserDefaults` suite
/// leaves a file in `~/Library/Preferences` that nothing deletes.
public protocol DefaultsStore: AnyObject, Sendable {
    func object(forKey defaultName: String) -> Any?
    func string(forKey defaultName: String) -> String?
    func array(forKey defaultName: String) -> [Any]?
    func bool(forKey defaultName: String) -> Bool
    func double(forKey defaultName: String) -> Double
    func set(_ value: Any?, forKey defaultName: String)
    func removeObject(forKey defaultName: String)
}

extension UserDefaults: DefaultsStore {}
