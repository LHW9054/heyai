import AppIntents
import SwiftUI

@main
struct HeyAIApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    // heyai://go → 바로 듣기
                    if url.host == "go" { Store.shared.pendingListen = true }
                }
        }
    }
}

// MARK: - Siri · 단축어 · 동작 버튼

/// 앱을 열고 바로 듣기 시작
struct StartListeningIntent: AppIntent {
    static var title: LocalizedStringResource = "hey ai 로 말하기"
    static var description = IntentDescription("앱을 열고 바로 듣기 시작해요.")
    static var openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        Store.shared.pendingListen = true
        return .result()
    }
}

/// 앱을 열지 않고 Siri 에게 말한 내용을 바로 저장
struct AddNoteIntent: AppIntent {
    static var title: LocalizedStringResource = "hey ai 에 기록"
    static var description = IntentDescription("말한 내용을 앱을 열지 않고 바로 저장해요.")

    @Parameter(title: "내용", requestValueDialog: "뭐라고 남길까요?")
    var text: String

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let note = Store.shared.add(text) else { return .result(dialog: "아무것도 안 들렸어요") }
        return .result(dialog: "\(note.kind.label) #\(note.project) 로 저장했어요")
    }
}

struct HeyAIShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddNoteIntent(),
            phrases: ["\(.applicationName) 기록", "\(.applicationName) 메모", "\(.applicationName)에 기록"],
            shortTitle: "바로 기록",
            systemImageName: "text.bubble.fill"
        )
        AppShortcut(
            intent: StartListeningIntent(),
            phrases: ["\(.applicationName) 열어서 말하기", "\(.applicationName) 말하기"],
            shortTitle: "열어서 말하기",
            systemImageName: "mic.fill"
        )
    }
}
