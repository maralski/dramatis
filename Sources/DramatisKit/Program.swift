import Foundation

public enum Program {
    /// The full path of a program as it was called. A bare name is looked up like the shell does.
    /// Links are kept: Homebrew's stays the same when the version behind it changes.
    public static func path(of called: String, searching folders: [String]) -> String {
        let found = called.contains("/") ? nil : folders.map { $0 + "/" + called }.first(where: FileManager.default.isExecutableFile)
        return URL(fileURLWithPath: found ?? called).standardizedFileURL.path
    }
}
