import Foundation
import Observation

// 기록 하나
enum Kind: String, Codable, CaseIterable {
    case todo, question, review, idea
    var label: String {
        switch self { case .todo: "할 일"; case .question: "궁금"; case .review: "후기"; case .idea: "아이디어" }
    }
    var next: Kind { let all = Kind.allCases; return all[(all.firstIndex(of: self)! + 1) % all.count] }
}

struct Note: Codable, Identifiable, Equatable {
    var id = UUID()
    var text: String
    var kind: Kind
    var project: String
    var at = Date()
    var done = false
    // 나중에 더한 칸은 옵션으로: 예전 notes.json 도 그대로 읽힌다
    var star: Bool?
    var answer: String?
    var starred: Bool { star ?? false }
}

/// 요청문에 넣을 답 길이
enum AnswerStyle: String, CaseIterable {
    case normal, short, deep
    var label: String {
        switch self { case .normal: "보통"; case .short: "짧게"; case .deep: "자세히" }
    }
    var line: String? {
        switch self {
        case .normal: nil
        case .short: "답은 항목마다 세 줄 안으로 짧게 해줘."
        case .deep: "답은 예시와 이유까지 자세히 해줘."
        }
    }
}

/// 최근 7일 돌아보기
struct WeekStats {
    struct Day: Identifiable { let id: Int; let label: String; let count: Int }
    var days: [Day]
    var kinds: [(Kind, Int)]
    var total: Int
    var done: Int
}

struct Project: Hashable {
    var name: String
    var words: [String]
}

/// 모든 기록. 이 아이폰 안의 notes.json 에만 저장된다 (서버 없음).
@MainActor @Observable
final class Store {
    static let shared = Store()

    static let defaultProjects = """
    공부: 공부, 강의, 독서, 시험
    일: 회사, 회의, 업무, 코드
    일상:
    """

    private static let todoWords = ["해줘", "해 줘", "만들어", "고쳐", "추가", "바꿔", "넣어", "빼줘", "해야", "수정", "구현", "바꾸기", "만들기"]
    private static let questionWords = ["어떻게", "어케", "어떡", "왜 ", "왜그", "뭘까", "걸까", "는걸까", "인가", "일까", "뭐지", "뭐야", "궁금", "?", "알고 싶", "무슨 뜻", "뜻이"]
    private static let reviewWords = ["써봤", "해봤", "써보니", "해보니", "후기", "좋았", "불편", "안 돼", "안돼", "안됨", "별로", "버그", "느려", "이상해", "헷갈"]

    var notes: [Note] = []
    private(set) var projectsText: String
    var projects: [Project] { Self.parse(projectsText) }
    /// 단축어·Siri·heyai://go 로 열렸을 때 바로 듣기 시작
    var pendingListen = false

    private let fileURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("notes.json")

    private init() {
        projectsText = UserDefaults.standard.string(forKey: "projects") ?? Self.defaultProjects
        if let data = try? Data(contentsOf: fileURL),
           let list = try? JSONDecoder().decode([Note].self, from: data) {
            notes = list
        }
    }

    func save() {
        try? JSONEncoder().encode(notes).write(to: fileURL, options: [.atomic, .completeFileProtection])
    }

