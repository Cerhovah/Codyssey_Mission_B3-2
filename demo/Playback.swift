import Foundation

// 한 단계의 제목, 설명, 명령을 한 곳에 모아 발표 순서를 바꾸기 쉽게 한다.
struct Step {
    let title: String
    let explanation: String
    let arguments: [String]
    let savedFile: String?
    var command: String { "python " + arguments.joined(separator: " ") }

    init(_ title: String, _ explanation: String, _ arguments: String, file: String? = nil) {
        self.title = title
        self.explanation = explanation
        self.arguments = arguments.split(separator: " ").map(String.init)
        self.savedFile = file
    }

    static let all = [
        Step("분석 범위 확인", "README의 추가 수정은 제외하고, 스테이징한 두 파일만 분석합니다.",
             "-m tests.demo_sample both --dry-run"),
        Step("전송량 제한", "같은 변경에 3줄 제한을 걸면 나머지 4줄은 요약에서 빠집니다.",
             "-m tests.demo_sample pr --dry-run --max-lines 3"),
        Step("기본 커밋", "B2-1의 CSV 오류 수정에 대해 접두사 없는 한국어 제목을 생성했습니다.",
             "main.py commit --convention default --safe-mode", file: "commit-default.txt"),
        Step("팀 커밋", "같은 변경에 팀 규칙을 적용하면 fix: 접두사가 붙습니다.",
             "main.py commit --convention team --safe-mode", file: "commit-team.txt"),
        Step("PR 제목과 본문", "변경 이유와 내용, 검증 방법을 나눠 작성한 실제 PR 초안입니다.",
             "main.py pr --convention team --safe-mode", file: "pr-team.txt"),
        Step("두 초안 한 번에", "예제 저장소에서 모의 응답 한 건으로 커밋과 PR을 함께 출력합니다.",
             "-m tests.demo_sample both --convention team"),
        Step("안전 모드 비교", "가상 이메일과 가짜 토큰을 담은 360줄을 두 모드로 비교합니다.",
             "-m unittest -q tests.test_safety.SafetyTests.test_synthetic_comparison"),
        Step("전체 테스트", "임시 Git 저장소와 모의 HTTPS 연결로 Python 테스트를 실행합니다.",
             "-m unittest discover -q")
    ]

    var source: String {
        if savedFile != nil { return "B2-1 · 저장된 API 결과" }
        if arguments.contains("--dry-run") { return "임시 저장소 · 실제 실행" }
        if arguments.contains("tests.demo_sample") { return "모의 API · 실제 실행" }
        return "자동 테스트 · 실제 실행"
    }

    func run() throws -> String {
        if let name = savedFile {
            let text = try String(contentsOfFile: "docs/drafts/" + name, encoding: .utf8)
            guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw DemoError("저장한 초안이 비어 있습니다. docs/drafts/" + name)
            }
            return text
        }

        let process = Process()
        let pipe = Pipe()
        var env = ProcessInfo.processInfo.environment
        env.removeValue(forKey: "AI_API_KEY")
        // 외부 Git 환경변수가 테스트용 저장소를 다른 위치로 돌리지 않게 한다.
        env = env.filter { !$0.key.hasPrefix("GIT_") }
        env["GIT_CONFIG_NOSYSTEM"] = "1"
        env["GIT_CONFIG_GLOBAL"] = "/dev/null"
        env["PYTHONUNBUFFERED"] = "1"
        env["PYTHONUTF8"] = "1"
        process.environment = env
        process.executableURL = URL(fileURLWithPath: env["DEMO_PYTHON"] ?? ".venv/bin/python")
        process.arguments = arguments
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let output = String(decoding: data, as: UTF8.self)
        guard process.terminationStatus == 0 else {
            throw DemoError(command + "\n" + output)
        }
        return output
    }
}

struct DemoError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

// 시간을 인자로 받아 실제로 기다리지 않고도 일시정지와 경계를 테스트한다.
struct Playback {
    static let duration: TimeInterval = 5
    private(set) var index = 0
    private(set) var remaining = duration
    private(set) var playing = false
    private var lastTick: TimeInterval = 0
    var finished: Bool { remaining == 0 }

    mutating func tick(_ now: TimeInterval) {
        guard playing else { return }
        remaining = max(0, remaining - max(0, now - lastTick))
        lastTick = now
        if finished {
            if index == Step.all.count - 1 {
                playing = false
            } else {
                jump(to: index + 1, now: now)
            }
        }
    }

    mutating func toggle(_ now: TimeInterval) {
        if playing {
            tick(now)
            playing = false
        } else {
            if finished { jump(to: 0, now: now) }
            lastTick = now
            playing = true
        }
    }

    mutating func jump(to step: Int, now: TimeInterval) {
        guard Step.all.indices.contains(step) else { return }
        index = step
        remaining = Self.duration
        lastTick = now
    }
}
