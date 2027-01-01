#if os(iOS)
import PluckKit
import SwiftUI

/// The toolbar's More menu, drawn again only when one of its values changes: an iPhone closes an open submenu when
/// its menu is drawn again, and the toolbar is drawn again with every page read from a PDF.
struct MoreMenu: View, Equatable {
    /// What the menu shows. Its body reads these, never the model, whose every change would draw it again.
    struct Values: Equatable {
        let mode: PluckModel.Mode
        let hasImages: Bool
        let hasSelection: Bool
        let thumbnailSize: Double
        let minimumDimension: Int
        let isMapMode: Bool

        @MainActor
        init(model: PluckModel, thumbnailSize: Double) {
            mode = model.mode
            hasImages = !model.visibleImages.isEmpty
            hasSelection = !model.selectedImages.isEmpty
            self.thumbnailSize = thumbnailSize
            minimumDimension = model.minimumDimension
            isMapMode = model.isMapMode
        }
    }

    let values: Values
    /// Where a choice is written.
    let model: PluckModel
    let presenter: PadPresenter
    /// In a closure: a binding to the stored size would draw the menu again at every write to the user defaults, such
    /// as Open Recent's when a PDF has been read.
    let setThumbnailSize: (Double) -> Void

    nonisolated static func == (one: Self, other: Self) -> Bool {
        one.values == other.values
    }

    var body: some View {
        Menu("More", systemImage: "ellipsis.circle") {
            if values.mode == .images {
                imageItems
                Divider()
            }
            Button("Settings…", systemImage: "gearshape") { presenter.isShowingSettings = true }
            Button("About Pluck", systemImage: "info.circle") { presenter.isShowingAbout = true }
            Link(destination: AppLinks.privacyPolicy) {
                Label("Privacy Policy", systemImage: "hand.raised")
            }
        }
    }

    @ViewBuilder private var imageItems: some View {
        Button("Select All", systemImage: "checkmark.circle", action: model.selectAllVisibleImages)
            .disabled(!values.hasImages)
        Button("Deselect All", systemImage: "circle") { model.selectedImageIDs = [] }
            .disabled(!values.hasSelection)
        Picker("Thumbnail Size", selection: Binding { values.thumbnailSize } set: { setThumbnailSize($0) }) {
            ForEach(ThumbnailSize.allCases) { size in
                Text(size.title).tag(size.rawValue)
            }
        }
        .pickerStyle(.menu)
        Picker("Minimum Size", selection: Binding { values.minimumDimension } set: { model.minimumDimension = $0 }) {
            Text("All sizes").tag(0)
            ForEach([32, 64, 128, 256, 512], id: \.self) { size in
                Text("≥ \(size) px").tag(size)
            }
        }
        .pickerStyle(.menu)
        Toggle("Map Mode", systemImage: "map", isOn: Binding { values.isMapMode } set: { model.isMapMode = $0 })
            .help("Show each picture as the page does, with the labels painted over it, as on a map")
            .accessibilityIdentifier("mapModeToggle")
    }
}
#endif
