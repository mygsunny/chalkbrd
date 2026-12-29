import SwiftUI

/// All boards, by what they are about, by when they were made, or in folders of one's own.
struct LibraryView: View {
    let studio: Studio
    @State private var search = ""
    @State private var showsTrash = false
    @State private var asksEmpty = false
    @State private var naming: Naming?
    @State private var name = ""
    /// The board that is being dragged, and where the pointer is with it.
    @State private var dragged: (id: UUID, at: CGPoint, by: CGSize)?
    @State private var places: [Spot: CGRect] = [:]
    enum Spot: Hashable { case card(UUID), group(String) }
    /// What lies under the pointer: a board, before which it goes, or a group, at whose end.
    static func target(_ at: CGPoint, _ places: [Spot: CGRect], moving id: UUID) -> Spot? {
        places.first { if case .card(let c) = $0.key { c != id && $0.value.contains(at) } else { false } }?.key ?? places.first { if case .group = $0.key { $0.value.contains(at) } else { false } }?.key
    }
    @AppStorage("shelf.order") private var order = Shelf.usual
    @AppStorage("shelf.folders") private var foldersText = ""
    private struct Naming: Identifiable { enum What { case board, topic, folder, renameFolder(String), groupTopic(String) }; var id = UUID(); var what: What, card: UUID?; var title: String }
    private var store: BoardStore { studio.store }
    private var folders: [String] { foldersText.split(separator: "\n").map(String.init) }
    /// In a narrow window the buttons show only their pictures.
    @State private var isNarrow = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Text(showsTrash ? "Trash" : "Library").font(.system(size: 26, weight: .bold)).lineLimit(1).fixedSize()
                if !showsTrash {
                    Picker("Arrange by", selection: $order) { ForEach(Shelf.Order.allCases, id: \.self) { Text($0.title).tag($0) } }.pickerStyle(.segmented).labelsHidden().fixedSize().accessibilityIdentifier("library.order")
                    if order == .folder { Button("New Folder", systemImage: "folder.badge.plus") { ask(.folder, nil, "New folder", "") }.modifier(Short(isOn: isNarrow)) }
                }
                Spacer(minLength: 0)
                TextField("Search", text: $search).textFieldStyle(.roundedBorder).frame(minWidth: 80, maxWidth: 220).accessibilityIdentifier("library.search")
                Button(showsTrash ? "Back to the Library" : "Trash", systemImage: showsTrash ? "chevron.left" : "trash") { showsTrash.toggle() }.modifier(Short(isOn: isNarrow))
                if showsTrash { Button("Empty Trash…", role: .destructive) { asksEmpty = true }.disabled(!store.cards.contains { $0.trashed != nil }).fixedSize() }
                if !showsTrash { Button("New Board", systemImage: "plus") { studio.newBoard() }.buttonStyle(.borderedProminent).modifier(Short(isOn: isNarrow)) }
                Button("Close", systemImage: "xmark") { studio.showsLibrary = false }.labelStyle(.iconOnly).keyboardShortcut(.cancelAction).accessibilityIdentifier("library.close")
            }.controlSize(.large).padding(.horizontal, 28).padding(.vertical, 16).onGeometryChange(for: Bool.self) { $0.size.width < 1040 } action: { isNarrow = $0 }
            Divider()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 26) {
                    if showsTrash { grid(store.cards.filter { $0.trashed != nil && (search.isEmpty || $0.matches(search)) }, nil) } else {
                        let groups = Shelf.groups(store.cards, by: order, search: search, folders: folders)
                        if groups.isEmpty { Text(search.isEmpty ? "No boards yet." : "Nothing found.").font(.title3).foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.top, 120) }
                        ForEach(groups) { g in
                            VStack(alignment: .leading, spacing: 12) {
                                HStack(spacing: 8) {
                                    Text(g.name).font(.system(size: 19, weight: .semibold))
                                    Text("\(g.cards.count)").foregroundStyle(.secondary)
                                    if order == .topic, g.name != "Other" { Button("Rename") { ask(.groupTopic(g.name), nil, "Rename topic", g.name) }.buttonStyle(.link) }
                                    if order == .folder, g.name != Shelf.loose { Button("Rename") { ask(.renameFolder(g.name), nil, "Rename folder", g.name) }.buttonStyle(.link); Button("Remove Folder") { remove(g.name) }.buttonStyle(.link).help("The boards in it stay in the library.") }
                                }
                                grid(g.cards, g)
                            }.frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("shelf")) } action: { places[.group(g.name)] = $0 }.onDisappear { places[.group(g.name)] = nil }
                                .zIndex(g.cards.contains { $0.id == dragged?.id } ? 1 : 0)
                        }
                    }
                }.padding(28)
            }.coordinateSpace(.named("shelf"))
        }
        .background(.background)
        .alert(naming?.title ?? "", isPresented: Binding { naming != nil } set: { if !$0 { naming = nil } }) {
            TextField("Name", text: $name)
            Button("OK") { finish() }
            Button("Cancel", role: .cancel) { naming = nil }
        }
        .confirmationDialog("Delete the boards in the trash for good?", isPresented: $asksEmpty) {
            Button("Delete \(store.cards.count { $0.trashed != nil }) Boards", role: .destructive) { store.delete(store.cards.filter { $0.trashed != nil }.map(\.id)) }
        } message: { Text("Their pages, photos and voice are deleted. This cannot be undone.") }
    }
    private func grid(_ cards: [BoardCard], _ group: Shelf.Group?) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 230, maximum: 270), spacing: 20)], alignment: .leading, spacing: 20) {
            ForEach(cards) { card in
                Card(card: card, picture: store.pictureFile(card.id), version: store.drawn[card.id] ?? 0, isOpen: card.id == studio.center.board.id)
                    .onTapGesture { if card.trashed == nil { card.isNewer ? studio.center.tell("This board needs a newer chalkbrd.") : studio.open(card.id) } }
                    .overlay(alignment: .leading) { if let d = dragged, d.id != card.id, Self.target(d.at, places, moving: d.id) == .card(card.id) { Capsule().fill(Color.accentColor).frame(width: 4).padding(.vertical, 6).offset(x: -12) } }
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("shelf")) } action: { places[.card(card.id)] = $0 }.onDisappear { places[.card(card.id)] = nil }
                    .offset(dragged?.id == card.id ? dragged!.by : .zero).opacity(dragged?.id == card.id ? 0.8 : 1).zIndex(dragged?.id == card.id ? 1 : 0)
                    .gesture(DragGesture(minimumDistance: 8, coordinateSpace: .named("shelf")).onChanged { dragged = (card.id, $0.location, $0.translation) }.onEnded { v in
                        dragged = nil
                        drop(card.id, on: Self.target(v.location, places, moving: card.id))
                    }, isEnabled: card.trashed == nil && order != .date)
                    .contextMenu { actions(card) }
                    .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton).accessibilityIdentifier("library.board")
            }
            if group != nil, order != .date, cards.isEmpty { RoundedRectangle(cornerRadius: 10).strokeBorder(.secondary.opacity(0.25), style: StrokeStyle(lineWidth: 1.5, dash: [6, 6])).frame(height: 90).overlay { Text("Drag boards here").font(.caption).foregroundStyle(.tertiary) } }
        }
    }
    @ViewBuilder private func actions(_ card: BoardCard) -> some View {
        if card.trashed != nil { Button("Put Back") { store.restore(card.id) } } else {
            Button("Open") { studio.open(card.id) }
            Button("Rename…") { ask(.board, card.id, "Rename board", card.name) }
            Button(card.favourite ? "Remove from Favorites" : "Add to Favorites") { store.arrange(card.id) { $0.favourite.toggle() } }
            Menu("Topic") {
                ForEach(topics, id: \.self) { t in Button(t) { store.arrange(card.id) { ($0.ownTopic, $0.place) = (t, nil) } } }
                Divider()
                Button("New Topic…") { ask(.topic, card.id, "Topic", card.subject) }
            }
            Menu("Folder") {
                ForEach(folders, id: \.self) { f in Button(f) { store.arrange(card.id) { ($0.folder, $0.place) = (f, nil) } } }
                if card.folder != nil { Button("Take Out of the Folder") { store.arrange(card.id) { ($0.folder, $0.place) = (nil, nil) } } }
                Divider()
                Button("New Folder…") { ask(.folder, card.id, "New folder", "") }
            }
            Divider()
            Button("Move to Trash", role: .destructive) { trash(card.id) }
        }
    }
    private var topics: [String] { Shelf.groups(store.cards, by: .topic).map(\.name) }
    private func trash(_ id: UUID) {
        if id == studio.center.board.id { studio.center.save(); studio.newBoard(); studio.showsLibrary = true }
        store.trash(id)
    }
    private func ask(_ what: Naming.What, _ card: UUID?, _ title: String, _ old: String) { name = old; naming = Naming(what: what, card: card, title: title) }
    private func finish() {
        let text = Words.clean(name, 60)
        guard let n = naming, !text.isEmpty else { naming = nil; return }
        naming = nil
        switch n.what {
        case .board: if let id = n.card { store.arrange(id) { $0.ownTitle = text } }
        case .topic: if let id = n.card { store.arrange(id) { ($0.ownTopic, $0.place) = (text, nil) } }
        case .groupTopic(let old): for c in store.cards where c.subject.lowercased() == old.lowercased() { store.arrange(c.id) { $0.ownTopic = text } }
        case .folder:
            if !folders.contains(text) { foldersText = (folders + [text]).joined(separator: "\n") }
            if let id = n.card { store.arrange(id) { ($0.folder, $0.place) = (text, nil) } }
            order = .folder
        case .renameFolder(let old):
            foldersText = folders.map { $0 == old ? text : $0 }.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }.joined(separator: "\n")
            for c in store.cards where c.folder == old { store.arrange(c.id) { $0.folder = text } }
        }
    }
    private func remove(_ folder: String) {
        foldersText = folders.filter { $0 != folder }.joined(separator: "\n")
        for c in store.cards where c.folder == folder { store.arrange(c.id) { ($0.folder, $0.place) = (nil, nil) } }
    }
    private func drop(_ id: UUID, on spot: Spot?) {
        let groups = Shelf.groups(store.cards, by: order, folders: folders), group: Shelf.Group?, before: UUID?
        switch spot {
        case .card(let c): (group, before) = (groups.first { $0.cards.contains { $0.id == c } }, c)
        case .group(let n): (group, before) = (groups.first { $0.name == n }, nil)
        case nil: return
        }
        guard let group, order != .date else { return }
        store.arrange(id) { c in
            if order == .folder { c.folder = group.name == Shelf.loose ? nil : group.name } else if c.subject.lowercased() != group.name.lowercased() { c.ownTopic = group.name }
        }
        for (one, place) in Shelf.place(before: before, in: group.cards, moving: id) { store.arrange(one) { $0.place = place } }
    }
}

