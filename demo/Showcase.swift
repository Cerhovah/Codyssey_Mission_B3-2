import AppKit
import SwiftUI

let navy = Color(red: 0.065, green: 0.10, blue: 0.18)
let ink = Color(red: 0.10, green: 0.15, blue: 0.25)
let dim = Color(red: 0.33, green: 0.39, blue: 0.49)
let blue = Color(red: 0.19, green: 0.32, blue: 0.84)
let teal = Color(red: 0.00, green: 0.46, blue: 0.36)
let violet = Color(red: 0.45, green: 0.25, blue: 0.75)
let caution = Color(red: 0.66, green: 0.29, blue: 0.02)
let paper = Color(red: 0.95, green: 0.96, blue: 0.98)
let outline = Color(red: 0.85, green: 0.88, blue: 0.92)

extension View {
    func panel() -> some View {
        self.background(.white, in: RoundedRectangle(cornerRadius: 15))
            .overlay(RoundedRectangle(cornerRadius: 15).stroke(outline))
    }
    func tagStyle(_ color: Color) -> some View {
        self.font(.system(size: 12, weight: .semibold)).foregroundStyle(color)
            .padding(.horizontal, 9).padding(.vertical, 5)
            .background(color.opacity(0.09), in: Capsule())
    }
}

struct ActionStyle: ButtonStyle {
    @Environment(\.isEnabled) var enabled
    var filled = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 14, weight: .semibold))
            .padding(.horizontal, 14).frame(height: 36)
            .foregroundStyle(filled ? Color.white : blue)
            .background(filled ? blue : blue.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
            .opacity(!enabled ? 0.4 : configuration.isPressed ? 0.7 : 1)
    }
}

#if !CHECK
@main
struct DemoApp: App {
    var body: some Scene {
        Window("ai-gitgen  ·  실시간 Git 실습", id: "lab") {
            Showcase()
                .onAppear {
                    NSApp.setActivationPolicy(.regular)
                    DispatchQueue.main.async {
                        NSApp.activate(ignoringOtherApps: true)
                        NSApp.windows.first(where: { $0.canBecomeKey })?.makeKeyAndOrderFront(nil)
                    }
                }
        }
        .defaultSize(width: 1220, height: 770)
        .windowResizability(.contentMinSize)
    }
}
#endif

struct Showcase: View {
    @StateObject var lab = Lab()
    @State private var connection = false
    @State private var concept: Concept?
    @State private var guide = false

