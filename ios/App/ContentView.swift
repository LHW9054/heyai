import SwiftUI

extension Color {
    static let bg = Color(red: 0.059, green: 0.059, blue: 0.078)
    static let card = Color(red: 0.102, green: 0.102, blue: 0.133)
    static let line = Color(red: 0.165, green: 0.165, blue: 0.208)
    static let dim = Color(red: 0.54, green: 0.54, blue: 0.6)
    static let accent = Color(red: 1, green: 0.478, blue: 0.27)
    static let accent2 = Color(red: 1, green: 0.7, blue: 0.54)
}

extension Kind {
    var color: Color {
        switch self {
        case .todo: Color(red: 0.38, green: 0.65, blue: 0.98)
        case .question: Color(red: 0.29, green: 0.87, blue: 0.5)
        case .review: Color(red: 0.98, green: 0.75, blue: 0.14)
        case .idea: Color(red: 0.65, green: 0.55, blue: 0.98)
        }
    }
}

struct ContentView: View {
    private var store = Store.shared
    @State private var speech = Speech()
    @State private var typed = ""
    @State private var filter = "all"
    @State private var selected = Set<UUID>()
    @State private var showPrompt = false
    @State private var showSettings = false
    @State private var showWeek = false
    @State private var query = ""
    @State private var answering: Note?
    @State private var editing: Note?
    @State private var editText = ""
    @State private var toast: String?
    @State private var savedCount = 0
    @FocusState private var typing: Bool
    @Environment(\.scenePhase) private var phase

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.bg.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 0) {
                    header
                    capture
                    if store.notes.count >= 3 || !query.isEmpty { searchField }
                    filters
                    list
                }
                .padding(.bottom, 100)
            }
            .scrollDismissesKeyboard(.interactively)
            if !sendable.isEmpty { sendBar }
            if let toast { toastView(toast) }
        }
        .sensoryFeedback(.success, trigger: savedCount)
        .sheet(isPresented: $showPrompt) {
            PromptView(notes: toSend) { ids in
                store.markDone(ids)
                selected.removeAll()
                show("\(ids.count)개 보낸 걸로 표시")
            }
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(isPresented: $showWeek) { WeekView(stats: store.weekStats()).presentationDetents([.medium]) }
        .sheet(item: $answering) { AnswerView(note: $0) { store.update($0); show($0.answer == nil ? "답을 지웠어요" : "답을 저장했어요") } }
        .alert("고치기", isPresented: Binding(get: { editing != nil }, set: { if !$0 { editing = nil } })) {
            TextField("내용", text: $editText, axis: .vertical)
            Button("저장") {
                if var n = editing, !editText.trimmingCharacters(in: .whitespaces).isEmpty {
                    n.text = editText.trimmingCharacters(in: .whitespacesAndNewlines)
                    store.update(n)
                }
                editing = nil
            }
            Button("취소", role: .cancel) { editing = nil }
        }
        .onAppear {
            speech.onFinish = { save($0) }
            listenIfPending()
        }
        .onChange(of: store.pendingListen) { listenIfPending() }
        .onChange(of: phase) { if phase == .active { listenIfPending() } }
        .onChange(of: speech.error) { if let e = speech.error { show(e) } }
    }

    // MARK: 위
    private var header: some View {
        HStack {
            (Text("hey ").fontWeight(.medium) + Text("ai").fontWeight(.bold).foregroundColor(.accent))
                .font(.system(size: 24))
            Spacer()
            Button { showWeek = true } label: {
                Image(systemName: "chart.bar").font(.title3).foregroundStyle(Color.dim)
            }
            .accessibilityLabel("이번 주 돌아보기")
            .padding(.trailing, 14)
            Button { showSettings = true } label: {
                Image(systemName: "gearshape").font(.title3).foregroundStyle(Color.dim)
            }
            .accessibilityLabel("설정")
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    // MARK: 말하기
    private var capture: some View {
        VStack(spacing: 16) {
            Text(speech.listening ? "듣고 있어요… 멈추면 저장돼요" : "눌러서 말하기")
                .font(.subheadline).foregroundStyle(Color.dim)
                .padding(.top, 14)

            Button { typing = false; speech.toggle() } label: {
                ZStack {
                    if speech.listening {
                        PulseRing()
                    }
                    Circle()
                        .fill(RadialGradient(
                            colors: speech.listening ? [Color(red: 1, green: 0.6, blue: 0.6), Color(red: 1, green: 0.3, blue: 0.3)] : [.accent2, .accent],
                            center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: 110))
                        .shadow(color: (speech.listening ? Color.red : Color.accent).opacity(0.45), radius: 24, y: 10)
                    Image(systemName: speech.listening ? "waveform" : "mic.fill")
                        .font(.system(size: 54, weight: .semibold))
                        .foregroundStyle(Color(red: 0.1, green: 0.05, blue: 0.02))
                        .symbolEffect(.variableColor.iterative, isActive: speech.listening)
                }
                .frame(width: 170, height: 170)
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel(speech.listening ? "그만 듣고 저장" : "말하기")

            Text(speech.text.isEmpty ? " " : speech.text)
                .font(.title3)
                .multilineTextAlignment(.center)
                .frame(minHeight: 50)
                .padding(.horizontal, 20)
                .animation(.default, value: speech.text)

            HStack(spacing: 8) {
                TextField("", text: $typed, prompt: Text("또는 대충 쓰기 · 궁금한 것도 OK").foregroundColor(.dim), axis: .vertical)
                    .lineLimit(1...4)
                    .focused($typing)
                    .submitLabel(.done)
                    .onSubmit { saveTyped() }
                    .padding(.horizontal, 14).padding(.vertical, 12)
                    .background(Color.card, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(typing ? Color.accent : Color.line))
                if !typed.isEmpty {
                    Button(action: saveTyped) {
                        Image(systemName: "arrow.up").font(.headline)
                            .frame(width: 46, height: 46)
                            .background(Color.accent, in: RoundedRectangle(cornerRadius: 12))
                            .foregroundStyle(.black)
                    }
                }
            }
            .padding(.horizontal, 18)
        }
    }

    // MARK: 찾기
    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(Color.dim)
            TextField("", text: $query, prompt: Text("찾기 · 보낸 것과 받은 답까지").foregroundColor(.dim))
                .autocorrectionDisabled()
                .onChange(of: query) { selected.removeAll() }
            if !query.isEmpty {
                Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Color.dim) }
                    .accessibilityLabel("지우기")
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.line))
        .padding(.horizontal, 16).padding(.top, 20)
    }

    // MARK: 필터
    private var openNotes: [Note] { store.notes.filter { !$0.done } }

    private var chips: [(String, String)] {
        var c = [("all", "전부 \(openNotes.count)")]
        for k in Kind.allCases {
            let n = openNotes.filter { $0.kind == k }.count
            if n > 0 { c.append((k.rawValue, "\(k.label) \(n)")) }
        }
        for p in store.projects {
            let n = openNotes.filter { $0.project == p.name }.count
            if n > 0 { c.append(("#" + p.name, "#\(p.name) \(n)")) }
        }
        if store.notes.contains(where: \.done) { c.append(("done", "보낸 것")) }
        return c
    }

    private var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(chips, id: \.0) { value, label in
                    let on = value == currentFilter
                    Button { filter = value; selected.removeAll() } label: {
                        Text(label).font(.subheadline)
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .foregroundStyle(on ? .white : Color.dim)
                            .background(on ? Color.accent.opacity(0.15) : Color.card, in: Capsule())
                            .overlay(Capsule().stroke(on ? Color.accent : Color.line))
                    }
                }
            }
            .padding(.horizontal, 16)
        }
        .padding(.top, 22).padding(.bottom, 10)
    }

    private var currentFilter: String { chips.contains { $0.0 == filter } ? filter : "all" }

    private var visible: [Note] {
        let f = currentFilter
        let q = query.trimmingCharacters(in: .whitespaces)
        let found = store.notes.filter { n in
            if !q.isEmpty && !Store.matches(n, q) { return false }
            switch f {
            case "all": return q.isEmpty ? !n.done : true
            case "done": return n.done
            case let f where f.hasPrefix("#"): return !n.done && n.project == String(f.dropFirst())
            default: return !n.done && n.kind.rawValue == f
            }
        }
        return found.filter(\.starred) + found.filter { !$0.starred }
    }

    // MARK: 목록
    private var list: some View {
        LazyVStack(spacing: 8) {
            if visible.isEmpty {
                Text(query.isEmpty ? "아직 없어요. 떠오르면 바로 말해보세요 🎤" : "'\(query)' 는 없어요")
                    .foregroundStyle(Color.dim).padding(.top, 30)
            }
            ForEach(visible) { note in row(note) }
        }
        .padding(.horizontal, 14)
    }

    private func row(_ n: Note) -> some View {
        let sel = selected.contains(n.id)
        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: sel ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(sel ? Color.accent : Color.line)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 8) {
                Text(n.text).frame(maxWidth: .infinity, alignment: .leading)
                if let a = n.answer {
                    Text(a).font(.callout)
                        .padding(.leading, 12).padding(.vertical, 4)
                        .overlay(alignment: .leading) { Rectangle().fill(Kind.question.color).frame(width: 3) }
                }
                HStack(spacing: 6) {
                    tag(n.kind.label, n.kind.color) { var m = n; m.kind = n.kind.next; store.update(m) }
                    tag("#" + n.project, .accent2) { var m = n; m.project = store.nextProject(after: n.project); store.update(m) }
                    Text(Store.when(n.at)).font(.caption).foregroundStyle(Color.dim)
                    Spacer(minLength: 0)
                    Button { var m = n; m.star = n.starred ? nil : true; store.update(m) } label: {
                        Image(systemName: n.starred ? "star.fill" : "star").font(.callout)
                            .foregroundStyle(n.starred ? Kind.review.color : Color.dim)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(n.starred ? "중요 풀기" : "중요")
                }
            }
        }
        .padding(14)
        .background(sel ? Color.accent.opacity(0.08) : Color.card, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(sel ? Color.accent : Color.line))
        .opacity(n.done ? 0.5 : 1)
        .contentShape(Rectangle())
        .onTapGesture { if sel { selected.remove(n.id) } else { selected.insert(n.id) } }
        .contextMenu {
            Button { editText = n.text; editing = n } label: { Label("고치기", systemImage: "pencil") }
            Button { answering = n } label: { Label(n.answer == nil ? "받은 답 적기" : "받은 답 고치기", systemImage: "text.bubble") }
            Button { UIPasteboard.general.string = n.text; show("복사했어요") } label: { Label("이것만 복사", systemImage: "doc.on.doc") }
            Button(role: .destructive) { store.delete(n); selected.remove(n.id); show("지웠어요") } label: { Label("지우기", systemImage: "trash") }
        }
    }

    private func tag(_ text: String, _ color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text).font(.caption)
                .padding(.horizontal, 8).padding(.vertical, 2)
                .foregroundStyle(color)
                .overlay(Capsule().stroke(color.opacity(0.4)))
        }
        .buttonStyle(.plain)
    }

    // MARK: 아래 보내기 바
    private var sendable: [Note] { currentFilter == "done" ? [] : visible }
    private var toSend: [Note] { selected.isEmpty ? sendable : store.notes.filter { selected.contains($0.id) } }

    private var sendBar: some View {
        HStack {
            Text(selected.isEmpty ? "\(sendable.count)개 전부" : "\(selected.count)개 고름").foregroundStyle(Color.dim)
            Spacer()
            Button { showPrompt = true } label: {
                Text("AI 요청문 만들기").fontWeight(.bold)
                    .padding(.horizontal, 18).padding(.vertical, 12)
                    .background(Color.accent, in: RoundedRectangle(cornerRadius: 12))
                    .foregroundStyle(Color(red: 0.1, green: 0.05, blue: 0.02))
            }
        }
        .padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 4)
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) { Rectangle().fill(Color.line).frame(height: 1) }
    }

    private func toastView(_ text: String) -> some View {
        Text(text).fontWeight(.semibold)
            .padding(.horizontal, 18).padding(.vertical, 10)
            .background(.white, in: Capsule())
            .foregroundStyle(.black)
            .padding(.bottom, 90)
            .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    // MARK: 동작
    private func save(_ text: String) {
        guard let note = store.add(text) else { return }
        savedCount += 1
        show("\(note.kind.label) #\(note.project) 저장 ✓")
    }

    private func saveTyped() {
        save(typed)
        typed = ""
    }

    private func listenIfPending() {
        guard store.pendingListen, phase == .active else { return }
        store.pendingListen = false
        Task { try? await Task.sleep(for: .milliseconds(300)); await speech.start() }
    }

    private func show(_ text: String) {
        withAnimation { toast = text }
        Task {
            try? await Task.sleep(for: .seconds(1.8))
            withAnimation { if toast == text { toast = nil } }
        }
    }
}

private struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.94 : 1).animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

private struct PulseRing: View {
    @State private var go = false
    var body: some View {
        Circle().stroke(Color.red, lineWidth: 3)
            .scaleEffect(go ? 1.35 : 0.95)
            .opacity(go ? 0 : 0.9)
            .onAppear { withAnimation(.easeOut(duration: 1.2).repeatForever(autoreverses: false)) { go = true } }
    }
}