private struct Card: View {
    let card: BoardCard, picture: URL, version: Int, isOpen: Bool
    @State private var hovers = false
    @State private var image: NSImage?
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            ZStack {
                Rectangle().fill(Color(red: 0.973, green: 0.961, blue: 0.925))
                if let image { Image(nsImage: image).resizable() } else { Image(systemName: card.isNewer ? "arrow.down.app" : "scribble").font(.largeTitle).foregroundStyle(.gray) }
            }
            .aspectRatio(1 / Pad.height, contentMode: .fit).clipShape(.rect(cornerRadius: 9))
            .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(isOpen ? Color.accentColor : .primary.opacity(hovers ? 0.4 : 0.15), lineWidth: isOpen ? 3 : 1) }
            .overlay(alignment: .topTrailing) { if card.favourite { Image(systemName: "star.fill").foregroundStyle(.yellow).shadow(radius: 2).padding(8) } }
            Text(card.name).font(.system(size: 14, weight: .semibold)).lineLimit(1)
            Text(card.isNewer ? "Needs a newer chalkbrd" : "\(card.pages) \(card.pages == 1 ? "page" : "pages"), \(card.modified.formatted(date: .abbreviated, time: .omitted))").font(.system(size: 12)).foregroundStyle(.secondary)
        }
        .contentShape(.rect).onHover { hovers = $0 }
        .task(id: version) { let url = picture; image = await Task.detached { (try? Data(contentsOf: url)) }.value.flatMap(NSImage.init(data:)) }
    }
}

private struct Short: ViewModifier {
    let isOn: Bool
    @ViewBuilder func body(content: Content) -> some View { if isOn { content.labelStyle(.iconOnly).fixedSize() } else { content.labelStyle(.titleAndIcon).fixedSize() } }
}
