import AppKit
import SwiftUI

private let accent = Color(red: 0.29, green: 0.27, blue: 0.82)
private let ink = Color(red: 0.09, green: 0.12, blue: 0.21)
private let dim = Color(red: 0.36, green: 0.40, blue: 0.49)
private let mint = Color(red: 0.40, green: 0.91, blue: 0.76)

@main
struct DemoApp: App {
    var body: some Scene {
        Window("ai-gitgen", id: "demo") {
            Showcase()
                .frame(minWidth: 940, minHeight: 610)
                .preferredColorScheme(.light)
                .onAppear {
                    NSApp.setActivationPolicy(.regular)
                    DispatchQueue.main.async {
                        NSApp.activate(ignoringOtherApps: true)
                        NSApp.windows.first(where: { $0.canBecomeKey })?.makeKeyAndOrderFront(nil)
                    }
                }
        }
        .defaultSize(width: 1120, height: 690)
        .windowStyle(.hiddenTitleBar)
    }
}

struct Showcase: View {
    @State private var player = Playback()
    @State private var outputs: [String] = []
    @State private var errorMessage = ""
    @State private var loading = 0
    private let timer = Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()
    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
    private var step: Step { Step.all[player.index] }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            if !errorMessage.isEmpty {
                VStack(alignment: .leading, spacing: 16) {
                    Label("명령 실행을 확인하세요", systemImage: "exclamationmark.triangle")
                        .font(.title2.bold())
                    ScrollView { Text(errorMessage).textSelection(.enabled) }
                    Button("다시 시도") { Task { await load() } }
                }.padding(32).frame(maxWidth: .infinity)
            } else if outputs.isEmpty {
                VStack(spacing: 16) {
                    ProgressView()
                    Text("시연 준비 중   \(loading) / \(Step.all.count)").font(.headline)
                    Text("예제 저장소와 테스트 결과를 준비합니다.").foregroundStyle(dim)
                }.frame(maxWidth: .infinity)
            } else {
                VStack(alignment: .leading, spacing: 18) {
                    heading
                    Console(step: step, output: outputs[player.index])
                        .id(player.index)
                    controls
                }.padding(.horizontal, 32).padding(.vertical, 26)
            }
        }
        .foregroundStyle(ink)
        .background(Color.white)
        .task { await load() }
        .onReceive(timer) { _ in
            if player.playing { player.tick(now) }
        }
    }

    // 먼저 결과를 모두 준비해 명령 실행 시간이 발표 시간에 섞이지 않게 한다.
    private func load() async {
        errorMessage = ""
        loading = 0
        var results: [String] = []
        do {
            for step in Step.all {
                let text = try await Task.detached { try step.run() }.value
                results.append(text)
                loading += 1
            }
            outputs = results
            player.toggle(now)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Image(systemName: "terminal.fill").font(.system(size: 25)).foregroundStyle(accent)
                Text("ai-gitgen").font(.system(size: 23, weight: .bold, design: .rounded))
            }.padding(.leading, 10).padding(.bottom, 14)

            ForEach(Step.all.indices, id: \.self) { i in
                if [0, 2, 6].contains(i) {
                    Text(i == 0 ? "입력" : i == 2 ? "초안" : "검증")
                        .font(.system(size: 12, weight: .semibold)).foregroundStyle(dim)
                        .padding(.leading, 11).padding(.top, 12).padding(.bottom, 2)
                }
                let selected = i == player.index
                Button {
                    player.jump(to: i, now: now)
                } label: {
                    HStack(spacing: 12) {
                        Text(String(format: "%02d", i + 1))
                            .font(.system(size: 13, weight: .medium, design: .monospaced))
                        Text(Step.all[i].title).font(.system(size: 15, weight: selected ? .bold : .medium))
                        Spacer()
                        if selected { Circle().frame(width: 6, height: 6) }
                    }
                    .padding(.horizontal, 11).frame(height: 39)
                    .foregroundStyle(selected ? accent : dim)
                    .background(selected ? accent.opacity(0.10) : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 9))
                    .contentShape(Rectangle())
                }.buttonStyle(.plain).disabled(outputs.isEmpty)
            }

            Spacer()
            Label("외부 전송 없음", systemImage: "lock.shield")
                .font(.system(size: 13, weight: .medium)).foregroundStyle(dim)
                .padding(.leading, 10)
        }
        .padding(.horizontal, 17).padding(.vertical, 27)
        .frame(width: 221)
        .background(Color(red: 0.96, green: 0.97, blue: 0.985).ignoresSafeArea())
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text(String(format: "STEP  %02d / %02d", player.index + 1, Step.all.count))
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundStyle(accent)
                Spacer()
                Label(step.source, systemImage: step.savedFile == nil ? "terminal" : "doc.text")
                    .font(.system(size: 13, weight: .medium)).foregroundStyle(dim)
            }
            Text(step.title).font(.system(size: 30, weight: .bold))
            Text(step.explanation).font(.system(size: 16)).foregroundStyle(dim)
        }
    }

    private var controls: some View {
        VStack(spacing: 15) {
            GeometryReader { proxy in
                Capsule().fill(accent.opacity(0.12))
                    .overlay(alignment: .leading) {
                        Capsule().fill(accent)
                            .frame(width: proxy.size.width * (1 - player.remaining / Playback.duration))
                    }
            }.frame(height: 4)
            ZStack {
                HStack {
                    Button { player.jump(to: 0, now: now) } label: {
                        Label("처음으로", systemImage: "arrow.counterclockwise")
                    }.keyboardShortcut("r", modifiers: []).help("처음으로 (R)")
                    Spacer()
                    Text(player.finished ? "시연 완료" : String(format: "%.1f초 남음", player.remaining))
                        .monospacedDigit()
                }.foregroundStyle(dim)
                HStack(spacing: 24) {
                    Button { player.jump(to: player.index - 1, now: now) } label: {
                        Image(systemName: "backward.end.fill").frame(width: 28, height: 36)
                    }.keyboardShortcut(.leftArrow, modifiers: []).disabled(player.index == 0).help("이전 (←)")
                    Button { player.toggle(now) } label: {
                        HStack(spacing: 9) {
                            Image(systemName: player.playing ? "pause.fill" : "play.fill")
                            Text(player.playing ? "일시정지" : player.finished ? "다시 보기" : "이어보기")
                            Text("Space").font(.caption).padding(.horizontal, 5).padding(.vertical, 2)
                                .background(.white.opacity(0.17), in: RoundedRectangle(cornerRadius: 4))
                        }
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                        .frame(width: 166, height: 40).background(accent, in: Capsule())
                        .contentShape(Capsule())
                    }.keyboardShortcut(.space, modifiers: [])
                    Button { player.jump(to: player.index + 1, now: now) } label: {
                        Image(systemName: "forward.end.fill").frame(width: 28, height: 36)
                    }.keyboardShortcut(.rightArrow, modifiers: []).disabled(player.index == Step.all.count - 1)
                        .help("다음 (→)")
                }
            }.buttonStyle(.plain).font(.system(size: 14, weight: .medium))
        }
    }
}

