import Foundation
import Combine

struct PatchFile: Codable, Equatable {
    let path: String
    let status: String
    let diff: [String]
}

struct Snapshot: Codable, Equatable {
    let files: [PatchFile]
    let partial: Bool
    let why: String
    var lines: [String] { files.flatMap(\.diff) }
    var additions: Int { lines.filter { $0.hasPrefix("+") }.count }
    var deletions: Int { lines.filter { $0.hasPrefix("-") }.count }
    var masks: Int { lines.joined().components(separatedBy: "[가림]").count - 1 }
    var newLimit: Int? {
        guard let file = files.first(where: { $0.path == "main.py" }),
              let line = file.diff.first(where: { $0.hasPrefix("+") && $0.contains("\"--max-lines\",") }),
              let part = line.components(separatedBy: "default=").dropFirst().first else { return nil }
        return Int(part.prefix(while: { $0.isNumber }))
    }
}

struct Options: Equatable {
    var temperature = 0.2
    var tokens = "800"
    var limit: Int? {
        guard let n = Int(tokens), (1...128000).contains(n) else { return nil }
        return n
    }
    var label: String { String(format: "T %.1f   ·   %@ tokens", temperature, tokens) }
}

struct Reply: Decodable {
    var baseline: String?
    var log: String?
    var staged: Bool?
    var data: Snapshot?
    var attempted: Bool?
    var error: String?
    var summary: String?
    var commit: String?
    var title: String?
    var pr: String?
    var used: Int?
}

struct Request: Encodable {
    let action: String
    var folder: String?
    var data: Snapshot?
    var why: String?
    var key = ""
    var live = false
    var temperature: Double?
    var tokens: Int?

    func run() throws -> Reply {
        guard let python = ProcessInfo.processInfo.environment["DEMO_PYTHON"] else {
            throw LabError("Demo.command로 실행하세요.")
        }
        let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
        let bridge = Bridge(root: root, python: URL(fileURLWithPath: python))
        let repo = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let result = try bridge.run(JSONEncoder().encode(self), in: repo, mode: .guided)
        guard let reply = try? JSONDecoder().decode(Reply.self, from: result)
        else { throw LabError("Python 실행 실패 · 터미널에서 ./Demo.command --check 를 실행하세요.") }
        return reply
    }

    func execute() async -> Reply {
        do { return try await Task.detached { try run() }.value }
        catch { return Reply(error: error.localizedDescription) }
    }
}

struct LabError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

struct ResultCard {
    let settings: Options
    let response: Reply
    let live: Bool
    let seconds: Double
}

struct Practice {
    let folder: URL
    let baseline: String
    var file: URL { folder.appendingPathComponent("main.py") }
    static let original = #""--max-lines", type=int, default=200,"#
    var line: Int {
        baseline.components(separatedBy: Self.original)[0].components(separatedBy: "\n").count
    }

    static func make() async throws -> Practice {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("gitgen-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        let reply = await Request(action: "setup", folder: url.path).execute()
        guard let base = reply.baseline else {
            try? FileManager.default.removeItem(at: url)
            throw LabError(reply.error ?? "실습 준비 실패")
        }
        return Practice(folder: url, baseline: base)
    }

    func edit(_ number: String) throws {
        guard let value = Int(number), (1...9999).contains(value),
              baseline.contains(Self.original) else { throw LabError("1~9999 사이의 숫자를 입력하세요.") }
        if value != 200, try String(contentsOf: file, encoding: .utf8) != baseline {
            throw LabError("외부 수정이 있습니다. 내용을 확인한 뒤 사본 복원을 선택하세요.")
        }
        let updated = baseline.replacingOccurrences(of: Self.original,
            with: Self.original.replacingOccurrences(of: "200", with: String(value)))
        try updated.write(to: file, atomically: true, encoding: .utf8)
    }
}

@MainActor
final class Lab: ObservableObject {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    @Published private(set) var practice: Practice?
    @Published private(set) var workspace = false
    @Published private(set) var snapshot: Snapshot?
    @Published private(set) var log = ""
    @Published private(set) var staged = false
    @Published private(set) var live = false
    @Published private(set) var automatic = false
    @Published private(set) var busy = false
    @Published private(set) var attempts = 0
    @Published private(set) var verified = false
    @Published private(set) var a: ResultCard?
    @Published private(set) var b: ResultCard?
    @Published private(set) var waiting = false
    @Published var settings = Options()
    @Published var compare = false
    @Published var problem = ""
    private(set) var key = ""
    @Published var presenting = false
    @Published var tourIndex = 0
    @Published var tourResults: [DemoStep: TourResult] = [:]
    @Published var maskedReason = ""
    @Published var tourRunning = false
    @Published var tourPractice: Practice?

