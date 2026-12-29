import AppKit
import SwiftUI

let ink = Color(red: 0.09, green: 0.15, blue: 0.24)
let muted = Color(red: 0.32, green: 0.39, blue: 0.48)
let paper = Color(red: 0.955, green: 0.967, blue: 0.975)
let edge = Color(red: 0.86, green: 0.89, blue: 0.92)
let ocean = Color(red: 0.14, green: 0.31, blue: 0.83)
let mint = Color(red: 0, green: 0.45, blue: 0.34)
let rust = Color(red: 0.72, green: 0.26, blue: 0.08)

extension View {
    func box(tint: Color = .white) -> some View {
        background(tint, in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(edge))
    }
    func chip(_ color: Color) -> some View {
        font(.system(size: 13, weight: .semibold)).foregroundStyle(color)
            .padding(.horizontal, 11).padding(.vertical, 6)
            .background(color.opacity(0.09), in: Capsule())
    }
    func note() -> some View {
        font(.system(size: 15, weight: .medium)).foregroundStyle(muted)
    }
}

struct Primary: ButtonStyle {
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 17, weight: .bold))
            .padding(.horizontal, 24).frame(height: 48).foregroundStyle(.white)
            .background(enabled ? ocean : muted.opacity(0.5), in: RoundedRectangle(cornerRadius: 14))
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

#if !CHECK
@main
struct DemoApp: App {
    var body: some Scene {
        Window("내가 고친 코드, AI가 쓴 설명", id: "lesson") {
            Showcase()
                .onAppear {
                    NSApp.setActivationPolicy(.regular)
                    DispatchQueue.main.async { NSApp.activate(ignoringOtherApps: true) }
                }
        }.defaultSize(width: 1160, height: 750).windowResizability(.contentMinSize)
    }
}
#endif

enum Detail: String, Identifiable {
    case terminal = "터미널 기록"
    case settings = "OpenAI 연결"
    case input = "실제로 보낼 내용"
    case errors = "보내지 못하면?"
    var id: String { rawValue }
}

struct Showcase: View {
    @StateObject var lesson = Lesson()
    @State private var detail: Detail?
    @State private var restoring = false
    private var page: Stage { lesson.stage }

