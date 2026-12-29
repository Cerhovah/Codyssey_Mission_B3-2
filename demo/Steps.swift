import AppKit
import SwiftUI

private func won(_ n: Int) -> String {
    n.formatted(.number.locale(Locale(identifier: "ko_KR"))) + "원"
}

struct EditStep: View {
    @ObservedObject var lesson: Lesson

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 14) {
                Image(systemName: "basket.fill").font(.title).foregroundStyle(rust)
                Text("내 장바구니").font(.headline)
                Text("운동화 한 켤레").note()
                Text("25,000원").font(.title2.bold())
                Spacer()
                Text("demo/delivery.py").font(.system(.body, design: .monospaced)).foregroundStyle(muted)
                Button { Task { await lesson.load() } } label: { Label("다시 읽기", systemImage: "arrow.clockwise") }
                    .disabled(!lesson.ready)
            }.padding(.horizontal, 20).frame(height: 56).box()
            HStack(spacing: 14) {
                receipt(false)
                Image(systemName: "arrow.right").font(.system(size: 28, weight: .bold)).foregroundStyle(ocean)
                receipt(true)
            }
            HStack(spacing: 18) {
                Label("Git이 찾은 변화", systemImage: "arrow.triangle.branch").font(.headline)
                Divider().frame(height: 23)
                if lesson.sample.changed {
                    ForEach(lesson.sample.changes, id: \.self) { line in
                        Text(verbatim: line).font(.system(size: 15, weight: .medium, design: .monospaced))
                            .foregroundStyle(line.hasPrefix("+") ? mint : rust)
                    }
                } else {
                    Text(lesson.sample.current == nil ? "파일 확인 중" : "변경 사항이 없습니다").note()
                }
                Spacer()
                Text("외부 전송 없음").chip(mint)
            }.padding(.horizontal, 20).frame(height: 58).box()
        }
    }

    private func receipt(_ editing: Bool) -> some View {
        let n = (editing ? Int(lesson.price) : lesson.sample.before) ?? 0
        let good = (1...9999999).contains(n)
        let free = good && n <= 25000
        let color = editing ? ocean : muted
        return VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text(editing ? (lesson.changed ? "저장한 코드" : "여기서 고쳐 보세요") : "고치기 전")
                    .font(.system(size: 18, weight: .bold))
                Spacer()
                Image(systemName: editing ? "pencil" : "lock").foregroundStyle(color)
            }
            HStack(spacing: 8) {
                Text("무료배송_기준 =")
                if editing {
                    TextField("20000", text: $lesson.price)
                        .textFieldStyle(.plain).multilineTextAlignment(.center)
                        .padding(.vertical, 6).frame(width: 130)
                        .background(.white, in: RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(ocean, lineWidth: 2))
                        .disabled(!lesson.ready)
                        .onSubmit { if lesson.ready { Task { await lesson.load(save: true) } } }
                } else { Text(String(n)) }
            }.font(.system(size: 21, weight: .semibold, design: .monospaced))
                .foregroundStyle(color).frame(maxWidth: .infinity, minHeight: 60)
                .background(color.opacity(0.065), in: RoundedRectangle(cornerRadius: 12))
            Text(good ? "\(won(n))부터 무료배송" : "1~9999999 사이의 숫자를 입력하세요.").note()
            Spacer(minLength: 0)
            Divider()
            HStack(spacing: 13) {
                Image(systemName: "box.truck.fill").font(.system(size: 27))
                    .foregroundStyle(free ? mint : muted)
                Text(editing && !lesson.changed ? "예상 배송비" : "배송비").font(.title3.bold())
                Spacer()
                Text(!good ? "—" : free ? "0원" : "3,000원").font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(free ? mint : ink)
            }
        }.padding(22).frame(maxWidth: .infinity, maxHeight: .infinity).box()
    }
}

