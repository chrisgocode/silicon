//! Used by build-engine-apple.sh: pack IN OUT HEADER PLATFORM OLDEST-SYSTEM PRIVATE-PATH...
//! Copies a Mach-O archive without the object files that nothing in the engine refers to (Rust adds hundreds of
//! arithmetic helpers and the engine uses a few), then checks everything the app's linker relies on.
use std::collections::BTreeMap;
use std::path::Path;
use std::{env, fs};

fn word(b: &[u8], at: usize) -> usize {
    u32::from_le_bytes(b[at..at + 4].try_into().unwrap()) as usize
}
fn text(b: &[u8]) -> String {
    String::from_utf8(b.iter().copied().take_while(|c| *c != 0).collect()).unwrap()
}

struct Member<'a> { start: usize, raw: &'a [u8], name: String, data: &'a [u8] }
fn members(archive: &[u8]) -> Vec<Member<'_>> {
    assert!(archive.starts_with(b"!<arch>\n"), "not an archive");
    let (mut at, mut all) = (8, vec![]);
    while at < archive.len() {
        let field = |from: usize, to: usize| std::str::from_utf8(&archive[at + from..at + to]).unwrap().trim();
        let name_length: usize = field(0, 16).strip_prefix("#1/").expect("a long member name").parse().unwrap();
        let end = at + 60 + field(48, 58).parse::<usize>().unwrap();
        let data = at + 60 + name_length;
        // Apple's linker refuses 64-bit objects that do not start at a multiple of 8.
        assert!(at % 8 == 0 && data % 8 == 0 && end % 8 == 0, "unaligned member");
        assert!(field(16, 28) == "0", "a member has a date");
        all.push(Member { start: at, raw: &archive[at..end], name: text(&archive[at + 60..data]), data: &archive[data..end] });
        at = end;
    }
    all
}
/// The archive's own table: which member defines which symbol.
fn index(member: &Member) -> Vec<(String, usize)> {
    assert_eq!(member.name, "__.SYMDEF");
    let (d, size) = (member.data, word(member.data, 0));
    (0..size / 8).map(|i| (text(&d[8 + size + word(d, 4 + i * 8)..]), word(d, 8 + i * 8))).collect()
}

struct Object { platform: usize, oldest: usize, undefined: Vec<String>, debug: bool }
fn object(d: &[u8]) -> Object {
    assert!(word(d, 0) == 0xfeedfacf && word(d, 4) == 0x0100000c && word(d, 12) == 1, "not an arm64 Mach-O object");
    let (mut at, mut o) = (32, Object { platform: 0, oldest: 0, undefined: vec![], debug: false });
    for _ in 0..word(d, 16) {
        match word(d, at) {
            0x19 => o.debug |= (0..word(d, at + 64)).any(|i| text(&d[at + 72 + i * 80 + 16..][..16]) == "__DWARF"),
            0x32 => (o.platform, o.oldest) = (word(d, at + 8), word(d, at + 12)),
            // How objects for older systems say the same: 0x24 is macOS, 0x25 is iPhone.
            c @ (0x24 | 0x25) => (o.platform, o.oldest) = (c - 0x23, word(d, at + 8)),
            0x02 => for i in 0..word(d, at + 12) {
                let symbol = &d[word(d, at + 8) + i * 16..][..16];
                // External, without a section, and not a debugging entry.
                if symbol[4] & 0xef == 1 { o.undefined.push(text(&d[word(d, at + 16) + word(symbol, 0)..])) }
            },
            _ => {}
        }
        at += word(d, at + 4);
    }
    o
}

fn main() {
    let args: Vec<String> = env::args().skip(1).collect();
    let [input, output, header, platform, oldest, private @ ..] = &args[..] else { panic!("missing arguments") };
    let header = fs::read_to_string(header).unwrap();
    let entry_points: Vec<String> = header.lines().filter(|l| !l.starts_with("//")).filter_map(|l| l.split_once('('))
        .map(|(l, _)| format!("_{}", l.rsplit([' ', '*']).next().unwrap().trim_start_matches("_Nullable"))).collect();
    assert!(!entry_points.is_empty(), "the header names no functions");

    let archive = fs::read(input).unwrap();
    let all = members(&archive);
    let symbols = index(&all[0]);
    let mut home = BTreeMap::new();
    for (name, start) in &symbols { home.entry(name.as_str()).or_insert(*start); }
    let mut kept = BTreeMap::new();
    let mut wanted = entry_points.clone();
    for name in &entry_points { assert!(home.contains_key(name.as_str()), "{name} is missing"); }
    let (major, minor) = oldest.split_once('.').unwrap();
    let oldest = major.parse::<usize>().unwrap() << 16 | minor.parse::<usize>().unwrap() << 8;
    while let Some(name) = wanted.pop() {
        let Some(start) = home.get(name.as_str()) else { continue }; // From the system.
        if kept.contains_key(start) { continue }
        let member = all.iter().find(|m| m.start == *start).unwrap();
        let o = object(member.data);
        assert_eq!(o.platform, platform.parse().unwrap(), "{} is for another platform", member.name);
        // Rust's own helpers may support older systems. The engine must name exactly the app's.
        assert!(if member.name.starts_with("silicon_engine") { o.oldest == oldest } else { o.oldest <= oldest }, "{} needs another system", member.name);
        assert!(!o.debug, "{} has debug sections", member.name);
        wanted.extend(o.undefined);
        kept.insert(*start, member);
    }

    let symbols: Vec<_> = symbols.into_iter().filter(|(_, start)| kept.contains_key(start)).collect();
    let mut strings = vec![];
    let table: Vec<_> = symbols.iter().map(|(name, start)| {
        let at = strings.len();
        strings.extend_from_slice(name.as_bytes());
        strings.push(0);
        (at, start)
    }).collect();
    strings.resize((strings.len() + 8 * table.len()).next_multiple_of(8) - 8 * table.len(), 0);
    let size = 12 + 8 + 8 * table.len() + strings.len();
    let size = size + (60 + size).next_multiple_of(8) - (60 + size);
    let mut moved = BTreeMap::new();
    let mut at = 8 + 60 + size;
    for (start, member) in &kept { moved.insert(*start, at); at += member.raw.len(); }
    let mut out = b"!<arch>\n".to_vec();
    out.extend(&all[0].raw[..48]);
    out.extend(format!("{size:<10}`\n__.SYMDEF\0\0\0").bytes());
    let mut number = |n: usize| out.extend(u32::try_from(n).unwrap().to_le_bytes());
    number(8 * table.len());
    for (name, start) in &table { number(*name); number(moved[*start]); }
    number(strings.len());
    out.extend(&strings);
    out.resize(8 + 60 + size, 0);
    for member in kept.values() { out.extend(member.raw); }

    let again = members(&out);
    assert_eq!(again.len(), kept.len() + 1);
    assert_eq!(index(&again[0]).len(), symbols.len());
    for (name, start) in index(&again[0]) { assert!(again.iter().any(|m| m.start == start), "{name} points nowhere"); }
    for path in private { assert!(!out.windows(path.len() + 1).any(|w| w == format!("{path}/").as_bytes()), "contains the path {path}"); }
    fs::write(output, &out).unwrap();
    println!("{}: {} of {} object files, {} bytes", Path::new(input).file_stem().unwrap().display(), kept.len(), all.len() - 1, out.len());
}
