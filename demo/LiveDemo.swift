import Foundation
import Combine

enum Stage: Int, CaseIterable, Identifiable {
    case edit, input, write, compare, review
    var id: Int { rawValue }
    var name: String { ["코드 고치기", "보낼 내용", "AI가 쓴 글", "다시 써 보기", "직접 확인"][id] }
    var question: String {
        ["얼마부터 무료배송으로 바꿀까요?", "AI에게 무엇을 보낼까요?", "AI는 이 변경을 어떻게 설명할까요?",
         "같은 내용을 다르게 쓸 수 있을까요?", "AI가 쓴 대로 배송비가 나올까요?"][id]
    }
    var questions: String {
        ["1-4 · 2-1", "2-2 · 3-3 · 4-2", "1-1 · 1-2 · 1-5 · 1-7 · 3-4",
         "1-6 · 2-3 · 3-1 · 3-2", "1-3 · 1-4 · 2-4 · 4-1 · 4-3"][id]
    }
}

struct Reply: Decodable {
    var before: Int?
    var current: Int?
    var diff: String?
    var safe: [String]?
    var content: String?
    var prompt: String?
    var summary: String?
    var commit: String?
    var title: String?
    var body: String?
    var log: String?
    var error: String?
    var checks: [String]?
    var missing: String?
    var probe: String?
    var attempts: Int?
    var changed: Bool { !(diff ?? "").isEmpty }
    var pr: String { [title, body].compactMap { $0 }.joined(separator: "\n\n") }
    var changes: [String] {
        (diff ?? "").components(separatedBy: "\n").filter {
            $0.hasPrefix("-무료배송") || $0.hasPrefix("+무료배송")
        }
    }
}

struct Settings: Equatable {
    var temperature = 0.2
    var tokens = 800
    var label: String { String(format: "온도 %.1f   ·   최대 %d토큰", temperature, tokens) }
}

struct Request: Encodable {
    let action: String
    let before: Int?
    let current: Int?
    let amount: Int?
    let content: String?
    let key: String
    let temperature: Double
    let tokens: Int

    func send(in folder: URL) throws -> Reply {
        let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
        guard let python = ProcessInfo.processInfo.environment["DEMO_PYTHON"] else {
            return Reply(error: "Demo.command로 열어 주세요.")
        }
        let bridge = Bridge(root: root, python: URL(fileURLWithPath: python))
        let bytes = try bridge.run(JSONEncoder().encode(self), in: folder, mode: .guided)
        return try JSONDecoder().decode(Reply.self, from: bytes)
    }
}

@MainActor
final class Lesson: ObservableObject {
    let folder: URL
    @Published var stage = Stage.edit
    @Published var price = ""
    @Published var key = ProcessInfo.processInfo.environment["AI_API_KEY"] ?? "" {
        didSet { if stage == .write || stage == .compare { issue = "" } }
    }
    @Published var temperature = 0.9
    @Published var tokens = "250"
    @Published var changeLength = false
    @Published private(set) var sample = Reply()
    @Published private(set) var approved = false
    @Published private(set) var commit = ""
    @Published private(set) var original: Reply?
    @Published private(set) var wording: Reply?
    @Published private(set) var length: Reply?
    @Published private(set) var wordingUsed: Settings?
    @Published private(set) var lengthUsed: Settings?
    @Published private(set) var review: Reply?
    @Published private(set) var busy = ""
    @Published private(set) var issue = ""
    @Published private(set) var log = ""
    @Published private(set) var attempts = 0
    @Published private(set) var lastFailure = ""
    @Published private(set) var cleanSeen = false