struct InputStep: View {
    @ObservedObject var lesson: Lesson
    let inspect: () -> Void
    var body: some View {
        VStack(spacing: 18) {
            HStack(spacing: 14) {
                patch(false)
                Image(systemName: lesson.approved ? "arrow.right" : "lock.fill").font(.title).foregroundStyle(ocean)
                patch(true)
            }
            HStack(spacing: 14) {
                node("text.bubble", "부탁할 말", "커밋과 PR을 쉽게 써 줘", ocean)
                Image(systemName: "plus")
                node("doc.text", "바꾼 코드", lesson.approved ? "이메일과 키를 가렸어요" : "가릴 정보가 있어요", lesson.approved ? mint : rust)
                Image(systemName: "arrow.right")
                node("paperplane", "AI에게 보낼 내용", lesson.approved ? "전송 준비 끝" : "아직 보내지 않았어요", ocean)
                if lesson.approved { Button("자세히 보기", action: inspect) }
            }.font(.headline).padding(18).box()
        }
    }
    private func node(_ icon: String, _ title: String, _ caption: String, _ color: Color) -> some View {
        HStack(spacing: 11) {
            Image(systemName: icon).font(.title2).foregroundStyle(color)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                Text(caption).font(.system(size: 13)).foregroundStyle(muted)
            }
        }.frame(maxWidth: .infinity)
    }
    private func patch(_ safe: Bool) -> some View {
        let rows = safe ? (lesson.sample.safe ?? []) :
            (lesson.sample.diff ?? "").components(separatedBy: "\n").drop(while: { !$0.hasPrefix("@@") }).dropFirst().map { $0 }
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(safe ? "AI가 읽을 코드" : "Git이 찾은 코드").font(.title3.bold())
                Spacer()
                let masked = lesson.sample.safe?.filter { $0.contains("[가림]") }.count ?? 0
                Text(safe ? (lesson.approved ? "\(masked)줄 가림" : "전송 전") : "git diff").chip(safe ? mint : ocean)
            }
            if safe && !lesson.approved {
                VStack(spacing: 12) {
                    Image(systemName: "eye.slash").font(.system(size: 37)).foregroundStyle(mint)
                    Text("이메일과 키를 먼저 가려요.").font(.headline)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(rows.indices, id: \.self) { i in
                            let line = rows[i]
                            let privateLine = line.contains("shop@") || line.contains("API_KEY")
                            let color = privateLine || line.hasPrefix("-") ? rust :
                                line.hasPrefix("+") || line.contains("[가림]") ? mint : muted
                            if !line.trimmingCharacters(in: .whitespaces).isEmpty {
                                Text(verbatim: line).font(.system(size: 14, weight: .medium, design: .monospaced))
                                    .textSelection(.enabled).foregroundStyle(color).padding(6)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(color.opacity(color == muted ? 0 : 0.08), in: RoundedRectangle(cornerRadius: 5))
                            }
                        }
                    }
                }
            }
        }.padding(18).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).box()
    }
}

struct WriteStep: View {
    @ObservedObject var lesson: Lesson
    var body: some View {
        VStack(spacing: 15) {
            if lesson.original == nil && lesson.needsKey {
                HStack {
                    Label("OpenAI 키", systemImage: "key").font(.headline)
                    SecureField("키를 붙여 넣으세요", text: $lesson.key).textFieldStyle(.roundedBorder).disabled(!lesson.ready)
                    Text("이 창에서만 사용해요").note()
                }.padding(17).box()
            } else {
                changeLine(lesson.sample)
            }
            HStack(spacing: 18) {
                DraftView(label: "커밋 메시지", icon: "arrow.triangle.branch", color: ocean,
                          text: lesson.commit, isCommit: true, empty: "무엇을 고쳤는지 한 줄로 남겨요.")
                DraftView(label: "PR 설명", icon: "person.2.fill", color: mint,
                          text: lesson.original?.pr ?? "", empty: "동료에게 이유와 확인 방법을 알려요.")
            }
        }
    }
}

private func changeLine(_ sample: Reply) -> some View {
    HStack(spacing: 16) {
        Image(systemName: "box.truck.fill").foregroundStyle(mint)
        Text("무료배송 기준")
        Text(won(sample.before ?? 0)).foregroundStyle(muted)
        Image(systemName: "arrow.right").foregroundStyle(muted)
        Text(won(sample.current ?? 0)).foregroundStyle(mint)
    }.font(.system(size: 18, weight: .bold)).frame(maxWidth: .infinity).frame(height: 54).box()
}

struct DraftView: View {
    let label: String
    let icon: String
    let color: Color
    let text: String
    var isCommit = false
    var empty = ""
    var error: String?
    var baseline: String?
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(label, systemImage: icon).font(.system(size: 17, weight: .bold)).foregroundStyle(color)
                Spacer()
                if !text.isEmpty {
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(text, forType: .string)
                        copied = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
                    } label: {
                        Label(copied ? "복사됨" : "복사", systemImage: copied ? "checkmark" : "doc.on.doc")
                    }.buttonStyle(.plain).foregroundStyle(muted)
                }
            }
            Divider()
            if text.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: error == nil ? icon : "exclamationmark.triangle")
                        .font(.system(size: 32)).foregroundStyle(error == nil ? color : rust)
                    Text(error ?? empty).font(.system(size: 16, weight: .medium))
                        .multilineTextAlignment(.center).foregroundStyle(muted)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                let lines = text.components(separatedBy: "\n").filter { !$0.isEmpty }
                ScrollView {
                    VStack(alignment: .leading, spacing: 9) {
                        ForEach(lines.indices, id: \.self) { i in
                            let line = lines[i]
                            let heading = ["## Why": "왜 바꿨나요?   Why", "## What": "무엇을 바꿨나요?   What",
                                           "## How to Test": "어떻게 확인하나요?   How to Test"][line]
                            let changed = baseline.map { !$0.components(separatedBy: "\n").contains(line) } ?? false
                            Text(verbatim: heading ?? line)
                                .font(.system(size: i == 0 ? 19 : 15, weight: heading != nil || i == 0 ? .bold : .regular))
                                .foregroundStyle(heading == nil ? ink : color)
                                .fixedSize(horizontal: false, vertical: true).lineSpacing(3)
                                .background(changed ? mint.opacity(0.10) : .clear)
                                .padding(.top, heading == nil ? 0 : 4)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled)
                }
                HStack {
                    Text("제목 \(lines.first?.unicodeScalars.count ?? 0) / \(isCommit ? 72 : 80)자")
                    Spacer()
                    Text(isCommit ? "50자 이내 권장" : "전체 \(text.count)자")
                }.foregroundStyle(muted).font(.system(size: 13))
            }
        }.padding(19).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).box()
    }
}

