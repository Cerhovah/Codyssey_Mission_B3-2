import Foundation

@main
struct DemoTests {
    static func main() throws {
        let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
        let python = URL(fileURLWithPath: ProcessInfo.processInfo.environment["DEMO_PYTHON"]!)
        let bridge = Bridge(root: root, python: python)
        for file in ["Live.html", "live.js", "live.css"] {
            let bytes = try Data(contentsOf: root.appendingPathComponent("demo/" + file))
            precondition(!bytes.isEmpty)
        }
        func call(_ args: [String: Any]) throws -> [String: Any] {
            let data = try JSONSerialization.data(withJSONObject: args)
            let reply = try bridge.run(data, in: root)
            return try JSONSerialization.jsonObject(with: reply) as! [String: Any]
        }
        let initial = try call(["action": "init"])
        let original = initial["example"] as! String
        var args: [String: Any] = ["action":"preview", "source":"lab", "command":"both",
                                   "convention":"team", "code":original]
        let clean = try call(args)
        precondition(clean["changed"] as? Int == 0)
        args["code"] = original.replacingOccurrences(of: "timeout=30", with: "timeout=60")
        let edited = try call(args)
        let files = edited["files"] as! [[String:Any]]
        precondition(files.count == 1 && files[0]["path"] as? String == "api.py")
        let diff = files[0]["diff"] as! [String]
        precondition(diff.contains { $0.hasPrefix("+") && $0.contains("timeout=60") })
        args["action"] = "generate"
        args["fingerprint"] = edited["fingerprint"]
        args["configs"] = [["temperature":0.2, "tokens":800], ["temperature":0.9, "tokens":800]]
        let missing = try call(args)
        precondition((missing["error"] as? String)?.contains("AI_API_KEY") == true)
        args["code"] = original
        let stale = try call(args)
        precondition((stale["error"] as? String)?.contains("입력이 바뀌") == true)
        print("PASS  Swift → Python → Git · 변경 감지 · 키 누락 · 오래된 입력 차단 · API 0회")
    }
}
