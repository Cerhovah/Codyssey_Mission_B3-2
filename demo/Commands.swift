import AppKit
import SwiftUI

enum DemoStep: Int, CaseIterable, Identifiable {
    case clean, diff, preview, key, commit, pr, both, failure, verify, finish
    var id: Int { rawValue }
    var number: String { String(format: "%02d", id + 1) }
    var title: String {
        ["변경 없음", "한 줄 수정과 Git", "전송 전 확인", "API 키 설정", "커밋 메시지",
         "PR 제목과 본문", "옵션 변경과 both", "오류 처리", "출력 형식 검사", "GitHub와 마무리"][id]
    }
    var hint: String {
        switch self {
        case .clean: return "임시 Git 사본을 만듭니다. 변경 사항이 없습니다 · 요청 0회를 확인하세요."
        case .diff: return "main.py에서 --max-lines 기본값을 바꿉니다. M main.py와 −200 / +100을 대조하세요."
        case .preview: return "스테이징한 main.py 한 개와 문맥 줄 수를 확인하세요. --dry-run은 키가 있어도 전송하지 않습니다."
        case .key: return "터미널에서는 아래 명령을 실행하고 키를 입력하세요. 앱에서는 아래 보안 입력 칸을 사용합니다. 연습이라면 다음으로 넘어가세요."
        case .commit: return "Commit Message 아래 제목 한 줄과 핵심 변경 1~2개를 확인하세요. 제목은 50자 권장, 최대 72자입니다."
        case .pr: return "PR Title은 한 줄, 최대 80자입니다. Why · What · How to Test마다 불릿이 있고 마지막에 조건과 기대 결과가 있는지 확인하세요."
        case .both: return "모델, temperature, max-tokens를 바꿉니다. 한 번의 요청으로 요약과 두 초안이 구분선 아래에 표시됩니다."
        case .failure: return "키를 뺀 프로세스에서 오류 원인과 요청 0회를 확인하세요. 인증 실패와 네트워크 단절은 모의 테스트로 재현합니다."
        case .verify: return "터미널에서는 사본의 100줄을 먼저 확인합니다. 원본에서 제목 길이, 불릿, 응답 잘림과 마스킹 검사를 실행하고 OK를 확인하세요."
        case .finish: return "앱은 원본의 현재 브랜치와 마지막 커밋을 읽습니다. 터미널에서는 원본으로 돌아가 키를 지우고 GitHub main의 해시와 비교하세요."
        }
    }
    var generates: Bool { self == .commit || self == .pr || self == .both }
    var args: String {
        switch self {
        case .commit: return "commit --convention team"
        case .pr: return "pr --convention team"
        case .both: return "both -model gpt-5.4-nano -temperature 0.7 -max-tokens 1200 --convention team"
        default: return ""
        }
    }
    private var tests: String {
        switch self {
        case .failure: return "tests.test_cli.RequestTests.test_http_errors tests.test_cli.RequestTests.test_network_errors"
        case .verify: return "tests.test_drafts tests.test_safety tests.test_cli.RequestTests.test_truncated_response_is_not_retried"
        default: return ""
        }
    }

