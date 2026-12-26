import Foundation

/// One-tap notes. They live in the note text, separated by commas, so collectors can edit them by hand.
enum WatchNoteTag {
    static let all = [
        "Bought new", "Pre-owned", "Gift", "Inherited", "First owner",
        "Daily wear", "Special occasions", "Grail", "Limited edition", "Vintage",
        "Just serviced", "Needs service", "Under warranty", "Never polished",
        "Extra straps", "Spare links", "Keeping forever", "Might sell"
    ]

    /// Picking one side drops the other.
    private static let opposites = [
        ["Bought new", "Pre-owned"], ["First owner", "Pre-owned"], ["First owner", "Inherited"],
        ["Bought new", "Inherited"], ["Just serviced", "Needs service"], ["Keeping forever", "Might sell"]
    ]

    static func parts(of notes: String) -> [String] {
        notes.components(separatedBy: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    static func toggling(_ tag: String, in notes: String) -> String {
        var parts = parts(of: notes)
        if parts.contains(tag) {
            parts.removeAll { $0 == tag }
        } else {
            let dropped = opposites.filter { $0.contains(tag) }.flatMap { $0 }
            parts.removeAll(where: dropped.contains)
            parts.append(tag)
        }
        return parts.joined(separator: ", ")
    }
}
