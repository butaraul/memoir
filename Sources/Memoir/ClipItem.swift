import Foundation

enum ClipCategory: String, CaseIterable, Sendable {
    case text, link, code, email, color

    var title: String {
        switch self {
        case .text: "Text"
        case .link: "Links"
        case .code: "Code"
        case .email: "Email"
        case .color: "Colors"
        }
    }

    var symbol: String {
        switch self {
        case .text: "text.alignleft"
        case .link: "link"
        case .code: "chevron.left.forwardslash.chevron.right"
        case .email: "envelope"
        case .color: "paintpalette"
        }
    }

    /// Guesses what kind of snippet a piece of copied text is.
    static func classify(_ raw: String) -> ClipCategory {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let singleToken = !s.contains(where: \.isWhitespace)

        if s.range(of: #"^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$"#, options: .regularExpression) != nil
            || s.range(of: #"^rgba?\(\s*\d{1,3}\s*,\s*\d{1,3}\s*,\s*\d{1,3}\s*(,\s*[\d.]+\s*)?\)$"#, options: .regularExpression) != nil {
            return .color
        }
        if singleToken {
            let lower = s.lowercased()
            if ["http://", "https://", "ftp://", "file://", "www."].contains(where: { lower.hasPrefix($0) }) {
                return .link
            }
            if s.range(of: #"^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$"#, options: [.regularExpression, .caseInsensitive]) != nil {
                return .email
            }
        }
        return looksLikeCode(s) ? .code : .text
    }

    private static func looksLikeCode(_ s: String) -> Bool {
        let signals = [
            "{\n", "}\n", ";\n", "=>", "->", "==", "!=", "&&", "||", "</", "/>",
            "func ", "def ", "class ", "import ", "const ", "let ", "var ", "return ",
            "#include", "public ", "private ", "fn ", "print(", "console.", "SELECT ", "local ",
        ]
        var score = signals.reduce(0) { $0 + (s.contains($1) ? 1 : 0) }
        let lines = s.split(separator: "\n", omittingEmptySubsequences: false)
        if lines.count > 1, lines.filter({ $0.hasPrefix("    ") || $0.hasPrefix("\t") }).count >= 1 { score += 1 }
        if s.hasSuffix(";") || s.hasSuffix("}") { score += 1 }
        return score >= 2
    }
}

struct ClipItem: Identifiable, Equatable, Sendable {
    let id: Int64
    var content: String
    var category: ClipCategory
    var pinned: Bool
    var updatedAt: Date

    /// Single-line preview with collapsed whitespace.
    var preview: String {
        let collapsed = content
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " ⏎ ")
        return String(collapsed.prefix(400))
    }
}