    @discardableResult
    func add(_ raw: String) -> Note? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        let note = Note(text: text, kind: guessKind(text), project: guessProject(text))
        notes.insert(note, at: 0)
        save()
        return note
    }

    func update(_ note: Note) {
        guard let i = notes.firstIndex(where: { $0.id == note.id }) else { return }
        notes[i] = note
        save()
    }

    func delete(_ note: Note) {
        notes.removeAll { $0.id == note.id }
        save()
    }

    func markDone(_ ids: Set<UUID>) {
        for i in notes.indices where ids.contains(notes[i].id) { notes[i].done = true }
        save()
    }

    func setProjects(_ text: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let ps = Self.parse(t)
        guard let last = ps.last else { return }
        projectsText = t
        UserDefaults.standard.set(t, forKey: "projects")
        let names = Set(ps.map(\.name))
        for i in notes.indices where !names.contains(notes[i].project) { notes[i].project = last.name }
        save()
    }

    func nextProject(after name: String) -> String {
        let ps = projects
        guard !ps.isEmpty else { return name }
        let i = ps.firstIndex { $0.name == name } ?? -1
        return ps[(i + 1) % ps.count].name
    }

    // MARK: 자동 분류
    func guessKind(_ text: String) -> Kind {
        if Self.reviewWords.contains(where: text.contains) { return .review }
        if Self.questionWords.contains(where: text.contains) { return .question }
        if Self.todoWords.contains(where: text.contains) { return .todo }
        return .idea
    }

    func guessProject(_ text: String) -> String {
        let t = text.lowercased()
        let ps = projects
        return ps.first { $0.words.contains(where: t.contains) }?.name ?? ps.last?.name ?? "일상"
    }

    static func parse(_ text: String) -> [Project] {
        text.split(separator: "\n").compactMap { line in
            let l = line.trimmingCharacters(in: .whitespaces)
            guard !l.isEmpty else { return nil }
            let parts = l.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            let name = parts[0].trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { return nil }
            let words = parts.count > 1
                ? parts[1].split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces).lowercased() }.filter { !$0.isEmpty }
                : []
            return Project(name: name, words: words)
        }
    }

    // MARK: 검색 · 돌아보기
    /// 띄어 쓴 낱말이 모두 들어 있는 기록 (내용 · 받은 답 · 프로젝트 · 종류)
    static func matches(_ n: Note, _ query: String) -> Bool {
        let hay = [n.text, n.answer ?? "", n.project, n.kind.label].joined(separator: " ").lowercased()
        return query.lowercased().split(whereSeparator: \.isWhitespace).allSatisfy { hay.contains($0) }
    }

    func weekStats(now: Date = .now) -> WeekStats {
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        f.dateFormat = "E"
        let start = cal.date(byAdding: .day, value: -6, to: today)!
        let recent = notes.filter { $0.at >= start && $0.at <= now }
        let days = (0..<7).map { i -> WeekStats.Day in
            let d = cal.date(byAdding: .day, value: i, to: start)!
            return .init(id: i, label: i == 6 ? "오늘" : f.string(from: d), count: recent.filter { cal.isDate($0.at, inSameDayAs: d) }.count)
        }
        return WeekStats(days: days, kinds: Kind.allCases.map { k in (k, recent.filter { $0.kind == k }.count) },
                         total: recent.count, done: recent.filter(\.done).count)
    }

    // MARK: AI 요청문
    func buildPrompt(_ list: [Note], style: AnswerStyle = .normal) -> String {
        var out = [
            "일상에서 떠오를 때마다 짧게 남긴 메모야. 말로 하거나 대충 쓴 거라 문장이 엉성할 수 있으니 뜻을 짐작해서 읽어줘.",
            "- [궁금] 은 중학생도 알 수 있게 쉽게 설명하고, 내 생각이 맞는지도 짚어줘.",
            "- [할 일] 은 우선순위를 매겨서 바로 시작할 수 있게 계획을 세워줘.",
            "- [후기] 는 고칠 점으로 정리하고, [아이디어] 는 솔직한 의견과 다음 단계를 알려줘.",
        ]
        if list.contains(where: \.starred) { out.append("- ★ 표시한 것부터 먼저 답해줘.") }
        if let line = style.line { out.append("- " + line) }
        out += ["애매한 건 질문해줘.", ""]
        let ordered = list.sorted { $0.at < $1.at }
        var projectOrder: [String] = []
        for n in ordered where !projectOrder.contains(n.project) { projectOrder.append(n.project) }
        for p in projectOrder {
            out.append("## \(p)")
            for k in Kind.allCases {
                let g = ordered.filter { $0.project == p && $0.kind == k }
                guard !g.isEmpty else { continue }
                out.append("[\(k.label)]")
                out += g.map { "- \($0.starred ? "★ " : "")\($0.text) (\(Self.when($0.at)))" }
            }
            out.append("")
        }
        return out.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func when(_ date: Date) -> String {
        let cal = Calendar.current
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        f.dateFormat = "a h:mm"
        let hm = f.string(from: date)
        if cal.isDateInToday(date) { return "오늘 " + hm }
        if cal.isDateInYesterday(date) { return "어제 " + hm }
        f.dateFormat = "M/d"
        return f.string(from: date) + " " + hm
    }
}
