#if DEBUG && os(iOS)
import Foundation
import UIKit

/// Turns UIKit's animations off for the UI tests (launch argument `-UITestNoAnimations`). After a menu or a context
/// menu the app never reports its animations finished, and XCUITest then waits 60 s for it to go idle before the
/// next step: two such waits made a test take two and a half minutes (#35).
enum UITestAnimations {
    static let argument = "-UITestNoAnimations"

    @MainActor
    static func turnOffIfRequested() {
        guard ProcessInfo.processInfo.arguments.contains(argument) else { return }
        UIView.setAnimationsEnabled(false)
    }
}
#endif