    var body: some View {
        VStack(spacing: 0) {
            header
            VStack(spacing: 14) {
                Pipeline(lab: lab, selected: $concept)
                if !lab.problem.isEmpty {
                    HStack {
                        Label(lab.problem, systemImage: "exclamationmark.triangle").foregroundStyle(caution)
                        Spacer()
                        if lab.practice == nil {
                            Button("다시 준비") { Task { await lab.setup() } }
                        }
                    }
                }
                if lab.compare {
                    comparison
                } else {
                    GeometryReader { proxy in
                        HStack(spacing: 16) {
                            InputPane(lab: lab).frame(width: proxy.size.width * 0.46)
                            OutputPane(lab: lab, card: lab.last, name: lab.b == nil ? "A" : "B")
                        }
                    }
                }
                ControlBar(connection: $connection, lab: lab)
            }.padding(.horizontal, 22).padding(.vertical, 17)
        }
        .frame(minWidth: 1070, minHeight: 675)
        .foregroundStyle(ink).background(paper).tint(blue).preferredColorScheme(.light)
        .task {
            await lab.setup()
            while !Task.isCancelled {
                if !lab.presenting { await lab.scan() }
                try? await Task.sleep(nanoseconds: 850_000_000)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
            lab.cleanup()
        }
        .onDisappear { lab.cleanup() }
        .sheet(isPresented: $connection) { ConnectionSheet(lab: lab) }
        .sheet(item: $concept) { topic in Diagram(lab: lab, topic: topic) }
        .sheet(isPresented: $lab.presenting) { CommandGuide(lab: lab) }
        .sheet(isPresented: $guide) { Guide(lab: lab) }
    }

    private var header: some View {
        HStack(spacing: 16) {
            Image(systemName: "point.3.connected.trianglepath.dotted")
                .font(.system(size: 24, weight: .bold)).foregroundStyle(.mint)
            Text("ai-gitgen").font(.system(size: 24, weight: .bold, design: .rounded))
            Divider().frame(height: 24).overlay(.white.opacity(0.3))
            ForEach([false, true], id: \.self) { real in
                Button { if real != lab.workspace { lab.switchFolder(real) } } label: {
                    Label(real ? "현재 저장소" : "실습 사본", systemImage: real ? "folder" : "square.on.square")
                        .font(.system(size: 14, weight: .semibold))
                        .padding(.horizontal, 12).frame(height: 34)
                        .background(real == lab.workspace ? .white.opacity(0.17) : .clear,
                                    in: RoundedRectangle(cornerRadius: 8))
                }.disabled(lab.busy)
            }
            Spacer()
            Button { lab.showTour() } label: {
                Label("시연 목록", systemImage: "terminal")
                    .font(.headline).foregroundStyle(.mint)
            }.disabled(lab.busy)
            Button { guide = true } label: { Label("실습 순서", systemImage: "questionmark.circle") }
            Text("API \(lab.attempts)회").monospacedDigit().foregroundStyle(.white.opacity(0.75))
            Button { connection = true } label: {
                HStack(spacing: 8) {
                    Circle().fill(lab.verified ? Color.mint : Color.orange).frame(width: 8, height: 8)
                    Text(lab.live ? (lab.verified ? "OpenAI 응답 확인" : "키 입력 · 응답 미확인") +
                        (lab.automatic ? " · 자동" : " · 수동") : "API 키 입력")
                    Image(systemName: "slider.horizontal.3")
                }.font(.system(size: 14, weight: .semibold)).padding(.horizontal, 14).frame(height: 36)
                    .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 9))
            }.disabled(lab.busy)
        }.buttonStyle(.plain).foregroundStyle(.white)
            .padding(.horizontal, 24).frame(height: 64).background(navy)
    }

    private var comparison: some View {
        VStack(spacing: 10) {
            HStack {
                Button { lab.compare = false } label: { Label("코드로 돌아가기", systemImage: "arrow.left") }
                Spacer()
                Label("동일한 diff   +\(lab.snapshot?.additions ?? 0)   −\(lab.snapshot?.deletions ?? 0)",
                      systemImage: "lock.fill").tagStyle(teal)
                if let a = lab.a, let b = lab.b {
                    Text(difference(a.settings, b.settings)).tagStyle(blue)
                }
                Spacer()
                Button("B를 새 기준으로") { lab.useB() }.disabled(lab.b?.response.commit == nil || lab.busy)
            }.buttonStyle(.plain).foregroundStyle(blue).font(.headline)
            HStack(spacing: 16) {
                OutputPane(lab: lab, card: lab.a, name: "A")
                OutputPane(lab: lab, card: lab.b, name: "B")
            }
        }
    }

    private func difference(_ a: Options, _ b: Options) -> String {
        if a == b { return "같은 설정으로 재생성" }
        if a.temperature == b.temperature { return "max-tokens만 변경" }
        if a.limit == b.limit { return "temperature만 변경" }
        return "두 옵션 모두 변경"
    }
}

