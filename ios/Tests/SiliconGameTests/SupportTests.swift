import Foundation
import Testing
@testable import SiliconGame

/// These check the test tools themselves, so they pass before the app exists.
@Suite struct TestTools {
    @Test(arguments: corpus.filter { $0.input.range(of: "[0-9]{16}", options: .regularExpression) == nil } + machineCorpus)
    func testEngineMatchesTheSharedCorpus(_ c: CorpusCase) throws {
        let out = try c.call == "quote" ? TestEngine().quote(Data(c.input.utf8)) : TestEngine().evaluate(Data(c.input.utf8))
        // It counts every second, so it cannot know how many income intervals the real engine needs.
        let plain = { (s: String) in s.replacingOccurrences(of: #""incomeIntervals":\d+"#, with: #""incomeIntervals":0"#, options: .regularExpression) }
        #expect(plain(String(decoding: out, as: UTF8.self)) == plain(c.output))
    }
    @Test func fakeCloudFollowsTheContract() async throws {
        let cloud = FakeCloud(clock: TestClock())
        func call(_ method: String, _ path: String, _ body: JSON? = nil, token: String? = nil) async throws -> (Int, JSON) {
            var h = ["Idempotency-Key": UUID().uuidString]; if let token { h["Authorization"] = "Bearer \(token)" }
            let r = try await cloud.send(.init(method: method, path: path, headers: h, body: body.map { try! JSONSerialization.data(withJSONObject: $0) }))
            let v = try JSONSerialization.jsonObject(with: r.body), name = (Contract.operation(method, path)!["responses"] as! JSON)[String(r.status)] as! String
            #expect(Contract.problems(name, v) == [], "\(method) \(path)")
            return (r.status, v as! JSON)
        }
        _ = try await call("GET", "/v1/bootstrap?build=1"); _ = try await call("GET", "/v1/catalogs/foundation.1")
        let s = try await call("POST", "/v1/guests", ["deviceName": "Phone", "registrationSecret": String(repeating: "a", count: 64), "catalogId": "foundation.1"]).1
        let token = s["accessToken"] as! String, id = s["profileId"] as! String
        let first = try await call("GET", "/v1/sync", token: token).1["head"] as! JSON
        func chunk(_ upload: String, _ base: JSON, _ n: Int, _ e: TestEngine.Event) -> JSON {
            var v = json(e) as! JSON; v["sequence"] = n
            return ["uploadId": upload, "base": base["position"]!, "catalogId": "foundation.1", "chunkIndex": 0, "final": true, "appTransaction": "x", "startedAt": iso(TestClock.start), "deviceVerificationId": UUID().uuidString.lowercased(), "events": [v]]
        }
        let done = try await call("POST", "/v1/replays", chunk("u1", first, 1, event(5, "buy", item: "core", quoted: "40")), token: token).1
        #expect(done["status"] as? String == "committed")
        #expect(cloud.saves[id]!.state.cores == 2)
        let base = done["head"] as! JSON
        cloud.playElsewhere(id, [event(5, "buy", item: "memory", quoted: "30")])
        #expect(try await call("POST", "/v1/replays", chunk("u2", base, 2, event(1, "overclock")), token: token).1["status"] as? String == "review")
        _ = try await call("GET", "/v1/conflicts/conflict-\(id)", token: token)
        _ = try await call("POST", "/v1/conflicts/conflict-\(id)/resolve", ["comparisonId": "comparison-1", "expected": cloud.saves[id]!.position, "choice": "cloud"], token: token)
        _ = try await call("GET", "/v1/recovery", token: token); _ = try await call("GET", "/v1/archives", token: token)
        #expect(try await call("GET", "/v1/sync", token: "wrong").0 == 401)
        #expect(cloud.wrong == [])
    }
    @Test func timeOnlyMovesWhenATestMovesIt() async throws {
        let c = TestClock()
        async let slept: Void = c.sleep(seconds: 5)
        try await until { c.sleeps == 1 }
        while c.continuous < 5 { try await Task.sleep(for: .milliseconds(5)); c.advance(1) }
        try await slept
        c.moveWall(60); c.reboot(after: 10)
        #expect(c.continuous == 0)
        #expect(c.wall.timeIntervalSince(c.truth) == 60)
    }
}