    var body: some View {
        VStack(spacing: 0) {
            header
            VStack(alignment: .leading, spacing: 19) {
                steps
                HStack {
                    Text(page.question).font(.system(size: 29, weight: .bold))
                    Spacer()
                    Text("동료평가  " + page.questions).font(.system(size: 12)).foregroundStyle(muted)
                }
                Group {
                    switch page {
                    case .edit: EditStep(lesson: lesson)
                    case .input: InputStep(lesson: lesson) { detail = .input }
                    case .write: WriteStep(lesson: lesson)
                    case .compare: CompareStep(lesson: lesson)
                    case .review: ReviewStep(lesson: lesson) { detail = .errors }
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity).id(page)
                footer
            }.padding(.horizontal, 32).padding(.vertical, 22)
        }.frame(minWidth: 1030, minHeight: 680)
            .foregroundStyle(ink).background(paper).tint(ocean).preferredColorScheme(.light)
            .task { if lesson.sample.before == nil { await lesson.load() } }
            .sheet(item: $detail) { kind in Details(lesson: lesson, kind: kind) }
            .alert("무료배송 기준을 처음 금액으로 되돌릴까요?", isPresented: $restoring) {
                Button("취소", role: .cancel) {}
                Button("원래대로") { Task { await lesson.load(save: true, restore: true) } }
            } message: { Text("delivery.py의 금액 한 줄을 복원하고 이번 초안을 비웁니다.") }
    }

    private var header: some View {
        HStack(spacing: 20) {
            Image(systemName: "shippingbox.fill").font(.system(size: 25)).foregroundStyle(Color.orange)
            Text("내가 코드를 고치면 AI가 설명을 써 줘요").font(.system(size: 20, weight: .bold))
            Spacer()
            if lesson.sample.changed {
                Button { restoring = true } label: { Label("원래대로", systemImage: "arrow.counterclockwise") }
            }
            Button { detail = .terminal } label: { Label("터미널", systemImage: "terminal") }
            Button { detail = .settings } label: {
                Label(lesson.needsKey ? "API 키 입력" : "API 설정", systemImage: "key.fill")
                    .padding(.horizontal, 13).padding(.vertical, 8)
                    .background(Color.white.opacity(0.13), in: RoundedRectangle(cornerRadius: 10))
            }
        }.buttonStyle(.plain).font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
            .padding(.horizontal, 32).frame(height: 65).background(ink).disabled(!lesson.ready)
    }

    private var steps: some View {
        HStack(spacing: 6) {
            ForEach(Stage.allCases) { item in
                if item != .edit { Image(systemName: "chevron.right").foregroundStyle(muted.opacity(0.45)) }
                Button { lesson.go(item) } label: {
                    HStack(spacing: 9) {
                        Text("\(item.id + 1)").font(.headline).frame(width: 27, height: 27)
                            .foregroundStyle(page == item ? ocean : muted)
                            .background(page == item ? Color.white : edge, in: Circle())
                        Text(item.name).font(.system(size: 16, weight: .semibold))
                    }.frame(maxWidth: .infinity).frame(height: 45)
                        .foregroundStyle(page == item ? .white : ink)
                        .background(page == item ? ocean : .clear, in: RoundedRectangle(cornerRadius: 12))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).disabled(!lesson.accessible(item) || !lesson.ready)
            }
        }.padding(6).box()
    }

    private var footer: some View {
        HStack(spacing: 14) {
            if !lesson.ready {
                ProgressView().controlSize(.small)
                Text(lesson.busy).font(.headline)
            } else if !lesson.issue.isEmpty {
                Label(lesson.issue, systemImage: "exclamationmark.triangle.fill").foregroundStyle(rust)
                    .fixedSize(horizontal: false, vertical: true)
                if lesson.issue.contains("읽") || lesson.issue.contains("바뀌") || lesson.issue.contains("단계") || lesson.sample.before == nil {
                    Button("다시 읽기") { Task { await lesson.load() } }
                }
            } else {
                Text(hint).note()
            }
            Spacer()
            if lesson.ready { action.buttonStyle(Primary()) }
        }.frame(minHeight: 48)
    }
    private var hint: String {
        switch page {
        case .edit: return lesson.changed ? "Git이 delivery.py 한 줄의 변화를 찾았어요." : "오른쪽 숫자를 20000으로 고쳐 보세요. 실제 파일에 저장돼요."
        case .input: return lesson.approved ? "이제 가린 내용과 부탁할 말만 AI에게 보낼 수 있어요." : "연습용 이메일과 키가 코드에 섞여 있어요."
        case .write:
            if lesson.original != nil { return "AI가 제안한 글이에요. 아직 GitHub에는 올라가지 않았어요." }
            if lesson.needsKey { return "키를 넣고 누르면 최대 2회 요청해요. 비용이 발생할 수 있어요." }
            return lesson.commit.isEmpty ? "커밋과 PR을 한 번씩 요청해요. 총 2회 비용이 발생할 수 있어요." : "커밋은 그대로 두고 PR만 한 번 요청해요."
        case .compare:
            if !lesson.valid { return "처음 값과 다르게 설정하세요. 글의 한도는 1~128000이에요." }
            if lesson.result?.title != nil && lesson.used == lesson.options {
                return lesson.difference + ". 다른 설정도 바꿔 볼 수 있어요."
            }
            return "바꾼 설정으로 PR만 한 번 요청해요. 비용이 발생할 수 있어요."
        case .review: return lesson.review == nil ? "AI가 제안한 방법을 읽고 실제 배송비를 확인해 보세요." : "숫자나 조건이 틀렸다면 글을 고친 뒤 사용하세요."
        }
    }

    @ViewBuilder private var action: some View {
        switch page {
        case .edit:
            if lesson.changed { Button("보낼 내용 보기 →") { lesson.go(.input) } }
            else { Button("저장하고 확인") { Task { await lesson.load(save: true) } }.disabled(lesson.sample.before == nil) }
        case .input:
            if lesson.approved { Button("AI에게 부탁하러 가기 →") { lesson.go(.write) } }
            else { Button("개인정보 가리기") { Task { await lesson.protect() } } }
        case .write:
            if lesson.original != nil { Button("표현 바꿔 보기 →") { lesson.go(.compare) } }
            else { Button(lesson.commit.isEmpty ? "AI에게 써 달라고 하기" : "PR 다시 요청") { Task { await lesson.write() } } }
        case .compare:
            if lesson.result?.title != nil && lesson.used == lesson.options {
                Button("직접 확인하기 →") { lesson.go(.review) }
            } else { Button("다시 써 달라고 하기") { Task { await lesson.compare() } }.disabled(!lesson.valid) }
        case .review:
            if lesson.review == nil { Button("배송비 계산하기") { Task { await lesson.check() } } }
            else { Button("처음으로") { restoring = true } }
        }
    }
}

struct Details: View {
    @ObservedObject var lesson: Lesson
    let kind: Detail
    @Environment(\.dismiss) var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text(kind.rawValue).font(.title2.bold())
                Spacer()
                Button("닫기") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            switch kind {
            case .settings:
                SecureField("AI_API_KEY", text: $lesson.key).textFieldStyle(.roundedBorder)
                Text("터미널 환경변수를 먼저 읽어요. 여기서 입력한 키는 앱을 닫으면 사라져요.").note()
                Text("이번 실습에서 API 요청 시도 \(lesson.attempts)회").chip(ocean)
            case .input:
                Text("커밋 요청에 들어갈 말과 가린 코드").font(.headline)
                textBox((lesson.sample.prompt ?? "") + "\n\n" + (lesson.sample.content ?? ""))
            case .terminal:
                Text("Demo.command를 실행한 터미널에서도 같은 결과를 볼 수 있어요.").note()
                textBox(lesson.log)
            case .errors:
                Group {
                    Text("수정하지 않았을 때").font(.headline)
                    Text(lesson.cleanSeen ? "변경 사항이 없습니다 · 요청 0회" : "처음으로 돌아가 원래 금액으로 복원하면 확인할 수 있어요.")
                    Text("키를 빼고 실행했을 때").font(.headline)
                    Text(lesson.review?.missing ?? "배송비 계산하기를 누르면 키 없이도 실행해 봐요.")
                    Text("API가 답하지 않을 때").font(.headline)
                    Text(lesson.lastFailure.isEmpty ? "인증이 실패하면 키를, 연결이 끊기면 인터넷을 확인하세요." : lesson.lastFailure)
                    HStack {
                        Button("인증 오류 직접 보기") { Task { await lesson.testConnection() } }.disabled(!lesson.ready)
                        Text(lesson.ready ? "키와 코드를 빼고 빈 요청을 한 번 보내요." : lesson.busy).note()
                    }
                }
            }
        }.padding(26).frame(width: kind == .settings ? 520 : 740)
    }

    private func textBox(_ value: String) -> some View {
        ScrollView {
            Text(verbatim: value).font(.system(size: 14, design: .monospaced))
                .textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                .padding(15).foregroundStyle(.white)
        }.frame(height: 380).background(ink, in: RoundedRectangle(cornerRadius: 12))
    }
}
