import SwiftUI

enum Concept: Int, Identifiable, CaseIterable {
    case git, safety, model, review
    var id: Int { rawValue }
    var icon: String { ["arrow.triangle.branch", "shield.lefthalf.filled", "sparkles", "checkmark.seal"][id] }
    var color: Color { [blue, teal, violet, blue][id] }
    var title: String { ["Git 범위", "안전 필터", "AI 생성", "검증과 출력"][id] }
    var questions: String { ["Q1 · Q2 · Q3", "Q7 · Q9", "Q4 · Q5 · Q6", "Q8 · Q10"][id] }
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
        case .model: return lab.busy ? "생성 중…" : lab.live ? "gpt-5.4-mini" : "오프라인 연습"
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
                    node("git status  ·  파일명은 NUL로 구분", "folder")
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
                        node("developer  ·  규칙", "list.bullet", blue)
                        node("user  ·  정제된 diff", "doc.text", teal)
                    }
                    arrow
                    node("HTTPS   ·   Bearer 인증   ·   both 요청 1회", "lock", violet)
                    split("commit  ·  제목 + 본문", "pr  ·  제목 + 본문", teal, violet)
                    note("temperature  \(String(format: "%.1f", lab.settings.temperature))   →   표현 다양성      |      max-tokens  \(lab.settings.tokens)   →   생성 상한")
                case .review:
                    node("응답 완료  →  JSON 해석  →  제목 · 불릿 확인", "checklist", violet)
                    split("통과  ·  두 초안 함께 표시", "실패  ·  출력 중단", teal, caution)
                    arrow
                    node("사람  ·  diff 대조와 테스트 실행", "person.crop.circle", blue)
                    note("B2-1 사례   ·   ‘정상 거래 저장’   →   실제 확인  imported=1, skipped=0")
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
            row("1", "실습 사본 선택", "원본 main.py의 마지막 커밋을 복사한 임시 Git 저장소입니다.")
            row("2", "실제 AI를 쓰려면 ‘AI 미연결 · 키 입력’ 선택", "키 입력 → 저장 후 자동 생성 → 자동 전송 켜기. 요청마다 비용이 발생합니다.")
            row("3", "한 줄 수정  ·  200 → 100", "버튼을 누르거나 VS Code에서 --max-lines의 default=200을 default=100으로 바꾸고 ⌘S로 저장하세요.")
            row("4", "Git diff와 A 확인", "−200 / +100을 확인하세요. 수동 모드는 A 생성을 누릅니다. 상단의 네 단계는 각각 눌러서 구조도를 열 수 있습니다.")
            row("5", "온도 0.9 → B 생성 → 한도 64 → B 생성", "같은 diff에서 A와 B를 대조하세요. 두 번째 B는 이전 B를 교체합니다. 연습 모드는 정해진 예시를 보여 줍니다.")
            row("6", "마무리", "코드로 돌아가기 → 사본 복원. 창을 닫으면 임시 파일이 삭제됩니다.")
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
