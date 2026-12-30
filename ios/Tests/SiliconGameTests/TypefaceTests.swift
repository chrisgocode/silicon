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
            for word in [".alert(", ".confirmationDialog(", ".actionSheet(", "ContentUnavailableView", "systemName:", "systemImage:", "Menu {", "Menu(", "Picker(", ".navigationTitle(", ".font(.system", ".font(.title", ".font(.body", ".font(.headline", ".font(.caption"] {
                #expect(!text.contains(word), "\(name):\(line) uses \(word)")
            }
        }
    }
    // The game draws its own switches, lists, pages, loaders and scroll bars, and nothing fades under a finger.
    // @spec CLI-LAY-024, CLI-LAY-025
    @Test func nothingLooksLikeAnAppleDefault() throws {
        for (name, line, text) in try Self.sources() {
            for word in ["ProgressView", "List {", " List(", "Section {", "Form {", "LabeledContent", "Divider()", "NavigationStack", "NavigationLink", ".sheet(", ".popover(", ".buttonStyle(.", ".borderless", ".opacity(configuration", "Stepper(", "Slider("] {
                #expect(!text.contains(word), "\(name):\(line) uses \(word)")
            }
        }
        // Every switch gets the game's style, from itself or from the group around it.
        let text = try Self.sources().map(\.text)
        #expect(text.contains { $0.contains(".toggleStyle(PixelToggle())") } && !text.contains { $0.contains(".tint(Layer") })
    }
    // Every pixel of a symbol is either there or not. A soft edge would show beside the picture of the machine.
    // @spec CLI-LAY-023
    @Test func everythingOnOnePageHasItsOwnSymbol() {
        let c = skills
        everySymbolStands(parts: c.parts.map(\.item) + c.upgrades.map(\.item), projects: c.research.map(\.feature), designs: c.designs.map { ($0.item, $0.raises) })
        let w = wide
        everySymbolStands(parts: w.parts.map(\.item) + w.upgrades.map(\.item), projects: w.research.map(\.feature), designs: w.designs.map { ($0.item, $0.effects[0].raises) })
        // The rows of the Hub have one of their own each too.
        for page in [w.tasks.kinds.map(\.item), w.breakthroughs.map(\.item)] { #expect(page.allSatisfy { Art.work($0) != "grid" || $0 == "primes" || $0 == "stacked" }, "\(page.filter { Art.work($0) == "grid" })") }
        #expect(Art.symbol("unknown") == "grid")
    }
    private func everySymbolStands(parts: [String], projects: [String], designs: [(String, String)]) {
        for page in [parts, projects] { #expect(Set(page.map { Art.symbol($0) }).count == page.count, "\(page.map { Art.symbol($0) })") }
        let folder = Self.ios.appendingPathComponent("Sources/SiliconGame/Resources/Arcade")
        for key in (parts + projects).map({ Art.symbol($0) }) + designs.map({ Art.symbol($0.0, raises: $0.1) }) {
            #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent(key + ".png").path), "\(key)")
        }
        #expect(designs.allSatisfy { Art.symbol($0.0, raises: $0.1) != "grid" })
    }
}

// @spec CLI-SET-006
@Test func unsentDecisionsAreCountedInPlainWords() {
    #expect([0, 1, 2, 1200].map(Words.unsent) == ["No unsent decisions", "1 unsent decision", "2 unsent decisions", "1,200 unsent decisions"])
}