struct CompareStep: View {
    @ObservedObject var lesson: Lesson
    var body: some View {
        VStack(spacing: 15) {
            HStack(spacing: 19) {
                Picker("바꿀 것", selection: $lesson.changeLength) {
                    Text("표현 바꾸기").tag(false)
                    Text("길이 바꾸기").tag(true)
                }.labelsHidden().pickerStyle(.segmented).frame(width: 225)
                Divider().frame(height: 38)
                if lesson.changeLength {
                    Text("글의 한도 · max-tokens").font(.headline)
                    TextField("800", text: $lesson.tokens).frame(width: 92).font(.title3.monospacedDigit())
                    ForEach([64, 250, 1200], id: \.self) { n in Button(String(n)) { lesson.tokens = String(n) } }
                    Spacer()
                    Text("너무 작으면 잘려요").note()
                } else {
                    Text("표현의 다양성 · temperature").font(.headline)
                    Text("비슷하게").note()
                    Slider(value: $lesson.temperature, in: 0...2, step: 0.1)
                    Text("다양하게").note()
                    Text(String(format: "%.1f", lesson.temperature)).font(.title2.bold().monospacedDigit()).foregroundStyle(ocean)
                }
            }.disabled(!lesson.ready).padding(.horizontal, 18).frame(height: 66).box()
            HStack(spacing: 16) {
                DraftView(label: "처음  ·  " + Settings().label, icon: "doc.text", color: ocean,
                          text: lesson.original?.pr ?? "")
                DraftView(label: (lesson.used == nil ? "새 설정" : "다시 쓴 글") + "  ·  " + (lesson.used ?? lesson.options).label,
                          icon: "sparkles", color: mint, text: lesson.result?.pr ?? "",
                          empty: "같은 코드를 두고 설정 하나만 바꿔요.", error: lesson.result?.error, baseline: lesson.original?.pr)
            }
        }
    }
}

struct ReviewStep: View {
    @ObservedObject var lesson: Lesson
    let errors: () -> Void
    var body: some View {
        VStack(spacing: 15) {
            changeLine(lesson.sample)
            HStack(spacing: 16) {
                DraftView(label: "AI가 쓴 글", icon: "doc.text", color: ocean, text: lesson.original?.pr ?? lesson.commit,
                          empty: "아직 받은 글이 없어요. 3단계에서 먼저 요청하세요.")
                VStack(alignment: .leading, spacing: 14) {
                    Label("실제 주문 결과", systemImage: "basket.fill").font(.title3.bold()).foregroundStyle(mint)
                    Divider()
                    if let checks = lesson.review?.checks {
                        ForEach(checks.indices, id: \.self) { i in
                            Text(checks[i]).font(.system(size: 17, weight: .semibold, design: .rounded))
                                .foregroundStyle(i == 0 ? mint : ink)
                        }
                        Text("기준보다 1원 적을 때와 딱 맞을 때도 글과 같나요?").note()
                    } else {
                        Spacer()
                        Text("25,000원짜리 운동화를 주문해 봐요.").font(.title3.weight(.medium))
                            .frame(maxWidth: .infinity)
                    }
                    Spacer()
                }.padding(19).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).box()
            }
            HStack(spacing: 22) {
                Button("보내지 못하면?", action: errors)
                Spacer()
                Link("이전 미션 PR #3 ↗", destination: URL(string: "https://github.com/Cerhovah/Codyssey_Mission_B2-1/pull/3")!)
                Link("보너스 과제 증빙 ↗", destination: URL(string: "https://github.com/Cerhovah/Codyssey_Mission_B3-2/blob/main/docs/evidence.md")!)
            }.buttonStyle(.plain).foregroundStyle(ocean).font(.headline)
        }
    }
}
