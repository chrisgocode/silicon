import Foundation

struct Appearance: Codable, Equatable, Sendable {
    var name = "Guest", portrait = 0, title = 0, showStage = false
    static let portraits = ["Relay", "Amber", "Violet", "Blue"]
    static let titles = ["No title", "Engineer", "Operator", "Signal keeper"]

    // @spec CLI-PROF-008, CLI-PROF-009, CLI-PROF-018
    var normalized: String? {
        let scalars = name.unicodeScalars
        guard !scalars.contains(where: {
            [.control, .lineSeparator, .paragraphSeparator].contains($0.properties.generalCategory) || $0.properties.isBidiControl
        }) else { return nil }
        let trimmed = name.trimmingCharacters(in: .whitespaces.subtracting(CharacterSet(charactersIn: "\u{200B}")))
        guard (1...14).contains(trimmed.count), trimmed.unicodeScalars.contains(where: {
            !$0.properties.isDefaultIgnorableCodePoint && ![.format, .spaceSeparator, .nonspacingMark, .enclosingMark].contains($0.properties.generalCategory)
        }) else { return nil }
        return trimmed
    }
}

/// Private data has its own SQLite lifetime. A retired save can never initialize a new owner.
@MainActor final class Profiles {
    struct Option: Codable, Equatable {
        var number: Int?
        var value: Appearance
        init(number: Int?, value: Appearance) { self.number = number; self.value = value }
    }
    struct Card: Equatable {
        let owner: String, save: String, number: Int, revision: Int
        var value: Appearance, choices: [Option], edited: Bool
    }
    let db: Database
    #if DEBUG && os(iOS)
    var beforeWrite: (() throws -> Void)?
    var afterWrite: (() throws -> Void)?
    #endif
    // @spec CLI-OWN-001, CLI-OWN-002, CLI-OWN-003, CLI-OWN-004, CLI-OWN-029, CLI-OWN-031
    init(_ directory: URL) throws {
        let url = directory.appendingPathComponent("profiles.sqlite")
        db = try Database(url)
        try db.rows("create table if not exists appearance(owner text primary key, revision integer not null, value blob, choices blob, edited integer)")
        try db.rows("create table if not exists binding(number integer primary key autoincrement, save text unique, owner text, verified text)")
        try db.rows("create table if not exists mapping(player text primary key, owner text)")
        try db.rows("create table if not exists retired(save text primary key)")
        try db.rows("create table if not exists closedLabel(save text primary key, number integer not null)")
        #if os(iOS)
        // WAL and shared memory can be created by the first schema write.
        var flags = URLResourceValues()
        flags.isExcludedFromBackup = true
        for suffix in ["", "-wal", "-shm"] where FileManager.default.fileExists(atPath:url.path + suffix) {
            var file = URL(fileURLWithPath:url.path + suffix)
            try file.setResourceValues(flags)
            try FileManager.default.setAttributes([.protectionKey:FileProtectionType.completeUntilFirstUserAuthentication],ofItemAtPath:file.path)
        }
        #endif
    }
    struct Reset: Equatable {
        let owner: String, save: String, revision: Int
    }
    // Bind a reset to metadata that remains readable even when the JSON payload is damaged.
    // @spec CLI-OWN-011, CLI-OWN-033
    func resetTarget(_ save: String) throws -> Reset {
        guard let r = try db.rows("""
            select owner,revision from binding join appearance using(owner)
            where save=? and not exists(select 1 from retired where save=?)
            """, save, save).first, let owner = r["owner"] as? String,
              let revision = r["revision"] as? Int else { throw NotNow.gone }
        return Reset(owner: owner, save: save, revision: revision)
    }
    func reset(_ expected: Reset) throws {
        try db.transaction {
            guard try resetTarget(expected.save) == expected else { throw NotNow.gone }
            try db.rows("update appearance set value=?,choices=?,revision=revision+1,edited=1 where owner=?",
                        JSONEncoder().encode(Appearance()),Data("[]".utf8),expected.owner)
        }
    }
    func read(_ save: String) throws -> Card? {
        guard let r = try db.rows("select * from binding join appearance using(owner) where save=?",save).first else { return nil }
        let decoder = JSONDecoder()
        guard let owner = r["owner"] as? String, let number = r["number"] as? Int, let revision = r["revision"] as? Int,
              let value = r["value"] as? Data, let choices = r["choices"] as? Data else { throw NotNow.gone }
        return try Card(owner: owner, save: save, number: number, revision: revision,
                        value: decoder.decode(Appearance.self, from: value), choices: decoder.decode([Option].self, from: choices), edited: r["edited"] as? Int == 1)
    }
    // @spec CLI-OWN-005, CLI-OWN-006, CLI-OWN-007, CLI-OWN-008, CLI-OWN-024
    func open(_ save: String, verified: String?) throws -> Card {
        try db.transaction {
            guard try db.rows("select 1 from retired where save=?",save).isEmpty else { throw NotNow.gone }
            if try read(save) == nil {
                let owner = newId()
                try db.rows("insert into appearance values (?,0,?,?,0)",owner,JSONEncoder().encode(Appearance()),Data("[]".utf8))
                try db.rows("insert into binding(save,owner) values (?,?)",save,owner)
            }
            if let verified { try verify(save, verified) }
        }
        guard let result = try read(save) else { throw NotNow.gone }
        return result
    }
    // @spec CLI-OWN-013, CLI-OWN-014, CLI-OWN-015, CLI-OWN-016, CLI-OWN-017, CLI-OWN-019, CLI-OWN-034, CLI-OWN-035
    private func verify(_ save: String, _ player: String) throws {
        guard let incoming = try read(save) else { throw NotNow.gone }
        try db.rows("update binding set verified=? where save=?",player,save)
        try db.rows("insert or ignore into mapping values (?,?)",player,incoming.owner)
        guard let other = try db.rows("select save from binding join mapping using(owner) where player=? order by number limit 1",player).first?["save"] as? String,
              var mapped = try read(other), mapped.owner != incoming.owner,
              try db.rows("select 1 from binding where owner in (?,?) and verified is not ?",incoming.owner,mapped.owner,player).isEmpty else { return }
        let incomingOptions = incoming.choices.isEmpty && incoming.edited ? [Option(number: incoming.number, value: incoming.value)] : incoming.choices
        for option in incomingOptions {
            if !mapped.edited { mapped.value = option.value; mapped.edited = true }
            else if mapped.value != option.value && !mapped.choices.contains(where: { $0.value == option.value }) {
                if mapped.choices.isEmpty { mapped.choices = [Option(number: mapped.number, value: mapped.value)] }
                mapped.choices.append(option)
            }
        }
        try update(mapped)
        try db.rows("update binding set owner=? where owner=?",mapped.owner,incoming.owner)
        try db.rows("update mapping set owner=? where owner=?",mapped.owner,incoming.owner)
        try db.rows("delete from appearance where owner=?",incoming.owner)
    }
    private func update(_ c: Card) throws {
        try db.rows("update appearance set revision=revision+1,value=?,choices=?,edited=? where owner=? and revision=?",
                    JSONEncoder().encode(c.value),JSONEncoder().encode(c.choices),c.edited ? 1 : 0,c.owner,c.revision)
        guard try db.rows("select changes() as n").first?["n"] as? Int == 1 else { throw NotNow.gone }
    }
    // @spec CLI-OWN-012, CLI-OWN-018, CLI-OWN-020, CLI-OWN-021, CLI-OWN-022, CLI-OWN-023, CLI-OWN-032, CLI-OWN-033
    func write(_ draft: Appearance, for original: Card, choosing: Bool = false) throws -> Card {
        var c = original
        #if DEBUG && os(iOS)
        try beforeWrite?()
        #endif
        try db.transaction {
            guard try read(original.save) == original, let name = draft.normalized,
                  choosing ? c.choices.contains(where: { $0.value == draft }) : c.choices.isEmpty else { throw NotNow.gone }
            c.value = draft; c.value.name = name; c.edited = true; c.choices = []
            try update(c)
        }
        #if DEBUG && os(iOS)
        try afterWrite?()
        #endif
        guard let committed = try read(original.save), committed.owner == original.owner else { throw NotNow.gone }
        return committed
    }
    // Keep only the private number until this machine is erased. It cannot resolve an owner.
    func closedNumber(_ save: String) throws -> Int? {
        try db.rows("select number from closedLabel where save=?",save).first?["number"] as? Int
    }
    // @spec CLI-OWN-025, CLI-OWN-026, CLI-OWN-027, CLI-DEL-014
    func remove(_ save: String, entire: Bool) throws {
        try db.transaction {
            if !entire { try db.rows("delete from closedLabel where save=?",save) }
            try db.rows("insert or ignore into retired values (?)",save)
            guard let row = try db.rows("select owner,number from binding where save=?",save).first,
                  let owner = row["owner"] as? String else { return }
            if entire {
                try db.rows("insert or ignore into closedLabel select save,number from binding where owner=?",owner)
                try db.rows("insert or ignore into retired select save from binding where owner=?",owner)
            }
            if try entire || (db.rows("select 1 from binding where owner=? and save<>?",owner,save).isEmpty) {
                try db.rows("delete from binding where owner=?",owner)
                try db.rows("delete from mapping where owner=?",owner)
                try db.rows("delete from appearance where owner=?",owner)
            } else if var c = try read(save) {
                for i in c.choices.indices where c.choices[i].number == c.number { c.choices[i].number = nil }
                try update(c)
                try db.rows("delete from binding where save=?",save)
            }
        }
    }
}
