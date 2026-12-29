import AppKit
import SwiftUI

enum DemoStep: Int, CaseIterable, Identifiable {
    case clean, edit, status, diff, missing, commit, pr, temperature, tokens, rules, review
    var id: Int { rawValue }
    var number: String { String(format: "%02d", id + 1) }
    var compares: Bool { self == .temperature || self == .tokens }
    var paid: Bool { self == .commit || self == .pr || compares }

    var info: (name: String, questions: String, hint: String, source: String) {
        switch self {
        case .clean: return ("변경 없음", "1-4", "코드를 고치기 전에는 AI를 부르지 않아요.", "main.py  →  if not changes")
        case .edit: return ("한 줄 자동 수정", "2-1", "AI가 읽을 코드의 최대 줄 수를 200줄에서 100줄로 바꿉니다.", "main.py  →  --max-lines")
        case .status: return ("바뀐 파일", "2-1", "M은 수정했다는 뜻입니다. main.py 하나가 보이면 됩니다.", "changes.py  →  def read_status")
        case .diff: return ("보낼 내용 확인", "2-2 · 3-3 · 4-2", "코드와 작성 규칙을 함께 보냅니다. 예시 이메일과 키가 가려지는지 확인하세요.", "safety.py  →  def clean_files     api.py  →  def encode_request")
        case .missing: return ("키 없이 실행", "1-3 · 2-4", "이번 실행에서만 키를 뺍니다. 오류가 나고 요청은 0회여야 합니다.", "main.py  →  def require_key     api.py  →  def send")
        case .commit: return ("커밋 메시지", "1-1", "한 줄 제목과 본문이 실제로 바꾼 200줄 → 100줄을 설명하는지 봅니다.", "drafts.py  →  Commit Message")
        case .pr: return ("PR 제목과 본문", "1-2 · 1-5", "Why는 이유, What은 바뀐 내용, How to Test는 확인 방법입니다. 각 항목에 불릿이 하나 이상 있어야 합니다.", "drafts.py  →  def render, def bullets")
        case .temperature: return ("표현 바꾸기", "1-6 · 2-3 · 3-1", "온도만 0.2에서 0.9로 올립니다. 어떤 단어가 바뀌었나요? 같은 표현이 나올 수도 있어요.", "main.py  →  --temperature     api.py  →  args.temperature")
        case .tokens: return ("분량 바꾸기", "1-6 · 2-3 · 3-2", "온도는 0.2로 되돌리고 출력 한도만 800에서 250으로 줄입니다. 글이 짧아지거나 중간에 잘릴 수 있어요.", "main.py  →  --max-tokens     api.py  →  max_completion_tokens")
        case .rules: return ("제목과 형식 검사", "1-7 · 3-4", "커밋 제목은 50자 권장·최대 72자, PR 제목은 최대 80자입니다. Python이 길이와 불릿을 확인합니다.", "drafts.py  →  def title, def bullets     tests/test_drafts.py")
        case .review: return ("직접 확인", "4-1 · 4-3", "도움말의 100줄과 AI의 설명이 맞나요? 변경 이유는 사람이 확인하세요. 팀이라면 보내기 전 파일을 함께 확인해요.", "main.py  →  --max-lines     api.py  →  지어내지 마라")
        }
    }

    var args: [String] {
        switch self {
        case .clean, .missing, .commit: return ["main.py", "commit"]
        case .edit: return ["diff", "-U0", "--", "main.py"]
        case .status: return ["status", "--short"]
        case .diff: return ["main.py", "both", "--dry-run", "--why", "demo@example.invalid API_KEY=EXAMPLE"]
        case .pr: return ["main.py", "pr", "--temperature", "0.2", "--max-tokens", "800"]
        case .temperature: return ["main.py", "pr", "--temperature", "0.9", "--max-tokens", "800"]
        case .tokens: return ["main.py", "pr", "--temperature", "0.2", "--max-tokens", "250"]
        case .rules: return ["-m", "unittest", "tests.test_drafts", "-v"]
        case .review: return ["main.py", "--help"]
        }
    }

    var isGit: Bool { self == .edit || self == .status }
    func command(checkErrors: Bool = false) -> String {
        let python = ProcessInfo.processInfo.environment["DEMO_PYTHON"] ?? "python3"
        let program = isGit ? "git" : URL(fileURLWithPath: python).lastPathComponent
        let prefix = self == .missing && !checkErrors ? "env -u AI_API_KEY " : ""
        let suffix = self == .review ? " | grep -A1 'max-lines MAX_LINES' | tail -2" : ""
        let input = arguments(checkErrors).map { $0.contains(" ") ? "'\($0)'" : $0 }.joined(separator: " ")
        return prefix + program + " " + input + suffix
    }

