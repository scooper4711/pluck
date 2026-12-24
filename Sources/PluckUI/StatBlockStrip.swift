import PluckKit
import SwiftUI

/// The stat blocks on the shown pages, above the text: click one to copy it, drag it into another app such
/// as Turnkeeper, or copy them all.
struct StatBlockStrip: View {
    let model: PluckModel

    var body: some View {
        let blocks = model.visibleStatBlocks
        if !blocks.isEmpty {
            HStack(spacing: 8) {
                Label("Stat blocks", systemImage: "list.bullet.rectangle")
                    .font(.callout.bold())
                    .foregroundStyle(.secondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                            chip(for: block)
                        }
                    }
                }
                Button("Copy All") { model.copyStatBlocks(blocks) }
                    .help("Copy every stat block on these pages")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(.bar)
        }
    }

    private func chip(for block: StatBlock) -> some View {
        Button {
            model.copyStatBlocks([block])
        } label: {
            // The icon and the color say that a tap copies it: the iPad and iPhone show no tooltip.
            HStack(spacing: 5) {
                Image(systemName: "doc.on.doc").imageScale(.small).accessibilityHidden(true)
                Text("\(block.displayName) · \(block.level)")
            }
            .font(.callout)
            .foregroundStyle(Color.accentColor)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color.accentColor.opacity(0.14), in: Capsule())
        }
        .buttonStyle(.plain)
        .onDrag { StatBlockExport.itemProvider(for: [block]) }
        .help("Click to copy, or drag into Turnkeeper")
        .contextMenu {
            Button("Copy Stat Block") { model.copyStatBlocks([block]) }
        }
    }
}