struct InputPane: View {
    @ObservedObject var lab: Lab
    @State private var context = false
    @State private var restore = false

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text(lab.workspace ? lab.root.lastPathComponent : "main.py").font(.title2.bold())
                if let sample = lab.practice, !lab.workspace {
                    Text("L\(sample.line)").tagStyle(blue)
                }
                Spacer()
                Button { openEditor() } label: { Label("VS Code", systemImage: "arrow.up.right.square") }
                    .buttonStyle(.plain).foregroundStyle(blue).disabled(lab.folder == nil)
            }
            if lab.workspace {
                Text("추적 파일을 수정한 뒤 ⌘S로 저장하세요. 스테이징한 변경이 있으면 그 범위만 사용합니다.")
                    .foregroundStyle(dim).fixedSize(horizontal: false, vertical: true)
            } else {
                HStack {
                    Text(lab.snapshot == nil ? "AI가 읽을 코드의 최대 줄 수" : "한 번에 읽는 줄 수가 바뀌었어요").font(.headline)
                    Spacer()
                    Button("사본 복원") { restore = true }.disabled(lab.practice == nil || lab.busy)
                }
                if let number = lab.snapshot?.newLimit {
                    VStack(spacing: 7) {
                        ForEach(0..<2) { i in
                            let n = i == 0 ? 200 : number
                            HStack {
                                Text(i == 0 ? "변경 전" : "변경 후").foregroundStyle(dim)
                                GeometryReader { proxy in
                                    Capsule().fill(i == 0 ? dim.opacity(0.55) : teal)
                                        .frame(width: proxy.size.width * CGFloat(n) / CGFloat(max(number, 200)))
                                }.frame(height: 10)
                                Text("\(n)줄").monospacedDigit().frame(minWidth: 54, alignment: .trailing)
                            }
                        }
                    }.padding(12).background(paper, in: RoundedRectangle(cornerRadius: 10))
                } else if lab.snapshot == nil {
                    HStack(spacing: 9) {
                        Text("--max-lines").font(.system(.body, design: .monospaced).bold())
                        Text("200줄").foregroundStyle(dim)
                        Image(systemName: "arrow.right").foregroundStyle(blue)
                        Text("100줄").font(.headline).foregroundStyle(teal)
                        Spacer(minLength: 2)
                        Button("한 줄 수정") { lab.edit("100") }
                            .buttonStyle(ActionStyle(filled: true))
                            .disabled(lab.snapshot != nil || lab.practice == nil || lab.busy)
                    }.padding(12).background(paper, in: RoundedRectangle(cornerRadius: 10))
                }
            }
            HStack {
                Label("Git diff", systemImage: "plus.forwardslash.minus").font(.headline)
                if let data = lab.snapshot {
                    Text("+\(data.additions)").foregroundStyle(teal)
                    Text("−\(data.deletions)").foregroundStyle(.red)
                    Spacer()
                    Toggle("문맥 포함", isOn: $context).toggleStyle(.checkbox)
                }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    if let data = lab.snapshot {
                        ForEach(data.files.indices, id: \.self) { i in
                            let file = data.files[i]
                            Text("\(file.status)   \(file.path)").foregroundStyle(.white.opacity(0.74))
                            ForEach(file.diff.indices, id: \.self) { j in
                                let line = file.diff[j]
                                if context || line.hasPrefix("+") || line.hasPrefix("-") {
                                    code(line)
                                }
                            }
                        }
                    } else if lab.workspace {
                        Text(lab.log.isEmpty ? "Git 확인 중…" : lab.log).foregroundStyle(.white)
                    } else {
                        Text("수정할 위치  ·  main.py").foregroundStyle(.white.opacity(0.7))
                        code("  parser.add_argument(\"--max-lines\",")
                        code("      type=int, default=200, …)")
                        Text("‘한 줄 수정’을 누르면 200이 100으로 바뀝니다.").foregroundStyle(.mint)
                    }
                }
                .font(.system(size: 14, design: .monospaced)).lineSpacing(3)
                .textSelection(.enabled).padding(13).frame(maxWidth: .infinity, alignment: .leading)
            }.background(navy, in: RoundedRectangle(cornerRadius: 11))
            Label(lab.snapshot?.partial == true ? "부분 요약 · 일부 변경 제외" :
                    lab.workspace ? "원본 읽기 전용 · 자동 커밋 없음" : "임시 Git 저장소 · 종료하면 사본 삭제",
                  systemImage: lab.snapshot?.partial == true ? "exclamationmark.triangle" : "lock.shield")
                .foregroundStyle(lab.snapshot?.partial == true ? caution : dim)
        }
        .padding(18).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).panel()
        .alert("실습 사본의 수정 내용을 지울까요?", isPresented: $restore) {
            Button("취소", role: .cancel) {}
            Button("복원", role: .destructive) { lab.settings = Options(); lab.edit("200") }
        } message: { Text("임시 main.py를 처음 상태로 되돌리고 비교 결과를 비웁니다.") }
    }

    private func code(_ line: String) -> some View {
        let color: Color = line.hasPrefix("+") ? .mint :
            line.hasPrefix("-") ? Color(red: 1, green: 0.62, blue: 0.64) : .white
        return Text(verbatim: line).foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
            .padding(5).frame(maxWidth: .infinity, alignment: .leading)
            .background(color.opacity(color == .white ? 0 : 0.09), in: RoundedRectangle(cornerRadius: 4))
    }

    private func openEditor() {
        guard let url = lab.workspace ? lab.folder : lab.practice?.file else { return }
        if let editor = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.microsoft.VSCode") {
            NSWorkspace.shared.open([url], withApplicationAt: editor, configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
        } else { NSWorkspace.shared.activateFileViewerSelecting([url]) }
    }
}

