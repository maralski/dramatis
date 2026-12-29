import Foundation
import Testing
@testable import DramatisKit

@Test func readsTheFirstSentenceAndTheClosingQuestion() {
    let answer = """
    ## Done

    **All 42 tests pass** in `/Users/me/app/Sources/Parser.swift:12`. I also tidied the imports.

    ```swift
    let x = 1
    ```
    | a | b |
    - See [the docs](https://example.com/a).

    Shall I delete the old migration?
    """
    #expect(Line.spoken(answer) == "All 42 tests pass in Parser.swift. Shall I delete the old migration?")
}

@Test(arguments: [
    ("", ""), ("```\ncode\n```", ""), ("One. Two.", "One."), ("Ready?", "Ready?"),
    ("Use snake_case_names and 3 * 4.", "Use snake_case_names and 3 * 4."),
    ("See https://a.b/c?d now.", "See a link now."), ("1. First step done", "First step done"),
    ("Tests and/or lint.", "Tests and/or lint."),
])
func linesStayReadable(markdown: String, line: String) { #expect(Line.spoken(markdown) == line) }

@Test func longLinesEndAtAPause() {
    let line = Line.spoken(String(repeating: "a long clause, ", count: 40) + "end.")
    #expect(line.count <= 221 && line.hasSuffix("clause."))
}

@Test func hooksBecomeEvents() {
    func event(_ json: String) -> Event? { Event(hook: Data(json.utf8)) }
    let stop = event(#"{"hook_event_name":"Stop","session_id":"s","cwd":"/x/shop","last_assistant_message":"Done."}"#)
    #expect(stop?.kind == .finished && stop?.project == "shop" && stop?.message == "Done.")
    let ask = event(#"{"hook_event_name":"Notification","cwd":"/x/shop","message":"Claude needs your permission"}"#)
    #expect(ask?.kind == .needsYou)
    let codex = event(#"{"type":"agent-turn-complete","thread-id":"t","cwd":"/x/api","last-assistant-message":"Fixed."}"#)
    #expect(codex?.project == "api" && codex?.kind == .finished)
    #expect(event(#"{"hook_event_name":"Stop","stop_hook_active":true,"last_assistant_message":"x"}"#) == nil)
    #expect(event(#"{"hook_event_name":"Notification","notification_type":"idle_prompt","message":"x"}"#) == nil)
    #expect(event("not json") == nil)
}

@Test func projectsKeepTheirOwnCharacter() {
    var troupe = Troupe()
    let names = (0..<8).map { troupe.character(for: "p\($0)").name }
    #expect(Set(names).count == 8)
    #expect(troupe.character(for: "p3").name == names[3])
    troupe.roles["p3"] = "Witch"
    #expect(troupe.character(for: "p3").name == "Witch")
    troupe.roles["p4"] = "Nobody"
    #expect(troupe.characters.contains(troupe.character(for: "p4")))
}

@Test func thoseWhoWaitForYouSpeakFirst() {
    func event(_ kind: Event.Kind, _ session: String, _ time: Double) -> Event {
        Event(kind: kind, session: session, project: "my-shop", message: session, date: Date(timeIntervalSince1970: time))
    }
    let events = [event(.finished, "a", 1), event(.finished, "a", 3), event(.finished, "b", 2), event(.needsYou, "c", 4)]
    #expect(Playbill.order(events).map(\.session) == ["c", "b", "a"])
    #expect(Playbill.line(for: events[0]) == "my shop: a")
}

@Test func castsTheTakeThatSoundsLeastLikeTheOthers() {
    let cast: [[Float]] = [[1, 0, 0], [0, 1, 0]]
    #expect(Casting.mostDistinct([[1, 0.1, 0], [0.2, 0.2, 1], [0, 2, 0.1]], from: cast) == 1)
    #expect(Casting.mostDistinct([[1, 0, 0]], from: []) == 0)
    #expect(Casting.mostDistinct([], from: cast) == nil)
    #expect(Casting.isUsable(seconds: 5, finished: true))
    #expect(!Casting.isUsable(seconds: 5, finished: false) && !Casting.isUsable(seconds: 19, finished: true))
}

@Test func aNewDescriptionGetsANewRecording() {
    let captain = Character(name: "Old Captain/2", voice: "deep")
    #expect(captain.recordingName == Character(name: "Old Captain/2", voice: "deep").recordingName)
    #expect(captain.recordingName != Character(name: "Old Captain/2", voice: "high").recordingName)
    #expect(captain.recordingName.hasPrefix("old-captain-2-"))
}

@Test func findsItselfWhenCalledByName() {
    #expect(Program.path(of: "sh", searching: ["/nowhere", "/bin"]) == "/bin/sh")
    #expect(Program.path(of: "/bin/../bin/sh", searching: []) == "/bin/sh")
}

@Test func onlyALastingPlaceGoesIntoTheSettings() {
    #expect(Program.isLasting("/Applications/Dramatis.app"))
    #expect(!Program.isLasting("/Volumes/Dramatis/Dramatis.app"))
    #expect(!Program.isLasting("/private/var/folders/x/T/AppTranslocation/1-2/d/Dramatis.app"))
}

/// Plays a line that is made at `rate` seconds of work per second of sound: how late it starts, and whether it runs dry.
private func rehearse(seconds: Double, expected: Double, rate: Double) -> (start: Double, gap: Bool) {
    let chunk = 0.08
    var start: Double?
    for n in 1...Int(seconds / chunk) {
        let ready = Double(n) * chunk, now = ready * rate
        if let start, now > start + ready - chunk { return (start, true) }
        if start == nil, Pacing.canStart(ready: ready, elapsed: now, expected: expected) { start = now }
    }
    return (start ?? seconds * rate, false)
}

@Test(arguments: [0.2, 0.6, 1.0, 1.2, 2.0, 4.0])
func aLineNeverRunsDry(rate: Double) {
    // Lines can be as long as expected, or much shorter.
    for seconds in [1.0, 4.0, 10.0] {
        #expect(!rehearse(seconds: seconds, expected: 10, rate: rate).gap)
        #expect(!rehearse(seconds: seconds, expected: seconds, rate: rate).gap)
    }
}

@Test func aFastMacStartsAtOnceAndASlowOneOnlyWaitsForTheDifference() {
    #expect(rehearse(seconds: 10, expected: 10, rate: 0.2).start < 0.1)
    #expect(rehearse(seconds: 10, expected: 10, rate: 1.2).start < 5)
}
