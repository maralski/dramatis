import Foundation

/// A voice, described in words. The model makes the voice from the description.
public struct Character: Codable, Equatable, Sendable {
    public var name: String
    public var voice: String
    public init(name: String, voice: String) { self.name = name; self.voice = voice }
}

/// Gives every project a character, and keeps it, so you know who is speaking without looking.
public struct Troupe: Codable, Equatable, Sendable {
    public var characters: [Character]
    /// Character names by project. Edit this to choose who plays what.
    public var roles: [String: String]

    public init(characters: [Character] = Troupe.standard, roles: [String: String] = [:]) {
        self.characters = characters; self.roles = roles
    }

    public mutating func character(for project: String) -> Character {
        if let name = roles[project], let known = characters.first(where: { $0.name == name }) { return known }
        // The one with the fewest roles, so that two projects only share a voice when there are more projects than voices.
        let load = Dictionary(grouping: roles.values, by: { $0 }).mapValues(\.count)
        let choice = characters.min { load[$0.name, default: 0] < load[$1.name, default: 0] } ?? Troupe.standard[0]
        roles[project] = choice.name
        return choice
    }

    /// Age, pitch, texture and pace make a voice. "A sea captain" on its own can come out as anyone.
    public static let standard = [
        Character(name: "Captain", voice: "An old man with a deep, rough, gravelly voice, speaking slowly and gruffly, like a sea captain."),
        Character(name: "Host", voice: "A young woman with a bright, high, cheerful voice, speaking fast and smiling, like a radio host."),
        Character(name: "Computer", voice: "A middle-aged woman with a calm, clear, even voice, speaking precisely and without emotion, like a computer."),
        Character(name: "Butler", voice: "An elderly English man with a dry, refined, polite voice, speaking formally in a British accent."),
        Character(name: "Detective", voice: "A middle-aged man with a very low, tired, husky voice, speaking slowly and quietly."),
        Character(name: "Coach", voice: "A young man with a loud, energetic, excited voice, speaking fast and forcefully, like a sports coach."),
        Character(name: "Librarian", voice: "A young woman with a soft, gentle, breathy voice, speaking quietly, almost whispering."),
        Character(name: "Witch", voice: "A very old woman with a high, creaky, shrill voice, speaking with sinister glee."),
    ]
}