struct Console: View {
    let step: Step
    let output: String

    // 두 초안을 함께 보여줄 때는 앞에서 설명한 Git 상태를 접고 결과에 집중한다.
    private var lines: [String] {
        let rows = output.split(separator: "\n").map(String.init).filter { !$0.allSatisfy { $0 == "-" } }
        if let summary = rows.firstIndex(of: "변경 요약") {
            return Array(rows[summary...])
        }
        return rows
    }

    private func color(_ line: String) -> Color {
        if line.hasPrefix("## ") || ["Commit Message", "PR Title", "PR Body", "변경 요약"].contains(line) {
            return Color(red: 0.69, green: 0.76, blue: 1.0)
        }
        if line.hasPrefix("API 요청") || line.hasPrefix("분석 대상") || line == "OK" { return mint }
        if line.hasPrefix("부분 요약") || line.hasPrefix("보호 파일") { return .yellow }
        return Color(white: 0.94)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text("❯").foregroundStyle(mint)
                Text(step.command).foregroundStyle(.white).textSelection(.enabled)
                Spacer(minLength: 0)
            }
            .font(.system(size: 16, weight: .semibold, design: .monospaced))
            .padding(.horizontal, 23).padding(.vertical, 17)
            .background(.white.opacity(0.065))
            ScrollView {
                VStack(alignment: .leading, spacing: lines.count > 12 ? 5 : 9) {
                    ForEach(lines.indices, id: \.self) { i in
                        Text(verbatim: lines[i]).foregroundStyle(color(lines[i])).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .font(.system(size: lines.count > 12 ? 14 : 16, design: .monospaced))
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled).padding(20)
            }
        }
        .background(Color(red: 0.075, green: 0.095, blue: 0.16), in: RoundedRectangle(cornerRadius: 16))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