    init() {
        let env = ProcessInfo.processInfo.environment
        key = (env["AI_API_KEY"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        live = !key.isEmpty
    }

    func recordTourRequest(success: Bool) {
        attempts += 1
        verified = success
    }

    func showTour() {
        presenting = true
        waiting = false
        deadline = nil
    }
    private var revision = 0
    private var deadline: Date?
    private var scanning = false
    var folder: URL? { workspace ? root : practice?.folder }
    var scope: String {
        if staged { return "스테이징" }
        return snapshot == nil ? "대기 중" : "작업 폴더"
    }
    var canRun: Bool { snapshot != nil && !busy && settings.limit != nil }
    var last: ResultCard? { b ?? a }

    func setup() async {
        guard practice == nil else { return }
        do {
            practice = try await Practice.make()
        } catch { problem = error.localizedDescription }
    }

    func cleanup() {
        if let url = practice?.folder { try? FileManager.default.removeItem(at: url) }
        if let url = tourPractice?.folder { try? FileManager.default.removeItem(at: url) }
        tourPractice = nil
        tourResults.removeAll()
        practice = nil
        key = ""
    }

    func switchFolder(_ real: Bool) {
        workspace = real
        // 실제 작업 폴더는 첫 전송 전에 항상 사용자가 미리보도록 한다.
        automatic = false
        invalidate()
    }

    func configure(key: String = "", automatic: Bool = false) {
        verified = false
        self.key = key.trimmingCharacters(in: .whitespacesAndNewlines)
        live = !self.key.isEmpty
        self.automatic = live && automatic
        invalidate()
    }

    func invalidate() {
        revision += 1
        snapshot = nil
        a = nil
        b = nil
        compare = false
        log = ""
        staged = false
        problem = ""
        waiting = false
        deadline = nil
    }

    func edit(_ value: String) {
        guard !workspace, let practice else { return }
        do {
            try practice.edit(value)
            invalidate()
        } catch { problem = error.localizedDescription }
    }

    func scan() async {
        guard !scanning, let folder else { return }
        scanning = true
        defer { scanning = false }
        let ticket = revision
        let reply = await Request(action: "preview", folder: folder.path, key: key).execute()
        guard ticket == revision else { return }
        if reply.log != log || reply.data != snapshot || reply.error != nil {
            if snapshot != reply.data || reply.error != nil {
                invalidate()
                snapshot = reply.data
                if automatic && live && !presenting && snapshot != nil {
                    waiting = true
                    deadline = Date().addingTimeInterval(1.4)
                }
            }
            log = reply.log ?? ""
            staged = reply.staged ?? false
            problem = reply.error ?? ""
        }
        if let deadline, Date() >= deadline, canRun {
            Task {
                if !self.presenting && self.waiting && self.revision == ticket { await self.generate() }
            }
        }
    }

    func generate() async {
        guard let snapshot, canRun, !presenting else { return }
        guard live else {
            problem = "오른쪽 위에서 API 키를 입력하세요."
            return
        }
        busy = true
        waiting = false
        deadline = nil
        let ticket = revision, options = settings, started = Date()
        let request = Request(action: "generate", data: snapshot, key: key, live: live,
                              temperature: options.temperature, tokens: options.limit)
        let response = await request.execute()
        busy = false
        if response.attempted == true { attempts += 1 }
        if let log = response.log { print(log); fflush(stdout) }
        if request.live && request.key == key {
            verified = response.commit != nil
        }
        // 전송 중 바뀐 diff, 키, 저장소의 이전 결과는 새 화면에 표시하지 않는다.
        guard revision == ticket else { return }
        let result = ResultCard(settings: options, response: response, live: live,
                                seconds: Date().timeIntervalSince(started))
        if a?.response.commit == nil {
            a = result
        } else {
            b = result
            compare = true
        }
    }

    func useB() {
        guard let b, b.response.commit != nil else { return }
        a = b
        self.b = nil
        settings = b.settings
    }
}