struct OutputPane: View {
    @ObservedObject var lab: Lab
    let card: ResultCard?
    let name: String
    @State private var copied = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 9) {
                Text(name).font(.headline).foregroundStyle(.white).frame(width: 26, height: 26)
                    .background(name == "A" ? blue : violet, in: RoundedRectangle(cornerRadius: 7))
                Text(name == "A" ? "기준 초안" : "비교 초안").font(.title3.bold())
                if let card { Text(card.settings.label).font(.system(size: 13, design: .monospaced)) }
                Spacer()
                if lab.live { Text("OpenAI").tagStyle(teal) }
                else { Text("키 미입력").tagStyle(caution) }
            }
            Divider()
            if let card {
                if let error = card.response.error {
                    VStack(spacing: 14) {
                        Image(systemName: "exclamationmark.triangle").font(.largeTitle).foregroundStyle(caution)
                        Text(error).font(.title3.bold()).multilineTextAlignment(.center)
                        Text("부분 초안은 표시하지 않습니다.").foregroundStyle(dim)
                        if error.contains("잘렸습니다") {
                            Button("800토큰으로 설정") { lab.settings.tokens = "800" }.buttonStyle(ActionStyle())
                        }
                    }.frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            if lab.compare, let summary = card.response.summary {
                                Text(summary).foregroundStyle(dim)
                            }
                            section("커밋 메시지", card.response.commit ?? "", "arrow.triangle.branch", teal)
                            Divider()
                            let pr = (card.response.title ?? "") + "\n\n" + (card.response.pr ?? "")
                            section("PR 제목과 본문", pr, "arrow.triangle.pull", violet)
                        }.frame(maxWidth: .infinity, alignment: .leading).padding(.trailing, 18)
                    }.id(card.seconds)
                }
                HStack {
                    if card.live {
                        Text(String(format: "%.1f초", card.seconds))
                        if let count = card.response.used { Text("· 생성 \(count)토큰") }
                        if let pr = card.response.pr { Text("· PR 본문 \(pr.count)자") }
                    } else {
                        Text("외부 전송 없음").foregroundStyle(caution)
                    }
                    Spacer()
                }.foregroundStyle(dim)
                if !lab.compare && lab.a?.response.commit != nil {
                    Button("A/B 비교 열기 →") { lab.compare = true }
                        .buttonStyle(.plain).foregroundStyle(blue).font(.headline)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            } else {
                VStack(spacing: 15) {
                    if lab.waiting || lab.busy {
                        ProgressView()
                    } else {
                        HStack(spacing: 12) {
                            Image(systemName: "doc.badge.plus")
                            Image(systemName: "arrow.right").font(.body)
                            Image(systemName: "arrow.triangle.branch")
                            Image(systemName: "plus").font(.body)
                            Image(systemName: "doc.richtext")
                        }.font(.system(size: 31)).foregroundStyle(blue)
                    }
                    Text(emptyTitle).font(.system(size: 21, weight: .bold))
                    Text(emptyHint).font(.system(size: 15)).foregroundStyle(dim)
                        .multilineTextAlignment(.center).lineSpacing(4)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }.padding(18).frame(maxWidth: .infinity, maxHeight: .infinity).panel()
    }

    private var emptyTitle: String {
        if lab.busy { return "커밋과 PR 생성 중" }
        if lab.waiting { return "변경 확인 중" }
        if lab.compare { return "옵션 하나를 바꿔 보세요" }
        if lab.snapshot != nil { return lab.live ? "이제 A 생성을 눌러 보세요" : "오른쪽 위에서 API 키를 입력하세요" }
        return "한 줄을 고치면 AI가 설명을 써 줍니다"
    }
    private var emptyHint: String {
        if lab.compare { return "아래에서 표현 다양성 또는 출력 한도를 선택한 뒤\nB를 생성하세요. 왼쪽 A는 그대로 유지됩니다." }
        if lab.snapshot == nil && !lab.workspace { return "왼쪽 ‘한 줄 수정’ 버튼을 눌러 보세요." }
        if lab.snapshot != nil && !lab.live { return "키를 연결하면 이 변경으로 커밋과 PR을 만들 수 있어요." }
        if lab.live { return lab.automatic ? "저장한 변경이 안정되면 자동으로 한 번 요청합니다." : "아래 생성 버튼을 누르면 한 번 요청합니다." }
        if lab.workspace { return "추적 파일을 저장하고 A 생성을 눌러 보세요.\n실제 AI는 오른쪽 위에서 연결합니다." }
        return "왼쪽 ‘한 줄 수정’으로 Git 변경을 확인하세요.\n실제 생성은 오른쪽 위 ‘키 입력’에서 켜세요."
    }

    private func section(_ title: String, _ body: String, _ icon: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Label(title, systemImage: icon).foregroundStyle(color).font(.headline)
                Spacer()
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(body, forType: .string)
                    copied = title
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { copied = "" }
                } label: {
                    Label(copied == title ? "복사됨" : "복사", systemImage: copied == title ? "checkmark" : "doc.on.doc")
                }.buttonStyle(.plain).foregroundStyle(dim)
            }
            let lines = body.components(separatedBy: "\n").filter { !$0.isEmpty }
            ForEach(lines.indices, id: \.self) { i in
                let header = lines[i].hasPrefix("## ")
                Text(verbatim: header ? String(lines[i].dropFirst(3)) : lines[i])
                    .font(.system(size: i == 0 ? 17 : 14, weight: header || i == 0 ? .bold : .regular))
                    .foregroundStyle(header ? color : ink).lineSpacing(3).textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct ControlBar: View {
    @Binding var connection: Bool
    private var generateLabel: String {
        if !lab.live && lab.snapshot != nil { return "API 키 입력" }
        return lab.a?.response.commit == nil ? "A 생성" : "B 생성"
    }
    @ObservedObject var lab: Lab
    var body: some View {
        HStack(spacing: 20) {
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Text("temperature").bold()
                    Spacer()
                    Text(String(format: "%.1f", lab.settings.temperature)).font(.headline.monospacedDigit())
                        .foregroundStyle(blue)
                }
                Slider(value: $lab.settings.temperature, in: 0...2, step: 0.1)
                HStack { Text("비슷한 표현"); Spacer(); Text("다양한 표현") }.foregroundStyle(dim)
            }.frame(maxWidth: .infinity)
            Divider()
            VStack(alignment: .leading, spacing: 7) {
                Text("max-tokens").bold()
                HStack {
                    TextField("800", text: $lab.settings.tokens).frame(width: 85)
                        .font(.system(size: 16, weight: .semibold, design: .monospaced))
                    Menu("선택") {
                        ForEach([64, 250, 256, 800, 1600], id: \.self) { n in
                            Button(String(n)) { lab.settings.tokens = String(n) }
                        }
                    }.frame(width: 66)
                }
                Text(lab.settings.limit == nil ? "1~128000을 입력하세요" : "AI가 쓸 수 있는 분량")
                    .foregroundStyle(lab.settings.limit == nil ? caution : dim)
            }
            Divider()
            VStack(alignment: .leading, spacing: 8) {
                Text("비교 실험").bold()
                HStack {
                    Button("기본값") { lab.settings = Options() }
                    Button("온도 0.9") {
                        lab.settings = lab.a?.settings ?? Options()
                        lab.settings.temperature = 0.9
                        lab.compare = lab.a?.response.commit != nil
                    }
                    Button("한도 250") {
                        lab.settings = lab.a?.settings ?? Options()
                        lab.settings.tokens = "250"
                        lab.compare = lab.a?.response.commit != nil
                    }
                    Button("한도 64") {
                        lab.settings = lab.a?.settings ?? Options()
                        lab.settings.tokens = "64"
                        lab.compare = lab.a?.response.commit != nil
                    }
                }
                Text("A는 그대로, B만 바꿔요").foregroundStyle(dim)
            }
            Divider()
            VStack(spacing: 8) {
                Button {
                    if lab.live { Task { await lab.generate() } }
                    else { connection = true }
                } label: {
                    Label(lab.busy ? "생성 중…" : generateLabel,
                          systemImage: "sparkles").frame(minWidth: 110)
                }.buttonStyle(ActionStyle(filled: true)).disabled(!lab.canRun)
                Text(lab.live ? "클릭당 유료 요청 1회" : "API 키가 필요해요")
                    .foregroundStyle(lab.live ? caution : dim)
            }
        }.frame(height: 82).padding(.horizontal, 20).padding(.vertical, 13)
            .panel().disabled(lab.busy)
    }
}