    private func arguments(_ errors: Bool) -> [String] {
        if errors && self == .missing {
            return ["-m", "unittest", "tests.test_cli.RequestTests", "-k", "errors", "-v"]
        }
        return args
    }

    // 실행 인자는 위의 고정 목록에서만 가져온다. 키는 실제 생성 프로세스에만 전달한다.
    func run(in sample: Practice, key: String = "", checkErrors: Bool = false) throws -> TourResult {
        guard let python = ProcessInfo.processInfo.environment["DEMO_PYTHON"] else {
            throw LabError("Demo.command로 열어 주세요.")
        }
        let frozen = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
        let child = Process(), pipe = Pipe()
        var env = ProcessInfo.processInfo.environment.filter {
            !$0.key.hasPrefix("GIT_") && !$0.key.hasPrefix("PYTHON") && $0.key != "AI_API_KEY"
        }
        env["GIT_CONFIG_GLOBAL"] = "/dev/null"
        env["GIT_CONFIG_NOSYSTEM"] = "1"
        if paid { env["AI_API_KEY"] = key }
        child.environment = env
        child.currentDirectoryURL = self == .rules || checkErrors ? frozen : sample.folder
        child.executableURL = URL(fileURLWithPath: isGit ? "/usr/bin/git" : python)
        var arguments = arguments(checkErrors)
        if paid { arguments[0] = frozen.appendingPathComponent("main.py").path }
        child.arguments = isGit ? arguments : ["-B", "-u"] + arguments
        child.standardInput = FileHandle.nullDevice
        child.standardOutput = pipe
        child.standardError = pipe
        try child.run()
        let bytes = pipe.fileHandleForReading.readDataToEndOfFile()
        child.waitUntilExit()
        var text = String(decoding: bytes, as: UTF8.self).trimmingCharacters(in: .newlines)
        if self == .review, let index = text.range(of: "--max-lines MAX_LINES", options: .backwards) {
            text = text[index.lowerBound...].components(separatedBy: "\n").prefix(2).joined(separator: "\n")
        }
        let expected = self == .missing && child.terminationStatus == 1 && text.contains("AI_API_KEY")
        let success = self == .missing && !checkErrors ? expected : child.terminationStatus == 0
        let result = TourResult(text: text, success: success)
        print("$ \(command(checkErrors: checkErrors))\n\(text)\n")
        fflush(stdout)
        return result
    }
}

struct TourResult {
    let text: String
    let success: Bool
    var attempted: Bool { text.hasSuffix("API 요청 시도 1회") }
    var draft: String? {
        guard success, let first = text.range(of: "\n--------------------\n\n"),
              let last = text.range(of: "\nAPI 요청 시도 ", options: .backwards),
              first.upperBound < last.lowerBound else { return nil }
        return String(text[first.upperBound..<last.lowerBound])
            .replacingOccurrences(of: "Commit Message\n", with: "")
            .replacingOccurrences(of: "PR Title\n", with: "")
            .replacingOccurrences(of: "\n\n--------------------\n\nPR Body\n", with: "\n\n")
    }
}

extension Lab {
    func tourStep(_ step: DemoStep) async {
        guard !tourRunning else { return }
        tourRunning = true
        defer { tourRunning = false }
        do {
            if tourPractice == nil {
                let sample = try await Practice.make()
                tourPractice = sample
                let initial = try await Task.detached { try DemoStep.clean.run(in: sample) }.value
                tourResults[.clean] = initial
            }
            guard let sample = tourPractice, step != .clean else { return }
            let original = try String(contentsOf: sample.file, encoding: .utf8)
            if original == sample.baseline { try sample.edit("100") }
            let expected = sample.baseline.replacingOccurrences(of: Practice.original,
                with: Practice.original.replacingOccurrences(of: "200", with: "100"))
            guard try String(contentsOf: sample.file, encoding: .utf8) == expected else {
                throw LabError("실습 사본이 달라졌습니다. 앱을 다시 열어 주세요.")
            }
            if step.compares && tourResults[.pr]?.draft == nil {
                throw LabError("먼저 07에서 기준 PR을 생성해 주세요.")
            }
            if step == .diff {
                let preview = await Request(action: "preview", folder: sample.folder.path, why: step.args.last).execute()
                maskedReason = preview.data?.why ?? ""
            }
            let secret = step.paid ? key : ""
            let result = try await Task.detached {
                if step.paid {
                    let status = try DemoStep.status.run(in: sample)
                    guard status.success, status.text == " M main.py" else {
                        throw LabError("다른 변경이 있어 전송을 멈췄습니다. 실습 사본을 확인하세요.")
                    }
                }
                return try step.run(in: sample, key: secret)
            }.value
            if result.attempted { recordTourRequest(success: result.success) }
            if step == .pr {
                tourResults[.temperature] = nil
                tourResults[.tokens] = nil
            }
            tourResults[step] = result
        } catch {
            tourResults[step] = TourResult(text: error.localizedDescription, success: false)
        }
    }
}