    // 터미널용 복사본은 같은 zsh 세션에서 순서대로 실행한다.
    func commands(live: Bool) -> String {
        let path = ProcessInfo.processInfo.environment["DEMO_PYTHON"] ?? "python3"
        let python = path.contains("/.venv/bin/") ? #""$PROJECT/.venv/bin/python""# : URL(fileURLWithPath: path).lastPathComponent
        if generates {
            let guardFolder = live ? #"[[ "$PWD" == "$SAMPLE" ]] && "# : ""
            return guardFolder + python + (live ? " main.py " : " demo/rehearse.py ") + args
        }
        switch self {
        case .clean: return """
            PROJECT="$PWD"
            SAMPLE=$(mktemp -d) && git clone -q --no-hardlinks . "$SAMPLE" && cd "$SAMPLE"
            git rev-parse --show-toplevel
            \(python) main.py both --dry-run
            """
        case .diff: return """
            [[ "$PWD" == "$SAMPLE" ]] && sed -i '' '/"--max-lines",/s/default=200,/default=100,/' main.py
            git status --short
            git --no-pager diff -- main.py
            """
        case .preview: return """
            [[ "$PWD" == "$SAMPLE" ]] && git add -- main.py
            git --no-pager diff --cached -- main.py
            \(python) main.py both --safe-mode --dry-run
            """
        case .key: return #"read -rs "AI_API_KEY?OpenAI API key: " && export AI_API_KEY"#
        case .failure: return """
            env -u AI_API_KEY \(python) main.py commit
            env -u AI_API_KEY \(python) -m unittest -v \(tests)
            """
        case .verify: return """
            \(python) main.py --help | grep -A1 'max-lines MAX_LINES' | tail -2
            (cd "$PROJECT" && env -u AI_API_KEY \(python) -m unittest -v \(tests))
            """
        case .finish: return """
            unset AI_API_KEY
            cd "$PROJECT"
            git status --short --branch
            git rev-parse HEAD
            git ls-remote origin refs/heads/main
            """
        default: return ""
        }
    }

    // 앱에서는 셸 문자열을 평가하지 않는다. 각 단계에 독립된 Git 사본을 만든다.
    func run(live: Bool = false, key: String = "") throws -> String {
        let env = ProcessInfo.processInfo.environment
        guard let python = env["DEMO_PYTHON"] else { throw LabError("Demo.command로 실행하세요.") }
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let frozen = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        var output = ""
        func invoke(_ program: String, _ args: [String], at folder: URL, api: Bool = false, expected: Int32 = 0) throws {
            let child = Process(), pipe = Pipe()
            child.executableURL = URL(fileURLWithPath: program)
            child.arguments = args
            child.currentDirectoryURL = folder
            var vars = env.filter { !$0.key.hasPrefix("GIT_") && !$0.key.hasPrefix("PYTHON") && $0.key != "AI_API_KEY" }
            vars["GIT_CONFIG_GLOBAL"] = "/dev/null"
            vars["GIT_CONFIG_NOSYSTEM"] = "1"
            if api { vars["AI_API_KEY"] = key }
            child.environment = vars
            child.standardOutput = pipe
            child.standardError = pipe
            child.standardInput = FileHandle.nullDevice
            try child.run()
            let bytes = pipe.fileHandleForReading.readDataToEndOfFile()
            child.waitUntilExit()
            output += String(decoding: bytes, as: UTF8.self)
            if child.terminationStatus != 0 {
                output += "종료 코드 \(child.terminationStatus)\n"
            }
            if child.terminationStatus != expected { throw LabError(output) }
        }
        func git(_ args: String, at folder: URL) throws {
            try invoke("/usr/bin/git", args.components(separatedBy: " "), at: folder)
        }
        func runTests() throws {
            try invoke(python, ["-B", "-m", "unittest", "-v"] + tests.components(separatedBy: " "), at: frozen)
        }
        if self == .finish {
            try git("status --short --branch", at: root)
            try git("rev-parse HEAD", at: root)
            try git("rev-parse refs/remotes/origin/main", at: root)
            return "로컬 기준 · HEAD, 마지막으로 가져온 origin/main 순서\n" + output
        }
        if self == .verify {
            try runTests()
            return output
        }
        if self == .key { return "" }
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: tmp) }
        let initial = try Request(action: "setup", folder: tmp.path).run()
        guard let base = initial.baseline else { throw LabError(initial.error ?? "사본 준비 실패") }
        if self != .clean { try Practice(folder: tmp, baseline: base).edit("100") }
        if self == .diff {
            try git("status --short", at: tmp)
            try git("diff -- main.py", at: tmp)
            return output
        }
        if self == .clean { try git("rev-parse --show-toplevel", at: tmp) }
        else { try git("add -- main.py", at: tmp) }
        if self == .preview { try git("diff --cached -- main.py", at: tmp) }
        let api = generates && live
        if api && key.isEmpty { throw LabError("04에서 API 키를 입력하세요.") }
        let entry = generates && !live ? "demo/rehearse.py" : "main.py"
        let options = generates ? args : self == .failure ? "commit" : self == .clean ? "both --dry-run" : "both --safe-mode --dry-run"
        try invoke(python, ["-B", "-u", frozen.appendingPathComponent(entry).path] + options.components(separatedBy: " "), at: tmp, api: api, expected: self == .failure ? 1 : 0)
        if self == .failure { try runTests() }
        return output
    }
}

