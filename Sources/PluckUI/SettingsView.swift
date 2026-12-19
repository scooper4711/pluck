import PluckKit
import SwiftUI

/// The WebP and text settings: the Mac's Settings window, and a sheet on the iPad.
struct SettingsView: View {
    @AppStorage(WebPOptions.losslessDefaultsKey) private var isLossless = false
    @AppStorage(WebPOptions.qualityDefaultsKey) private var quality = WebPOptions.defaultQuality
    @AppStorage(TextRenderOptions.obsidianCalloutsDefaultsKey) private var usesObsidianCallouts = false

    var body: some View {
        Form {
            Section("WebP Export") {
                Toggle("Lossless", isOn: $isLossless)
                Slider(value: $quality, in: 10...100, step: 5) {
                    Text("Quality: \(Int(quality))")
                }
                .disabled(isLossless)
                Text("Transparency is always kept. Lossless files are exact but much larger for photos.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Section("Text") {
                Toggle("Write Markdown info boxes as Obsidian callouts", isOn: $usesObsidianCallouts)
                Text("Off: a plain block quote. On: “> [!info] Title”, and “> [!quote]” for read-aloud text.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        #if os(macOS)
        .frame(width: 400)
        #endif
    }
}
