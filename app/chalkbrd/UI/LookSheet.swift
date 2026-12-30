import SwiftUI

/// In which look a picture comes to life, seen on the same two people. A dialog of the Mac has room for three choices only.
struct LookSheet: View {
    let studio: Studio
    static let title = "How shall your picture come to life?"
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(Self.title).font(.system(size: 20, weight: .bold))
            Text("Its own style is best for drawings and cartoons. Anime is best for real photos: everyone in it is painted anew.").font(.system(size: 13)).foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.fixed(300), spacing: 14), GridItem(.fixed(300))], spacing: 14) {
                card("Its Own Style", "Drawn again as it is, in parts that can move.", studio.asksForLook.map { NSImage(cgImage: $0.image, size: .zero) }, nil)
                ForEach(PaintedLook.allCases, id: \.self) { l in card(l.title, l.note, Self.picture(l), l) }
            }
            HStack { Spacer(); Button("Cancel", role: .cancel) { studio.asksForLook = nil }.keyboardShortcut(.cancelAction).accessibilityIdentifier("look.cancel") }
        }.padding(22).frame(width: 658)
    }
    static func picture(_ l: PaintedLook) -> NSImage? { Bundle.main.url(forResource: "look-\(l.rawValue)", withExtension: "jpg").flatMap(NSImage.init(contentsOf:)) }
    private func card(_ title: String, _ note: String, _ image: NSImage?, _ look: PaintedLook?) -> some View {
        Button { studio.live(as: look) } label: {
            VStack(alignment: .leading, spacing: 5) {
                Color.gray.opacity(0.2).frame(width: 300, height: 150).overlay(alignment: look == nil ? .center : .top) {
                    // One's own picture is seen whole, whatever its shape: cropped, a face would be cut.
                    if let image { Image(nsImage: image).resizable().interpolation(.high).aspectRatio(contentMode: look == nil ? .fit : .fill) }
                }.clipShape(.rect(cornerRadius: 9))
                Text(title).font(.system(size: 14, weight: .semibold))
                Text(note).font(.system(size: 12)).foregroundStyle(.secondary).multilineTextAlignment(.leading).lineLimit(2, reservesSpace: true)
            }.frame(width: 300, alignment: .leading).contentShape(.rect)
        }.buttonStyle(.plain).accessibilityLabel(title).accessibilityHint(note).accessibilityIdentifier("look.\(look?.rawValue ?? "own")")
    }
}