struct ConnectionSheet: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var lab: Lab
    @State private var key = ""
    @State private var auto = false
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("OpenAI 연결").font(.title.bold())
            Text("gpt-5.4-mini   ·   both   ·   팀 규칙   ·   안전 모드 ON").foregroundStyle(dim)
            SecureField("OpenAI API 키", text: $key).textFieldStyle(.roundedBorder).font(.title3)
            HStack {
                Text("두 화면에서 함께 쓰고 앱을 종료하면 지웁니다.").foregroundStyle(dim)
                Spacer()
                Link("키 발급 ↗", destination: URL(string: "https://platform.openai.com/api-keys")!)
            }
            Toggle("이 저장소에서 저장 후 자동 생성", isOn: $auto).toggleStyle(.switch)
            Label(auto ? "현재 diff와 이후 바뀌는 diff마다 유료 API를 호출합니다." : "생성 버튼을 누를 때만 유료 API를 호출합니다.",
                  systemImage: "exclamationmark.triangle").foregroundStyle(caution)
            Text("변경 경로와 문맥 줄도 OpenAI에 전송됩니다. 민감한 정보가 없는지 먼저 확인하세요. 마스킹은 일부 값을 놓칠 수 있습니다.")
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("키 지우기") { lab.configure(); dismiss() }
                Spacer()
                Button("취소") { dismiss() }.keyboardShortcut(.cancelAction)
                Button(auto ? "자동 전송 켜기" : "수동 연결") {
                    lab.configure(key: key, automatic: auto)
                    dismiss()
                }.buttonStyle(ActionStyle(filled: true)).disabled(key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }.padding(28).frame(width: 535)
        .onAppear { key = lab.key; auto = lab.automatic }
    }
}
