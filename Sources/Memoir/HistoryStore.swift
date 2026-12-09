import AppKit
import Observation

enum ClipFilter: Hashable {
    case all, pinned
    case category(ClipCategory)

    static let ordered: [ClipFilter] = [.all, .pinned] + ClipCategory.allCases.map { .category($0) }

    var title: String {
        switch self {
        case .all: "All"
        case .pinned: "Pinned"
        case .category(let c): c.title
        }
    }

    var symbol: String {
        switch self {
        case .all: "square.stack"
        case .pinned: "pin"
        case .category(let c): c.symbol
        }
    }
}

/// Single source of truth for history and panel UI state.
@MainActor
@Observable
final class HistoryStore {
    static let maxUnpinned = 500
    static let maxLength = 200_000

    private(set) var items: [ClipItem] = []
    // Only reselect on real changes: the search field writes its value back even when unchanged.
    var query = "" { didSet { if query != oldValue { selectFirst() } } }
    var filter: ClipFilter = .all { didSet { if filter != oldValue { selectFirst() } } }
    var selectedID: Int64?
    /// Bumped each time the panel opens so the search field re-takes focus.
    var focusToken = 0
    /// Whether choosing an entry pastes it (Auto-Paste on and permitted) or only copies it.
    var autoPasteActive = false
    /// Row under the mouse (kept here: @State needs SwiftUI macros missing from Command Line Tools).
    var hoveredID: Int64?
    /// Footer "Clear" waiting for a second click.
    var confirmClear = false
    /// Look: colour theme, system Liquid Glass level (0 clear … 1 tinted), native glass available.
    var theme: GlassTheme = .aurora
    var glassLevel: Double = 0.5
    var nativeGlass = false

    @ObservationIgnored private let db = Database()

    init() { reload() }

    var visibleItems: [ClipItem] {
        let q = query.trimmingCharacters(in: .whitespaces)
        return items.filter { item in
            switch filter {
            case .all: break
            case .pinned: if !item.pinned { return false }
            case .category(let c): if item.category != c { return false }
            }
            return q.isEmpty || item.content.localizedCaseInsensitiveContains(q)
        }
    }

    // MARK: Mutations

    func record(_ text: String) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              text.count <= Self.maxLength else { return }
        db.upsert(text, category: ClipCategory.classify(text))
        db.trim(keeping: Self.maxUnpinned)
        reload()
    }

    func togglePin(_ id: Int64) {
        guard let item = items.first(where: { $0.id == id }) else { return }
        db.setPinned(id, !item.pinned)
        reload()
    }

    func delete(_ id: Int64) {
        let visible = visibleItems
        let index = visible.firstIndex { $0.id == id }
        db.delete(id)
        reload()
        // Keep the selection near where the deleted row was.
        if selectedID == id, let index {
            let remaining = visibleItems
            selectedID = remaining.isEmpty ? nil : remaining[min(index, remaining.count - 1)].id
        }
    }

    func clearHistory() {
        db.clearUnpinned()
        reload()
        selectFirst()
    }

    // MARK: Selection

    func prepareForShow() {
        confirmClear = false
        query = ""
        filter = .all
        selectFirst()
        focusToken += 1
    }

    func moveSelection(_ delta: Int) {
        let visible = visibleItems
        guard !visible.isEmpty else { selectedID = nil; return }
        let current = visible.firstIndex { $0.id == selectedID } ?? -1
        let next = max(0, min(visible.count - 1, current + delta))
        selectedID = visible[next].id
    }

    func cycleFilter(_ delta: Int) {
        let all = ClipFilter.ordered
        let i = all.firstIndex(of: filter) ?? 0
        filter = all[(i + delta + all.count) % all.count]
    }

    var selectedItem: ClipItem? {
        items.first { $0.id == selectedID }
    }

    private func selectFirst() {
        selectedID = visibleItems.first?.id
    }

    private func reload() {
        items = db.allItems()
    }
}
