import Foundation

/// Turns an agent's Markdown answer into one line that is worth hearing.
public enum Line {
    /// The first sentence, and the question the answer ends with if it asks one.
    public static func spoken(_ markdown: String, limit: Int = 220) -> String {
        let sentences = prose(markdown).flatMap(sentences)
        guard let first = sentences.first else { return "" }
        var line = first
        if let last = sentences.last, last != first, last.hasSuffix("?") { line += " " + last }
        return shorten(line, to: limit)
    }

    /// Paragraphs without code, tables, headings, links' targets and marks.
    static func prose(_ markdown: String) -> [String] {
        var paragraphs: [String] = []
        var inCode = false
        for raw in markdown.split(separator: "\n", omittingEmptySubsequences: false) {
            var line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("```") || line.hasPrefix("~~~") { inCode.toggle(); continue }
            if inCode || line.isEmpty || line.hasPrefix("|") || line.hasPrefix("#") || line.hasPrefix("---") { continue }
            for (pattern, replacement) in marks {
                line = line.replacingOccurrences(of: pattern, with: replacement, options: .regularExpression)
            }
            if !line.isEmpty { paragraphs.append(line) }
        }
        return paragraphs
    }

    private static let marks: [(String, String)] = [
        (#"^([-*+]|\d+[.)])\s+"#, ""), (#"^>\s*"#, ""),
        (#"!\[[^\]]*\]\([^)]*\)"#, ""), (#"\[([^\]]+)\]\([^)]*\)"#, "$1"),
        (#"https?://\S+"#, "a link"), (#"\*\*|__|`"#, ""), (#"(?<!\w)[*_](?=\S)|(?<=\S)[*_](?!\w)"#, ""),
        // "/a/b/Parser.swift:12" is unbearable to listen to; "Parser.swift" is enough.
        (#"(?<![\w/])[~.]{0,2}/?(?:[\w.-]+/)+([\w-]+\.\w+)(?::\d+)*"#, "$1"), (#"(?<![\w/])~?/(?:[\w.-]+/)+([\w.-]*\w)"#, "$1"),
        (#"\s+"#, " "),
    ]

    static func sentences(_ paragraph: String) -> [String] {
        var result: [String] = []
        paragraph.enumerateSubstrings(in: paragraph.startIndex..., options: [.bySentences, .localized]) { part, _, _, _ in
            let part = part?.trimmingCharacters(in: .whitespaces) ?? ""
            if !part.isEmpty { result.append(part) }
        }
        return result
    }

    static func shorten(_ line: String, to limit: Int) -> String {
        guard line.count > limit else { return line }
        let cut = line.prefix(limit)
        let end = cut.lastIndex { ",;:".contains($0) } ?? cut.lastIndex(of: " ") ?? cut.endIndex
        return cut[..<end] + "."
    }
}
