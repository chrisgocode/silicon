import Foundation
import Testing
@testable import SiliconGame

/// Everything the app writes itself uses the pixel typeface. These tests read the sources, because a missing sign is replaced by Apple's typeface without a word.
@Suite struct Typeface {
    private static let ios = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    /// The code without comments.
    private static func sources() throws -> [(name: String, line: Int, text: String)] {
        try ["Sources", "App/Sources"].flatMap { folder in
            let files = FileManager.default.enumerator(at: ios.appendingPathComponent(folder), includingPropertiesForKeys: nil)!.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
            return try files.flatMap { file in
                try String(contentsOf: file, encoding: .utf8).split(separator: "\n", omittingEmptySubsequences: false).enumerated().map { i, line in
                    (file.lastPathComponent, i + 1, String(line.replacing(#/(^|\s)//.+/#, with: "")))
                }
            }
        }
    }
    /// The characters in the typeface, from its table for the basic plane.
    private static func characters() throws -> Set<UInt32> {
        let d = [UInt8](try Data(contentsOf: ios.appendingPathComponent("Sources/SiliconGame/Resources/Arcade/Jersey10.ttf")))
        func short(_ i: Int) -> Int { Int(d[i]) << 8 | Int(d[i + 1]) }
        func long(_ i: Int) -> Int { short(i) << 16 | short(i + 2) }
        var found = Set<UInt32>()
        for t in 0..<short(4) where String(decoding: d[(12 + 16 * t)..<(16 + 16 * t)], as: UTF8.self) == "cmap" {
            let map = long(20 + 16 * t)
            for k in 0..<short(map + 2) {
                let s = map + long(map + 8 + 8 * k)
                guard short(s) == 4 else { continue }
                let double = short(s + 6)
                for g in stride(from: 0, to: double, by: 2) { let end = short(s + 14 + g), start = short(s + 16 + double + g); if start < 0xffff { found.formUnion((start...end).map(UInt32.init)) } }
            }
        }
        return found
    }

    // @spec CLI-LAY-020
    @Test func everySignInTheAppIsInTheTypeface() throws {
        let known = try Self.characters()
        #expect(known.count > 300)
        for (name, line, text) in try Self.sources() {
            for c in text.unicodeScalars where c.value > 126 { #expect(known.contains(c.value), "\(name):\(line) shows \(c), which the typeface lacks") }
        }
        #expect(!Words.plain("5:12\u{202F}PM").unicodeScalars.contains { !known.contains($0.value) })
    }
    // Apple's own dialogs, menus and symbols cannot use another typeface. Its sign-in button must not.
    // @spec CLI-LAY-020
    @Test func nothingBringsItsOwnTypeface() throws {
        for (name, line, text) in try Self.sources() {
            for word in [".alert(", ".confirmationDialog(", ".actionSheet(", "ContentUnavailableView", "systemName:", "systemImage:", "Menu {", "Menu(", "Picker(", "ProgressView(\"", ".navigationTitle(", ".font(.system", ".font(.title", ".font(.body", ".font(.headline", ".font(.caption"] {
                #expect(!text.contains(word), "\(name):\(line) uses \(word)")
            }
        }
    }
    // The bar beside a goal shows the share already.
    // @spec CLI-UI-013
    @Test func aGoalIsWrittenWithoutItsShare() {
        let p = Progress(stage: "server", threshold: Amount("90"), share: 0.12, text: "Server II at 90 Operations, 12% reached, pays 4 Insights")
        #expect(p.goal == "Server II at 90 Operations, pays 4 Insights")
    }
}

// @spec CLI-SET-006
@Test func unsentDecisionsAreCountedInPlainWords() {
    #expect([0, 1, 2, 1200].map(Words.unsent) == ["No unsent decisions", "1 unsent decision", "2 unsent decisions", "1,200 unsent decisions"])
}