struct CommandGuide: View {
    @Environment(\.dismiss) private var dismiss
    @State private var step = DemoStep.clean
    @State private var output = ""
    @State private var showLog = false
    @State private var failed = false
    @State private var running = false
    @State private var live = false
    @State private var key = ProcessInfo.processInfo.environment["AI_API_KEY"] ?? ""
    @State private var copied = ""
    @State private var requests = 0
    private var real: Bool { live && step.generates }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 13) {
                Label("현장 시연", systemImage: "terminal").font(.title2.bold())
                Text("Git 변경에서 PR까지").foregroundStyle(.white.opacity(0.72))
                Spacer()
                Text("이 창의 API 요청 시도 \(requests)회").monospacedDigit()
                Button("닫기") { dismiss() }.keyboardShortcut(.cancelAction).disabled(running)
            }.foregroundStyle(.white).buttonStyle(.plain).padding(.horizontal, 22).frame(height: 58).background(navy)
            HStack(alignment: .top, spacing: 18) {
                sidebar
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(step.title).font(.system(size: 23, weight: .bold))
                        Spacer()
                        Picker("생성 방식", selection: $live) {
                            Text("연습 · 0회").tag(false)
                            Text("실제 API").tag(true)
                        }.labelsHidden().pickerStyle(.segmented).frame(width: 195).disabled(running)
                    }
                    Text(step.hint).font(.system(size: 14)).lineSpacing(3).foregroundStyle(dim)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Label("터미널 명령어 · zsh", systemImage: "chevron.right.square").font(.headline)
                        Spacer()
                        copyButton("명령 복사", step.commands(live: live))
                    }
                    Text(verbatim: step.commands(live: live))
                        .font(.system(size: 13, design: .monospaced)).lineSpacing(4).textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true).padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(blue.opacity(0.065), in: RoundedRectangle(cornerRadius: 9))
                    if step == .key { keyPanel } else { console }
                    controls
                }.padding(18).frame(maxHeight: .infinity, alignment: .top).panel()
            }.padding(18)
        }.frame(width: 1000, height: 620).background(paper).foregroundStyle(ink)
            .interactiveDismissDisabled(running)
            .task(id: step.number + String(live)) {
                showLog = false
                copied = ""
                failed = false
                output = ""
                if step != .key && !real { await execute() }
            }
    }

    private var sidebar: some View {
        VStack(spacing: 4) {
            ForEach(DemoStep.allCases) { item in
                Button { step = item } label: {
                    HStack(spacing: 10) {
                        Text(item.number).font(.system(.body, design: .monospaced).bold())
                            .foregroundStyle(step == item ? .white : blue)
                        Text(item.title).font(.system(size: 14, weight: .semibold))
                        Spacer()
                        if live && item.generates { Image(systemName: "network") }
                    }.padding(.horizontal, 12).frame(height: 39)
                        .foregroundStyle(step == item ? .white : ink)
                        .background(step == item ? blue : Color.clear, in: RoundedRectangle(cornerRadius: 9))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).disabled(running)
            }
            Spacer()
            Text("앱은 단계마다 사본을 준비합니다. 터미널은 프로젝트 루트에서 01부터 같은 zsh 창을 쓰세요.")
                .font(.callout).lineSpacing(3).foregroundStyle(dim).padding(.horizontal, 8)
                .fixedSize(horizontal: false, vertical: true)
        }.frame(width: 198)
    }

    @ViewBuilder private var keyPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("앱에서 실제 API 사용", systemImage: "lock.shield").font(.headline)
            SecureField("AI_API_KEY", text: $key).textFieldStyle(.roundedBorder)
            Text("이 창을 열 때 환경변수를 읽습니다. 직접 입력한 값은 이 창에서만 사용합니다. 05~07에서 실행할 때마다 예제 변경을 OpenAI에 한 번 보냅니다.")
                .foregroundStyle(dim).lineSpacing(3)
            Button("실제 API 선택") { live = true }.buttonStyle(ActionStyle(filled: true))
                .disabled(key.isEmpty || live)
        }.padding(16).panel()
        Spacer()
    }

    private var draft: String? {
        guard step.generates, !failed,
              let start = output.range(of: step == .pr ? "\nPR Title\n" : "\nCommit Message\n"),
              let end = output.range(of: "\nAPI 요청 시도 ", options: .backwards),
              start.upperBound <= end.lowerBound else { return nil }
        return String(output[start.upperBound..<end.lowerBound])
            .replacingOccurrences(of: "\n\n--------------------\n\nPR Body\n", with: "\n\n")
    }

    @ViewBuilder private var console: some View {
        let text = showLog ? output : draft ?? output
        HStack {
            Label(failed ? "실행 오류" : draft == nil ? "앱 실행 결과" : real ? "OpenAI 초안" : "연습용 초안 · 외부 전송 0회", systemImage: "terminal.fill")
                .foregroundStyle(failed ? caution : teal).font(.headline)
            if running { ProgressView().controlSize(.small) }
            Spacer()
            if draft != nil { Toggle("전체 로그", isOn: $showLog).toggleStyle(.checkbox) }
            if !output.isEmpty { copyButton("결과 복사", text) }
        }
        ScrollView {
            Text(verbatim: output.isEmpty ? (running ? "실행 중…" : "실행 버튼을 누르면 결과가 여기에 표시됩니다.") : text)
                .font(.system(size: 14, design: .monospaced)).lineSpacing(4)
                .textSelection(.enabled).foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading).padding(14)
        }.id(step.number + String(showLog)).background(navy, in: RoundedRectangle(cornerRadius: 11))
    }

    private var controls: some View {
        HStack {
            if step != .key {
                Button(real ? "API 실행 · 유료 1회" : "다시 실행") {
                    Task { await execute() }
                }.buttonStyle(ActionStyle(filled: real)).disabled(running || (real && key.isEmpty))
                if real { Text(key.isEmpty ? "04에서 키를 입력하세요" : "사본의 diff 전송").foregroundStyle(caution) }
            }
            Spacer()
            Button("이전") { step = DemoStep(rawValue: step.id - 1) ?? .clean }
                .buttonStyle(ActionStyle()).disabled(running || step == .clean)
            Button(step == .finish ? "처음으로" : "다음 →") {
                step = DemoStep(rawValue: step.id + 1) ?? .clean
            }.buttonStyle(ActionStyle(filled: true)).disabled(running)
        }
    }

    private func copyButton(_ label: String, _ text: String) -> some View {
        Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            copied = label
        } label: {
            Label(copied == label ? "복사됨" : label, systemImage: copied == label ? "checkmark" : "doc.on.doc")
        }.buttonStyle(.plain).foregroundStyle(blue)
    }

    @MainActor private func execute() async {
        guard !running else { return }
        let current = step, api = real
        let secret = api ? key.trimmingCharacters(in: .whitespacesAndNewlines) : ""
        showLog = false
        copied = ""
        running = true
        failed = false
        output = ""
        do {
            output = try await Task.detached { try current.run(live: api, key: secret) }.value
        } catch {
            failed = true
            output = error.localizedDescription
        }
        if api && output.contains("API 요청 시도 1회") { requests += 1 }
        running = false
    }
}
