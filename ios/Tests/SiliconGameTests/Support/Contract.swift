import Foundation

/// Checks JSON against the API contract, so the app tests cannot drift from docs/intent/access/openapi.yaml.
enum Contract {
    nonisolated(unsafe) static let document = try! JSONSerialization.jsonObject(with: Data(contentsOf: repository.appendingPathComponent("ios/Tests/SiliconGameTests/Fixtures/openapi.json"))) as! [String: Any]
    nonisolated(unsafe) static let schemas = document["schemas"] as! [String: [String: Any]]
    nonisolated(unsafe) static let operations = document["operations"] as! [[String: Any]]

    static func operation(_ method: String, _ path: String) -> [String: Any]? {
        let parts = path.split(separator: "?")[0].split(separator: "/")
        return operations.first { o in
            let want = (o["path"] as! String).split(separator: "/")
            return o["method"] as! String == method && want.count == parts.count && zip(want, parts).allSatisfy { $0.hasPrefix("{") || $0 == $1 }
        }
    }
    private static func isBoolean(_ n: NSNumber) -> Bool {
        #if canImport(Darwin)
        CFGetTypeID(n) == CFBooleanGetTypeID()
        #else
        String(cString: n.objCType) == "c"
        #endif
    }
    static func problems(_ name: String, _ value: Any) -> [String] { check(["$ref": "/" + name], value, name) }
    private static func check(_ s: [String: Any], _ v: Any, _ at: String) -> [String] {
        if let ref = s["$ref"] as? String { return check(schemas[String(ref.split(separator: "/").last!)]!, v, at) }
        if let any = (s["oneOf"] ?? s["anyOf"]) as? [[String: Any]] {
            let all = any.map { check($0, v, at) }
            return all.contains { $0.isEmpty } ? [] : ["\(at) fits no option: \(all.min { $0.count < $1.count }!)"]
        }
        if let options = s["enum"] as? [NSObject], !options.contains(v as! NSObject) { return ["\(at) is \(v)"] }
        if let const = s["const"] as? NSObject, const != v as! NSObject { return ["\(at) is \(v)"] }
        switch s["type"] as? String {
        case "object":
            guard let o = v as? [String: Any] else { return ["\(at) is not an object"] }
            let fields = s["properties"] as? [String: [String: Any]] ?? [:]
            return (s["required"] as? [String] ?? []).filter { o[$0] == nil }.map { "\(at).\($0) is missing" }
                + o.flatMap { k, x in fields[k].map { check($0, x, "\(at).\(k)") } ?? (s["additionalProperties"] as? Bool == false ? ["\(at).\(k) is not in the contract"] : []) }
        case "array":
            guard let a = v as? [Any] else { return ["\(at) is not a list"] }
            if a.count < s["minItems"] as? Int ?? 0 || a.count > s["maxItems"] as? Int ?? .max { return ["\(at) has \(a.count) items"] }
            return a.enumerated().flatMap { check(s["items"] as! [String: Any], $1, "\(at)[\($0)]") }
        case "string":
            guard let t = v as? String else { return ["\(at) is not text"] }
            if t.count < s["minLength"] as? Int ?? 0 || t.count > s["maxLength"] as? Int ?? .max { return ["\(at) has \(t.count) characters"] }
            if let p = s["pattern"] as? String, t.range(of: p, options: .regularExpression) == nil { return ["\(at) is “\(t)”"] }
            return []
        case "integer":
            guard let n = v as? NSNumber, !isBoolean(n), n.doubleValue == n.doubleValue.rounded() else { return ["\(at) is not a whole number"] }
            return n.intValue < s["minimum"] as? Int ?? .min || n.intValue > s["maximum"] as? Int ?? .max ? ["\(at) is \(n)"] : []
        case "boolean": return (v as? NSNumber).map(isBoolean) == true ? [] : ["\(at) is not true or false"]
        default: return []
        }
    }
}
