import SwiftUI

private let panelRadius: CGFloat = 22

struct HistoryView: View {
    @Bindable var store: HistoryStore
    let onChoose: (ClipItem) -> Void

    @FocusState private var searchFocused: Bool

    var body: some View {
        let visible = store.visibleItems

        VStack(spacing: 0) {
            searchBar
            filterBar
            Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 1)
            if visible.isEmpty { emptyState } else { list(visible) }
            footer(count: visible.count)
        }
        .frame(width: AppController.panelSize.width, height: AppController.panelSize.height)
        .background { glass }
        .clipShape(RoundedRectangle(cornerRadius: panelRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: panelRadius, style: .continuous)
                .strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0.06), .white.opacity(0.18)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 1)
        }
        .onAppear { searchFocused = true }
        .onChange(of: store.focusToken) { searchFocused = true }
    }

    // MARK: Glass layers

    private var glass: some View {
        // Theme glows and sheen get stronger as the system Liquid Glass level moves towards "tinted".
        let level = store.glassLevel
        let glows = store.theme.glows
        return ZStack {
            if !store.nativeGlass { VisualEffectBlur(radius: panelRadius) }
            if glows.count == 2 {
                Circle().fill(glows[0].opacity(0.10 + 0.25 * level))
                    .frame(width: 340).blur(radius: 90).offset(x: -220, y: -170)
                Circle().fill(glows[1].opacity(0.07 + 0.20 * level))
                    .frame(width: 300).blur(radius: 90).offset(x: 240, y: 190)
            }
            LinearGradient(colors: [.white.opacity(0.03 + 0.09 * level), .clear],
                           startPoint: .top, endPoint: .bottom)
        }
    }

    // MARK: Sections

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(.secondary)
            TextField("Search clipboard history", text: $store.query)
                .textFieldStyle(.plain)
                .font(.system(size: 17))
                .focused($searchFocused)
            if !store.query.isEmpty {
                Button { store.query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
            }
            KeyCap("⌘⇧V")
        }
        .padding(.horizontal, 18)
        .frame(height: 56)
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(ClipFilter.ordered, id: \.self) { filter in
                    FilterChip(filter: filter, selected: store.filter == filter, accent: store.theme.accent) {
                        withAnimation(.easeOut(duration: 0.15)) { store.filter = filter }
                    }
                }
            }
            .padding(.horizontal, 14)
        }
        .padding(.bottom, 10)
    }

    private func list(_ items: [ClipItem]) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 3) {
                    ForEach(items) { item in
                        ClipRow(item: item,
                                selected: item.id == store.selectedID,
                                accent: store.theme.accent,
                                hovering: item.id == store.hoveredID,
                                onHover: { inside in
                                    if inside { store.hoveredID = item.id }
                                    else if store.hoveredID == item.id { store.hoveredID = nil }
                                },
                                onPin: { store.togglePin(item.id) },
                                onDelete: { withAnimation(.easeOut(duration: 0.15)) { store.delete(item.id) } })
                            .id(item.id)
                            .onTapGesture { onChoose(item) }
                    }
                }
                .padding(8)
            }
            .scrollIndicators(.never)
            .onChange(of: store.selectedID) { _, id in
                guard let id else { return }
                proxy.scrollTo(id)
            }
        }
    }

    private var emptyState: some View {
        let nothingSaved = store.items.isEmpty
        return VStack(spacing: 8) {
            Image(systemName: nothingSaved ? "doc.on.clipboard" : "magnifyingglass")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(.tertiary)
            Text(nothingSaved ? "Nothing copied yet" : "No matches")
                .font(.system(size: 14, weight: .semibold))
            Text(nothingSaved ? "Copy any text and it will appear here." : "Try another search or filter.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func footer(count: Int) -> some View {
        HStack(spacing: 14) {
            Text("\(count) \(count == 1 ? "item" : "items")")
                .foregroundStyle(.secondary)
            Spacer()
            Hint(key: "↩", label: store.autoPasteActive ? "Paste" : "Copy")
            Hint(key: "⌘P", label: "Pin")
            Hint(key: "⌘⌫", label: "Delete")
            Hint(key: "⇥", label: "Filter")
            Button {
                if store.confirmClear {
                    withAnimation { store.clearHistory() }
                    store.confirmClear = false
                } else {
                    store.confirmClear = true
                    Task {
                        try? await Task.sleep(for: .seconds(3))
                        store.confirmClear = false
                    }
                }
            } label: {
                Text(store.confirmClear ? "Clear unpinned?" : "Clear")
                    .foregroundStyle(store.confirmClear ? AnyShapeStyle(Color.red) : AnyShapeStyle(.secondary))
                    .padding(.horizontal, 9).padding(.vertical, 4)
                    .background(Capsule().fill(Color.primary.opacity(store.confirmClear ? 0.12 : 0.06)))
            }
            .buttonStyle(.plain)
            .help("Remove everything except pinned snippets")
        }
        .font(.system(size: 11, weight: .medium))
        .padding(.horizontal, 16)
        .frame(height: 38)
        .background(Color.primary.opacity(0.03))
    }
}

// MARK: - Row

struct ClipRow: View {
    let item: ClipItem
    let selected: Bool
    let accent: Color
    let hovering: Bool
    let onHover: (Bool) -> Void
    let onPin: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            CategoryBadge(item: item)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.preview)
                    .font(item.category == .code
                          ? .system(size: 12.5, design: .monospaced)
                          : .system(size: 13.5))
                    .lineLimit(2)
                    .truncationMode(.tail)
                HStack(spacing: 5) {
                    Text(item.category.title)
                    Text("·")
                    Text(RelativeTime.string(item.updatedAt))
                    Text("·")
                    Text("\(item.content.count) chars")
                }
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            HStack(spacing: 2) {
                if hovering || selected || item.pinned {
                    IconButton(symbol: item.pinned ? "pin.fill" : "pin",
                               tint: item.pinned ? .yellow : .secondary,
                               help: item.pinned ? "Unpin" : "Pin", action: onPin)
                }
                if hovering || selected {
                    IconButton(symbol: "trash", tint: .secondary, help: "Delete", action: onDelete)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(selected ? accent.opacity(0.18) : Color.primary.opacity(hovering ? 0.06 : 0))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(accent.opacity(selected ? 0.5 : 0), lineWidth: 1)
        }
        .contentShape(Rectangle())
        .onHover(perform: onHover)
    }
}