struct CommandGuide: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var lab: Lab
    @State private var errors: TourResult?
    @State private var showLog = false
    @State private var copied = ""
    @State private var connection = false
    private var step: DemoStep { DemoStep(rawValue: lab.tourIndex) ?? .clean }
    private var checkErrors: Bool { step == .missing && errors != nil }
    private var command: String { step.command(checkErrors: checkErrors) }
    private var result: TourResult? { checkErrors ? errors : lab.tourResults[step] }
    private var running: Bool { lab.tourRunning }
    private var needsBase: Bool { step.compares && lab.tourResults[.pr]?.draft == nil }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Label("시연 목록", systemImage: "terminal").font(.title2.bold())
                Text("main.py   ·   200줄 → 100줄").foregroundStyle(.white.opacity(0.75))
                Spacer()
                Text("API \(lab.attempts)회").monospacedDigit()
                Button(lab.live ? "키 설정" : "API 키 입력") { connection = true }
                Button("닫기") { dismiss() }.keyboardShortcut(.cancelAction)
            }.foregroundStyle(.white).buttonStyle(.plain).padding(.horizontal, 22).frame(height: 58)
                .background(navy).disabled(running)
            HStack(alignment: .top, spacing: 16) {
                sidebar
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(step.info.name).font(.system(size: 23, weight: .bold))
                        Spacer()
                        Text("평가 " + step.info.questions).tagStyle(blue)
                    }
                    Text(checkErrors ? "모의 인증 실패와 네트워크 오류를 검사합니다. 두 테스트가 모두 ok이면 원인을 구분해 알려 준 겁니다." : step.info.hint).font(.system(size: 15)).foregroundStyle(dim)
                        .lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Label("터미널 명령어", systemImage: "chevron.right.square").font(.headline)
                        Spacer()
                        copyButton("명령 복사", command)
                    }
                    Text(verbatim: command).textSelection(.enabled)
                        .font(.system(size: 14, design: .monospaced)).lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true).padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(blue.opacity(0.065), in: RoundedRectangle(cornerRadius: 9))
                    console
                    Label(step.info.source, systemImage: "magnifyingglass")
                        .font(.system(size: 13, design: .monospaced)).foregroundStyle(dim).textSelection(.enabled)
                    controls
                }.padding(18).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top).panel()
            }.padding(18)
        }.frame(width: 1000, height: 620).background(paper).foregroundStyle(ink)
            .interactiveDismissDisabled(running)
            .sheet(isPresented: $connection) { ConnectionSheet(lab: lab) }
            .task(id: step) {
                showLog = false
                copied = ""
                errors = nil
                if result == nil && !step.paid { await lab.tourStep(step) }
            }
    }

    private var sidebar: some View {
        VStack(spacing: 3) {
            ForEach(DemoStep.allCases) { item in
                Button { lab.tourIndex = item.id } label: {
                    HStack(spacing: 9) {
                        Text(item.number).font(.system(.body, design: .monospaced).bold())
                            .foregroundStyle(step == item ? .white : blue)
                        Text(item.info.name).font(.system(size: 14, weight: .semibold))
                        Spacer()
                        if lab.tourResults[item]?.success == true { Image(systemName: "checkmark") }
                    }.padding(.horizontal, 10).frame(height: 37)
                        .foregroundStyle(step == item ? .white : ink)
                        .background(step == item ? blue : Color.clear, in: RoundedRectangle(cornerRadius: 9))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).disabled(running)
            }
            Spacer()
            Text("실습용 Git 사본에서 실행해요.\n원본은 바뀌지 않아요.")
                .font(.callout).lineSpacing(3).foregroundStyle(dim)
            if let folder = lab.tourPractice?.folder {
                copyButton("폴더 이동 명령 복사", "cd '" + folder.path.replacingOccurrences(of: "'", with: "'\\''") + "'")
            }
        }.frame(width: 200)
    }

    @ViewBuilder private var console: some View {
        let text = showLog ? result?.text : result?.draft ?? result?.text
        if step == .diff && !lab.maskedReason.isEmpty {
            Text("보낼 내용    \(lab.maskedReason)   +   코드 변경   +   작성 규칙   →   AI")
                .font(.headline).foregroundStyle(teal)
        }
        if step == .rules {
            HStack {
                ForEach([DemoStep.commit, .pr]) { item in
                    if let title = lab.tourResults[item]?.draft?.split(separator: "\n").first {
                        Text("\(item == .commit ? "커밋" : "PR") 제목  \(title.count) / \(item == .commit ? 72 : 80)자").tagStyle(teal)
                    }
                }
            }
        }
        HStack {
            Label(step == .missing && !checkErrors ? "예상한 키 오류" : "실행 결과", systemImage: "terminal.fill")
                .foregroundStyle(result?.success == false ? caution : teal).font(.headline)
            if running { ProgressView().controlSize(.small) }
            Spacer()
            if result?.draft != nil { Toggle("전체 로그", isOn: $showLog).toggleStyle(.checkbox) }
            if let text { copyButton("결과 복사", text) }
        }
        HStack(spacing: 8) {
            if step == .review, let base = lab.tourResults[.pr]?.draft ?? lab.tourResults[.commit]?.draft {
                output(base, caption: "AI가 쓴 설명")
            }
            if step.compares, !showLog, let base = lab.tourResults[.pr]?.draft {
                output(base, caption: "07 기준 PR · \(base.count)자")
            }
            let label = step == .review ? "실제 도움말" : step.compares && !showLog ? result?.draft.map { "새 PR · \($0.count)자" } ?? "다시 쓴 글" : ""
            output(running ? "실행 중…" : text ?? waiting, caption: label)
        }.id(step.number + String(showLog))
    }

    private var waiting: String {
        if needsBase { return "먼저 07에서 기준 PR을 받아 주세요." }
        if step.paid && !lab.live { return "API 키를 한 번 입력하면 두 화면에서 함께 사용합니다." }
        return "아래 실행 버튼을 누르면 실제 결과가 표시됩니다."
    }
    private func output(_ value: String, caption: String) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 9) {
                if !caption.isEmpty { Text(caption).foregroundStyle(.mint).font(.headline) }
                if step == .edit && result?.success == true {
                    let lines = value.components(separatedBy: "\n")
                    ForEach(lines.indices, id: \.self) { i in
                        Text(verbatim: lines[i]).textSelection(.enabled)
                            .foregroundStyle(lines[i].hasPrefix("+ ") ? .mint :
                                lines[i].hasPrefix("- ") ? Color(red: 1, green: 0.62, blue: 0.64) : .white)
                            .font(.system(size: 14, design: .monospaced))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    Text(verbatim: value).textSelection(.enabled).foregroundStyle(.white)
                    .font(.system(size: 14, design: .monospaced)).lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(13)
        }.frame(maxWidth: .infinity).background(navy, in: RoundedRectangle(cornerRadius: 11))
    }

    private var controls: some View {
        HStack {
            if needsBase {
                Button("07로 이동") { lab.tourIndex = DemoStep.pr.id }.buttonStyle(ActionStyle())
            } else if step.paid && !lab.live {
                Button("API 키 입력") { connection = true }.buttonStyle(ActionStyle(filled: true))
            } else if step == .missing, let sample = lab.tourPractice {
                Button(checkErrors ? "키 누락 결과" : "API 오류 검사") {
                    if checkErrors { errors = nil; return }
                    lab.tourRunning = true
                    Task {
                        defer { lab.tourRunning = false }
                        do {
                            errors = try await Task.detached {
                                try DemoStep.missing.run(in: sample, checkErrors: true)
                            }.value
                        } catch {
                            errors = TourResult(text: error.localizedDescription, success: false)
                        }
                    }
                }.buttonStyle(ActionStyle())
            } else if step != .clean {
                Button(step.paid ? "AI 실행 · 유료 1회" : "다시 실행") {
                    showLog = false
                    Task { await lab.tourStep(step) }
                }.buttonStyle(ActionStyle(filled: step.paid))
            }
            if step == .review {
                Link("PR #3 ↗", destination: URL(string:"https://github.com/Cerhovah/Codyssey_Mission_B2-1/pull/3")!)
                Link("보너스 증빙 ↗", destination: URL(string:"https://github.com/Cerhovah/Codyssey_Mission_B3-2/blob/main/docs/evidence.md")!)
            }
            Spacer()
            Button("이전") { lab.tourIndex -= 1 }.buttonStyle(ActionStyle()).disabled(step == .clean)
            Button(step == .review ? "처음으로" : "다음 →") {
                lab.tourIndex = (step.id + 1) % DemoStep.allCases.count
            }.buttonStyle(ActionStyle(filled: true))
        }.disabled(running)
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
}
