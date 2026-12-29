import SwiftUI

enum Concept: Int, Identifiable, CaseIterable {
    case git, safety, model, review
    var id: Int { rawValue }
    var icon: String { ["arrow.triangle.branch", "shield.lefthalf.filled", "sparkles", "checkmark.seal"][id] }
    var color: Color { [blue, teal, violet, blue][id] }
    var title: String { ["바뀐 파일", "민감정보 가리기", "AI가 쓰기", "결과 확인"][id] }
    var questions: String { ["1-4 · 2-1", "4-2 · 4-3", "2-2 · 3-1 · 3-2 · 3-3", "1-5 · 1-7 · 3-4 · 4-1"][id] }
    var question: String {
        ["어떤 변경이 다음 커밋에 들어갈까?", "무엇을 걸러서 보낼까?",
         "요청 하나로 두 초안을 어떻게 만들까?", "어떤 결과를 신뢰할 수 있을까?"][id]
    }
}

struct Pipeline: View {
    @ObservedObject var lab: Lab
    @Binding var selected: Concept?
    var body: some View {
        HStack(spacing: 9) {
            ForEach(Concept.allCases) { topic in
                if topic != .git {
                    Image(systemName: "arrow.right").font(.title3.weight(.semibold)).foregroundStyle(outline)
                }
                Button { selected = topic } label: {
                    HStack(spacing: 12) {
                        Image(systemName: topic.icon).font(.system(size: 21, weight: .medium))
                            .foregroundStyle(topic.color).frame(width: 44, height: 44)
                            .background(topic.color.opacity(0.09), in: Circle())
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 6) {
                                Text(topic.title).font(.system(size: 16, weight: .bold))
                                Image(systemName: "info.circle").foregroundStyle(dim).font(.caption)
                            }
                            Text(status(topic)).foregroundStyle(dim).lineLimit(1).minimumScaleFactor(0.75)
                        }
                    }.frame(maxWidth: .infinity, alignment: .center).contentShape(Rectangle())
                }.buttonStyle(.plain).help(topic.question)
            }
        }.padding(.horizontal, 12).frame(height: 80).panel()
    }

    private func status(_ topic: Concept) -> String {
        switch topic {
        case .git: return "\(lab.scope) · \(lab.snapshot?.files.count ?? 0)파일"
        case .safety: return "가림 \(lab.snapshot?.masks ?? 0)건 · \(lab.snapshot?.lines.count ?? 0)줄"
        case .model: return lab.busy ? "생성 중…" : lab.live ? "gpt-5.4-mini" : "API 키 대기"
        case .review: return lab.last?.response.error != nil ? "검증 중단" : "커밋 + PR"
        }
    }
}

// 한 입력이 두 경로로 갈라지는 실제 선택 규칙을 그린다.
struct Branch: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: 0))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.midY))
        for x in [rect.width * 0.25, rect.width * 0.75] {
            p.move(to: CGPoint(x: rect.midX, y: rect.midY))
            p.addLine(to: CGPoint(x: x, y: rect.midY))
            p.addLine(to: CGPoint(x: x, y: rect.maxY))
            p.addLines([CGPoint(x: x - 4, y: rect.maxY - 5), CGPoint(x: x, y: rect.maxY),
                        CGPoint(x: x + 4, y: rect.maxY - 5)])
        }
        return p
    }
}