// MARK: - Small components

extension ClipCategory {
    var tint: Color {
        switch self {
        // System colours adapt to light and dark appearance.
        case .text: Color(nsColor: .secondaryLabelColor)
        case .link: Color(nsColor: .systemBlue)
        case .code: Color(nsColor: .systemPurple)
        case .email: Color(nsColor: .systemOrange)
        case .color: Color(nsColor: .systemPink)
        }
    }
}

struct CategoryBadge: View {
    let item: ClipItem

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(item.category.tint.opacity(0.16))
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(item.category.tint.opacity(0.3), lineWidth: 1)
            if item.category == .color, let swatch = Color(hex: item.content) {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(swatch)
                    .frame(width: 16, height: 16)
            } else {
                Image(systemName: item.category.symbol)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(item.category.tint)
            }
        }
        .frame(width: 30, height: 30)
    }
}

struct FilterChip: View {
    let filter: ClipFilter
    let selected: Bool
    let accent: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: filter.symbol).font(.system(size: 10.5, weight: .semibold))
                Text(filter.title).font(.system(size: 12, weight: .medium))
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .foregroundStyle(selected ? Color.primary : Color.secondary)
            .background(Capsule().fill(selected ? accent.opacity(0.25) : Color.primary.opacity(0.05)))
            .overlay(Capsule().strokeBorder(selected ? accent.opacity(0.55) : Color.primary.opacity(0.08), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

struct IconButton: View {
    let symbol: String
    let tint: Color
    let help: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: 26, height: 26)
        }
        .buttonStyle(CircleButtonStyle())
        .help(help)
    }
}

/// Soft glass circle behind icon buttons, brighter while pressed.
struct CircleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Circle().fill(Color.primary.opacity(configuration.isPressed ? 0.18 : 0.07)))
            .contentShape(Circle())
    }
}

struct KeyCap: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .medium, design: .rounded))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6).padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.08)))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.primary.opacity(0.12), lineWidth: 1))
    }
}

struct Hint: View {
    let key: String
    let label: String

    var body: some View {
        HStack(spacing: 4) {
            KeyCap(key)
            Text(label).foregroundStyle(.secondary)
        }
    }
}

// MARK: - Helpers

/// Real behind-window blur, masked to the panel's rounded corners.
struct VisualEffectBlur: NSViewRepresentable {
    let radius: CGFloat

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        view.maskImage = Self.roundedMask(radius: radius)
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}

    private static func roundedMask(radius: CGFloat) -> NSImage {
        let edge = radius * 2 + 1
        let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }
}

enum RelativeTime {
    static func string(_ date: Date) -> String {
        let s = Int(Date().timeIntervalSince(date))
        switch s {
        case ..<60: return "just now"
        case ..<3600: return "\(s / 60)m ago"
        case ..<86_400: return "\(s / 3600)h ago"
        case ..<604_800: return "\(s / 86_400)d ago"
        default: return date.formatted(.dateTime.month(.abbreviated).day())
        }
    }
}

extension Color {
    /// Parses #RGB, #RRGGBB and #RRGGBBAA.
    init?(hex raw: String) {
        var hex = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard hex.hasPrefix("#") else { return nil }
        hex.removeFirst()
        if hex.count == 3 { hex = hex.map { "\($0)\($0)" }.joined() }
        if hex.count == 6 { hex += "FF" }
        guard hex.count == 8, let value = UInt64(hex, radix: 16) else { return nil }
        self.init(.sRGB,
                  red: Double((value >> 24) & 0xFF) / 255,
                  green: Double((value >> 16) & 0xFF) / 255,
                  blue: Double((value >> 8) & 0xFF) / 255,
                  opacity: Double(value & 0xFF) / 255)
    }
}
