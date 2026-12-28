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

    public static let standard = [
        Character(name: "Captain", voice: "a gravelly old sea captain"),
        Character(name: "Host", voice: "a cheerful young radio host"),
        Character(name: "Computer", voice: "a calm, precise ship's computer"),
        Character(name: "Butler", voice: "a dry, impeccably polite elderly English butler"),
        Character(name: "Detective", voice: "a world-weary detective with a low, slow voice"),
        Character(name: "Coach", voice: "an energetic sports coach giving a pep talk"),
        Character(name: "Librarian", voice: "a soft-spoken librarian, almost whispering"),
        Character(name: "Witch", voice: "a cackling old witch"),
    ]
}