    init(folder: URL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)) {
        self.folder = folder
    }
    var ready: Bool { busy.isEmpty }
    var changed: Bool { sample.changed && Int(price) == sample.current }
    var result: Reply? { changeLength ? length : wording }
    var used: Settings? { changeLength ? lengthUsed : wordingUsed }
    var options: Settings {
        changeLength ? Settings(tokens: Int(tokens) ?? 0) : Settings(temperature: temperature)
    }
    var valid: Bool { (1...128000).contains(options.tokens) && options != Settings() }
    var difference: String {
        guard let original, let result, result.title != nil else { return "" }
        if original.pr == result.pr { return "두 글이 같아요" }
        let n = result.pr.count - original.pr.count
        if n == 0 { return "길이는 같고 표현이 달라요" }
        return n > 0 ? "처음보다 \(n)자 길어요" : "처음보다 \(-n)자 짧아요"
    }
    var needsKey: Bool { key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    func accessible(_ page: Stage) -> Bool {
        switch page {
        case .edit: return true
        case .input: return changed
        case .write: return changed && approved
        case .compare: return changed && original != nil
        case .review: return changed && approved
        }
    }

    func go(_ page: Stage) {
        guard ready, accessible(page) else { return }
        stage = page
        issue = ""
    }

    private func call(_ action: String, settings: Settings = Settings(), amount: Int? = nil) async -> Reply {
        let request = Request(action: action, before: sample.before, current: sample.current,
                              amount: amount, content: sample.content, key: action == "probe" ? "" : key,
                              temperature: settings.temperature, tokens: settings.tokens)
        let repo = folder
        let response: Reply
        do {
            response = try await Task.detached { try request.send(in: repo) }.value
        } catch {
            response = Reply(error: "Python 실행을 마치지 못했어요. Demo.command를 다시 열어 주세요.")
        }
        attempts += response.attempts ?? 0
        if let report = response.log, !report.isEmpty {
            log += report + "\n"
            #if !CHECK
            print(report)
            fflush(stdout)
            #endif
        }
        if let problem = response.error {
            issue = problem
            if (response.attempts ?? 0) > 0 { lastFailure = problem }
        }
        return response
    }

    func load(save: Bool = false, restore: Bool = false) async {
        guard ready else { return }
        busy = "Git에서 변경을 찾는 중"
        issue = ""
        defer { busy = "" }
        let amount = restore ? sample.before : Int(price)
        let next = await call(save ? "save" : "open", amount: amount)
        guard let value = next.current else { return }
        sample = next
        if !next.changed { cleanSeen = true }
        price = String(value)
        stage = .edit
        approved = false
        commit = ""
        original = nil
        wording = nil
        length = nil
        wordingUsed = nil
        lengthUsed = nil
        review = nil
        lastFailure = ""
        temperature = 0.9
        tokens = "250"
        changeLength = false
    }

    func protect() async {
        guard ready, changed else { return }
        busy = "개인정보를 가리는 중"
        issue = ""
        defer { busy = "" }
        let next = await call("preview")
        guard next.changed, next.content == sample.content else {
            if issue.isEmpty { issue = "파일이 달라졌어요. 다시 읽어 주세요." }
            return
        }
        sample = next
        approved = true
    }

    func write() async {
        guard ready, approved, changed, original == nil else { return }
        defer { busy = "" }
        issue = ""
        if commit.isEmpty {
            busy = "AI가 커밋 메시지를 쓰고 있어요"
            let first = await call("commit")
            guard let message = first.commit else { return }
            commit = message
        }
        busy = "AI가 PR 설명을 쓰고 있어요"
        let second = await call("pr")
        if second.title != nil { original = second }
    }

    func compare() async {
        guard ready, changed, original != nil, valid else { return }
        let setting = options
        issue = ""
        busy = "같은 변경으로 PR을 다시 쓰고 있어요"
        defer { busy = "" }
        let next = await call("pr", settings: setting)
        if changeLength {
            length = next
            lengthUsed = setting
        } else {
            wording = next
            wordingUsed = setting
        }
    }

    func testConnection() async {
        guard ready else { return }
        busy = "인증 오류 확인 중"
        defer { busy = "" }
        let response = await call("probe")
        lastFailure = response.probe ?? response.error ?? ""
    }

    func check() async {
        guard ready, changed else { return }
        busy = "실제 배송비를 계산하는 중"
        issue = ""
        defer { busy = "" }
        let next = await call("review")
        if next.checks != nil { review = next }
    }
}
