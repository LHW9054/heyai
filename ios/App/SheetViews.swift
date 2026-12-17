import SwiftUI

/// AI 요청문 — 복사하거나 공유 시트로 쓰는 AI 앱에 바로 보내기
struct PromptView: View {
    let notes: [Note]
    let onDone: (Set<UUID>) -> Void
    @State private var text = ""
    @State private var copied = false
    @AppStorage("answerStyle") private var style = AnswerStyle.normal
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Picker("답 길이", selection: $style) {
                    ForEach(AnswerStyle.allCases, id: \.self) { Text($0.label) }
                }
                .pickerStyle(.segmented)
                .onChange(of: style) { text = Store.shared.buildPrompt(notes, style: style); copied = false }
                TextEditor(text: $text)
                    .font(.system(.callout, design: .monospaced))
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .background(Color.bg, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.line))

                HStack(spacing: 10) {
                    Button {
                        UIPasteboard.general.string = text
                        copied = true
                    } label: {
                        Label(copied ? "복사했어요" : "복사하기", systemImage: copied ? "checkmark" : "doc.on.doc")
                            .fontWeight(.bold).frame(maxWidth: .infinity).padding(.vertical, 12)
                            .background(Color.accent, in: RoundedRectangle(cornerRadius: 12))
                            .foregroundStyle(.black)
                    }
                    ShareLink(item: text) {
                        Label("보내기", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity).padding(.vertical, 12)
                            .background(Color.card, in: RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.line))
                    }
                }
                Button {
                    onDone(Set(notes.map(\.id)))
                    dismiss()
                } label: {
                    Text("보낸 걸로 표시").frame(maxWidth: .infinity).padding(.vertical, 12)
                        .background(Color.card, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.line))
                }
            }
            .padding(16)
            .background(Color.card.ignoresSafeArea())
            .navigationTitle("쓰는 AI 에 붙여넣기")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("닫기") { dismiss() } } }
            .tint(.accent)
        }
        .onAppear { text = Store.shared.buildPrompt(notes, style: style) }
    }
}

/// 받은 답 적기 — AI 가 알려 준 것 중 남기고 싶은 부분
struct AnswerView: View {
    let note: Note
    let onSave: (Note) -> Void
    @State private var text = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text(note.text).font(.callout).foregroundStyle(Color.dim)
                TextEditor(text: $text)
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .background(Color.bg, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.line))
            }
            .padding(16)
            .background(Color.card.ignoresSafeArea())
            .navigationTitle("받은 답")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("닫기") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") {
                        var n = note
                        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
                        n.answer = t.isEmpty ? nil : t
                        onSave(n)
                        dismiss()
                    }.fontWeight(.bold)
                }
            }
            .tint(.accent)
        }
        .onAppear { text = note.answer ?? "" }
    }
}

/// 이번 주 돌아보기 — 날마다 몇 개 떠올렸는지
struct WeekView: View {
    let stats: WeekStats
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let top = max(1, stats.days.map(\.count).max() ?? 1)
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                Text(stats.total == 0 ? "7일 동안 남긴 것이 없어요." : "7일 동안 \(stats.total)개 떠올렸고, \(stats.done)개를 AI 에게 물어봤어요.")
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(stats.days) { d in
                        VStack(spacing: 6) {
                            Text(d.count == 0 ? " " : "\(d.count)").font(.callout.bold())
                            ZStack(alignment: .bottom) {
                                Capsule().fill(Color.bg)
                                Capsule().fill(Color.accent).frame(height: 110 * CGFloat(d.count) / CGFloat(top))
                            }
                            .frame(width: 24, height: 110)
                            Text(d.label).font(.caption).foregroundStyle(Color.dim)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(d.label) \(d.count)개")
                    }
                }
                HStack(spacing: 8) {
                    ForEach(stats.kinds.filter { $0.1 > 0 }, id: \.0) { kind, count in
                        Text("\(kind.label) \(count)").font(.callout)
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .foregroundStyle(kind.color)
                            .overlay(Capsule().stroke(kind.color.opacity(0.4)))
                    }
                }
                Spacer()
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.card.ignoresSafeArea())
            .navigationTitle("이번 주 돌아보기")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("닫기") { dismiss() } } }
            .tint(.accent)
        }
    }
}

/// 설정 — 프로젝트 이름·알아들을 말, 백업
struct SettingsView: View {
    @State private var projects = Store.shared.projectsText
    @Environment(\.dismiss) private var dismiss

    private var backupText: String {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted]
        enc.dateEncodingStrategy = .iso8601
        return String(data: (try? enc.encode(Store.shared.notes)) ?? Data(), encoding: .utf8) ?? "[]"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextEditor(text: $projects)
                        .font(.system(.callout, design: .monospaced))
                        .frame(minHeight: 150)
                } header: {
                    Text("프로젝트")
                } footer: {
                    Text("한 줄에 하나씩 `이름: 알아들을 말, 말`\n맨 아래 줄은 아무 데도 안 맞을 때 쓰는 기본값이에요.")
                }
                Section {
                    ShareLink(item: backupText, preview: SharePreview("hey ai 백업")) {
                        Label("백업 보내기 (파일·메모·메일)", systemImage: "externaldrive")
                    }
                } footer: {
                    Text("기록은 이 아이폰 안에만 저장돼요. 앱을 지우면 같이 사라지니 가끔 백업해두세요.")
                }
                Section("이렇게 쓰면 더 빨라요") {
                    Label("Siri: \"hey ai 기록\" → 말하면 앱 안 열고 저장", systemImage: "waveform")
                    Label("동작 버튼·뒷면 탭에 \"hey ai 로 말하기\" 연결", systemImage: "hand.tap")
                    Label("단축어 앱에서 홈 화면·잠금 화면에 추가", systemImage: "square.grid.2x2")
                }
                .font(.callout)
            }
            .scrollContentBackground(.hidden)
            .background(Color.bg)
            .navigationTitle("설정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("닫기") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") { Store.shared.setProjects(projects); dismiss() }.fontWeight(.bold)
                }
            }
            .tint(.accent)
        }
    }
}
