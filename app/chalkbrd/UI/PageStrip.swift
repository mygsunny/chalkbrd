import SwiftUI

/// The pages at the left edge, as in Preview: they slide in when the pointer rests there.
struct PageStrip: View {
    let studio: Studio, top: CGFloat
    @State private var task: Task<Void, Never>?
    /// The page that is being dragged, and how far.
    @State private var dragged: (id: UUID, by: CGFloat)?
    /// From one page to the next.
    static let pitch: CGFloat = Thumbs.width * Pad.height + 32
    /// Where a page lands that was dragged so far, never beside the book.
    static func place(from i: Int, by far: CGFloat, count: Int) -> Int { min(count - 1, max(0, i + Int((far / pitch).rounded()))) }
    /// Goes up while the pictures are made anew, one after the other.
    @State private var made = 0
    private var center: BoardCenter { studio.center }
    static let width: CGFloat = 212
    /// How near to the left edge, and to the right one for the layers, the pointer has to rest for a strip to slide in.
    static let edge: CGFloat = 28
    var body: some View {
        ZStack(alignment: .leading) {
            EdgeSense(strip: Self.width, isLeft: true, isOpen: studio.showsStrip) { over in if studio.preferences.value.stripOnHover && !studio.hand.isOn || !over { rest(over, 0.22) } }.frame(width: Self.edge)
            if studio.showsStrip { strip.transition(.move(edge: .leading)) }
        }
        .frame(maxHeight: .infinity, alignment: .leading)
        .animation(.spring(duration: 0.3), value: studio.showsStrip)
        .task(id: studio.showsStrip) {
            // A few times a second at most, one page at a time, and the one that is being drawn on last.
            while studio.showsStrip, !Task.isCancelled {
                let style = center.board.style, all = center.board.pages.map(center.seen).filter { !studio.thumbs.isFresh($0, style) }
                if let next = all.first(where: { $0.id != center.drawing }) ?? all.first { _ = await studio.thumbs.make(next, style, photo: studio.photo); made += 1 }
                try? await Task.sleep(for: all.isEmpty ? .milliseconds(400) : center.drawing == nil ? .milliseconds(60) : .milliseconds(900))
            }
        }
    }
    private func rest(_ over: Bool, _ seconds: Double) {
        task?.cancel()
        task = Task { try? await Task.sleep(for: .seconds(seconds)); if !Task.isCancelled, over || dragged == nil { studio.showsStrip = over } }
    }
    private var strip: some View {
        ScrollViewReader { reader in
            ScrollView(.vertical) {
                LazyVStack(spacing: 14) {
                    ForEach(Array(center.board.pages.enumerated()), id: \.element.id) { i, page in row(i, page).id(page.id) }
                    Button { center.addPage() } label: { Image(systemName: "plus").font(.system(size: 20, weight: .medium)).frame(width: Thumbs.width, height: 46).background(.white.opacity(0.08), in: .rect(cornerRadius: 8)).contentShape(.rect) }.buttonStyle(.plain).help("New page").accessibilityLabel("New page").accessibilityIdentifier("strip.add")
                }.padding(.vertical, 16).padding(.top, top)
            }.scrollIndicators(.never)
                .onAppear { reader.scrollTo(center.pageID, anchor: .center) }.onChange(of: center.pageID) { withAnimation { reader.scrollTo(center.pageID, anchor: .center) } }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { titleSwitch }
        .frame(width: Self.width).background(.regularMaterial).overlay(alignment: .trailing) { Rectangle().fill(.black.opacity(0.35)).frame(width: 1) }
        .environment(\.colorScheme, .dark).shadow(color: .black.opacity(0.3), radius: 12)
        .onHover { rest($0, $0 ? 0 : 0.45) }
        .accessibilityElement(children: .contain).accessibilityLabel("Pages")
    }
    /// Whether the page that is open shows its title. It stays in its place below the pages, however many there are.
    private var titleSwitch: some View {
        let isOn = studio.preferences.value.showsTitles
        return Toggle(isOn: Binding { isOn } set: { studio.preferences.value.showsTitles = $0 }) { Text("Title on the page").font(.system(size: 12)).frame(maxWidth: .infinity, alignment: .leading) }
            .toggleStyle(.switch).controlSize(.mini).padding(.horizontal, 18).frame(width: Self.width, height: 40)
            .background(.ultraThickMaterial).overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.12)).frame(height: 1) }
            .help(isOn ? "Hide the title of the open page" : "Show the title of the open page").accessibilityIdentifier("page.title")
    }
    private func shift(_ i: Int, _ id: UUID) -> CGFloat {
        guard let d = dragged, let from = center.board.index(d.id) else { return 0 }
        if d.id == id { return d.by }
        let to = Self.place(from: from, by: d.by, count: center.board.pages.count)
        return from < i && i <= to ? -Self.pitch : to <= i && i < from ? Self.pitch : 0
    }
    private func row(_ i: Int, _ page: BoardPage) -> some View {
        let isNow = page.id == center.pageID, isFresh = i == 0 && center.board.pages.contains { $0.isDemo == true }
        return VStack(spacing: 4) {
            Group { if made >= 0, let image = studio.thumbs.old(page.id) { Image(nsImage: image).resizable() } else { Rectangle().fill((center.board.style.paper ?? page.paper).sheet) } }
                .frame(width: Thumbs.width, height: Thumbs.width * Pad.height)
                .clipShape(.rect(cornerRadius: 6))
                .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(isNow ? Color.accentColor : .white.opacity(0.15), lineWidth: isNow ? 3 : 1) }
                .overlay(alignment: .topTrailing) { if center.unseen.contains(page.id) { Circle().fill(.blue).frame(width: 11, height: 11).padding(6).accessibilityLabel("New on this page") } }
            Text(page.isDemo == true ? "Demo: \(page.title)" : isFresh ? "How it works" : page.title.isEmpty ? "\(i + 1)" : "\(i + 1)  \(page.title)").font(.system(size: 11, weight: isNow ? .semibold : .regular)).lineLimit(1).frame(width: Thumbs.width, height: 14)
        }
        .contentShape(.rect)
        .onTapGesture { center.stopReading(); center.turn(to: page.id) }
        // It goes along with the pointer, and the others make room.
        .offset(y: shift(i, page.id)).scaleEffect(dragged?.id == page.id ? 1.04 : 1).shadow(color: .black.opacity(dragged?.id == page.id ? 0.5 : 0), radius: 10).zIndex(dragged?.id == page.id ? 1 : 0)
        .animation(dragged?.id == page.id ? nil : .easeOut(duration: 0.16), value: shift(i, page.id))
        .gesture(DragGesture(minimumDistance: 6, coordinateSpace: .global).onChanged { dragged = (page.id, $0.translation.height) }.onEnded { v in
            dragged = nil
            center.movePage(page.id, to: Self.place(from: i, by: v.translation.height, count: center.board.pages.count))
        })
        .contextMenu {
            Button("Duplicate Page") { center.duplicatePage(page.id) }
            Button("New Page After This") { center.addPage(after: page.id) }
            Button("Move to the End") { center.movePage(page.id, to: center.board.pages.count - 1) }.disabled(i == center.board.pages.count - 1)
            Divider()
            Button("Delete Page", role: .destructive) { center.deletePage(page.id) }
        }
        .accessibilityElement(children: .combine).accessibilityLabel("Page \(i + 1) \(page.title)").accessibilityAddTraits(isNow ? [.isButton, .isSelected] : .isButton).accessibilityIdentifier("strip.page.\(i + 1)")
    }
}