struct Diagram: View {
    @ObservedObject var lab: Lab
    @State var topic: Concept
    @Environment(\.dismiss) var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                ForEach(Concept.allCases) { section in
                    Button(section.title) { topic = section }
                        .buttonStyle(ActionStyle(filled: topic == section))
                }
                Spacer()
                Button("닫기") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            HStack {
                Text(topic.question).font(.title2.bold())
                Spacer()
                Text(topic.questions).tagStyle(topic.color)
            }
            VStack(spacing: 0) {
                switch topic {
                case .git:
                    node("git status  ·  바뀐 파일 찾기", "folder")
                    arrow
                    node("스테이징한 변경이 있는가?", "diamond", blue)
                    split("있음  ·  git diff --cached", "없음  ·  git diff",
                          lab.scope == "스테이징" ? teal : dim, lab.scope == "작업 폴더" ? teal : dim)
                    note("미추적 파일은 본문 제외   ·   현재 선택  \(lab.scope)")
                case .safety:
                    node("선택한 파일  →  보호 파일 · 바이너리 제외", "doc.badge.minus", teal)
                    arrow
                    node("키 · 이메일 · 전화번호  →  [가림]", "eye.slash", teal)
                    arrow
                    node("10파일   /   총 200줄   /   요청 24,000자", "line.3.horizontal.decrease.circle", teal)
                    note("포함 \(lab.snapshot?.files.count ?? 0)파일 · \(lab.snapshot?.lines.count ?? 0)줄   /   diff 가림 \(lab.snapshot?.masks ?? 0)건")
                case .model:
                    HStack {
                        node("어떤 글을 쓸지 알려 주기", "list.bullet", blue)
                        node("가린 뒤 남은 코드 변경", "doc.text", teal)
                    }
                    arrow
                    node("두 가지를 묶어서 AI에 한 번 보내기", "lock", violet)
                    split("commit  ·  제목 + 본문", "pr  ·  제목 + 본문", teal, violet)
                    note("temperature  \(String(format: "%.1f", lab.settings.temperature))   →   표현 다양성      |      max-tokens  \(lab.settings.tokens)   →   생성 상한")
                case .review:
                    node("AI 답변 받기  →  제목 길이와 항목 확인", "checklist", violet)
                    split("통과  ·  두 초안 함께 표시", "실패  ·  출력 중단", teal, caution)
                    arrow
                    node("사람  ·  diff 대조와 테스트 실행", "person.crop.circle", blue)
                    note("main.py --help   →   --max-lines 기본값이 100인지 확인")
                }
            }.frame(maxWidth: .infinity).padding(18).background(paper, in: RoundedRectangle(cornerRadius: 16))
            Text("현재 Git 분석 기록").font(.headline)
            ScrollView {
                Text(verbatim: lab.log).font(.system(size: 13, design: .monospaced)).textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }.frame(height: 100)
        }.padding(24).frame(width: 730).background(Color.white)
    }
    private var arrow: some View {
        Image(systemName: "arrow.down").font(.headline).frame(height: 30).foregroundStyle(dim)
    }
    private func node(_ label: String, _ icon: String, _ color: Color = dim) -> some View {
        Label(label, systemImage: icon).font(.system(size: 15, weight: .semibold))
            .foregroundStyle(color).frame(maxWidth: .infinity).frame(height: 44)
            .background(.white, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(color.opacity(0.45)))
    }
    @ViewBuilder private func split(_ left: String, _ right: String, _ c1: Color, _ c2: Color) -> some View {
        Branch().stroke(dim, lineWidth: 1.5).frame(height: 38)
        HStack {
            node(left, "circle.fill", c1)
            node(right, "circle.fill", c2)
        }
    }
    private func note(_ label: String) -> some View {
        Text(label).font(.headline).foregroundStyle(dim).padding(.top, 16)
    }
}

struct Guide: View {
    @ObservedObject var lab: Lab
    @Environment(\.dismiss) var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text("한 줄에서 PR까지").font(.title.bold())
                Spacer()
                Button("닫기") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            row("1", "API 키 입력 → 수동 연결", "한 번 연결하면 시연 목록에서도 같은 키를 사용합니다.")
            row("2", "한 줄 수정  ·  200 → 100", "main.py의 --max-lines는 AI가 읽을 코드의 줄 수입니다.")
            row("3", "A 생성", "Git이 찾은 한 줄을 보고 커밋과 PR을 한 번에 요청합니다.")
            row("4", "온도 0.9 → B 생성", "왼쪽 글을 그대로 두고 오른쪽 글의 표현을 비교합니다.")
            row("5", "한도 250 → B 생성", "온도는 A로 되돌리고 AI가 쓸 수 있는 분량만 바꿉니다.")
            row("6", "시연 목록", "명령어와 실제 출력을 하나씩 보려면 상단 시연 목록을 누르세요.")
        }.padding(28).frame(width: 600)
    }
    private func row(_ n: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Text(n).font(.headline).foregroundStyle(blue).frame(width: 30, height: 30)
                .background(blue.opacity(0.09), in: Circle())
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.system(size: 16, weight: .bold))
                Text(detail).foregroundStyle(dim).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
