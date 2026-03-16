import Foundation

// MARK: - TextCorrector

/// Lightweight rule-based post-processing for transcribed text.
/// Zero memory overhead — no model required.
enum TextCorrector {

    // MARK: - Public API

    /// Apply all corrections in sequence.
    static func correct(_ text: String) -> String {
        var s = text
        s = removeSurroundingWhitespace(s)
        s = removeFillers(s)
        s = removeImmediateRepetitions(s)
        s = capitalizeAfterPunctuation(s)
        s = removeSurroundingWhitespace(s)
        return s
    }

    // MARK: - Rules

    /// Remove common filler words (language-agnostic + French + English).
    private static let fillerPattern: NSRegularExpression = {
        // Match whole-word fillers, case-insensitive
        let fillers = [
            "euh", "euhm", "hm", "hmm", "hmmm",
            "um", "umm", "uh", "uhh",
            "ah", "eh",
        ]
        let pattern = "\\b(" + fillers.joined(separator: "|") + ")\\b[,.]?"
        return try! NSRegularExpression(pattern: pattern, options: .caseInsensitive)
    }()

    private static func removeFillers(_ text: String) -> String {
        let range = NSRange(text.startIndex..., in: text)
        var result = fillerPattern.stringByReplacingMatches(in: text, range: range, withTemplate: "")
        // Collapse multiple spaces left behind
        result = result.replacingOccurrences(of: "  +", with: " ", options: .regularExpression)
        return result
    }

    /// Remove immediate word repetitions: "je je vais" → "je vais".
    private static let repetitionPattern: NSRegularExpression =
        try! NSRegularExpression(pattern: "\\b(\\w+)(\\s+\\1)+\\b", options: .caseInsensitive)

    private static func removeImmediateRepetitions(_ text: String) -> String {
        let range = NSRange(text.startIndex..., in: text)
        return repetitionPattern.stringByReplacingMatches(
            in: text, range: range, withTemplate: "$1"
        )
    }

    /// Capitalize the first letter after `.`, `!`, `?`, and at the very start.
    private static func capitalizeAfterPunctuation(_ text: String) -> String {
        guard !text.isEmpty else { return text }
        var chars = Array(text)

        // Capitalize first non-space character
        if let first = chars.indices.first(where: { !chars[$0].isWhitespace }) {
            chars[first] = Character(chars[first].uppercased())
        }

        // Capitalize after sentence-ending punctuation followed by space(s)
        var afterPunct = false
        for i in chars.indices {
            let c = chars[i]
            if c == "." || c == "!" || c == "?" {
                afterPunct = true
            } else if afterPunct {
                if c.isWhitespace {
                    continue
                } else if c.isLetter {
                    chars[i] = Character(c.uppercased())
                }
                afterPunct = false
            }
        }

        return String(chars)
    }

    private static func removeSurroundingWhitespace(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
