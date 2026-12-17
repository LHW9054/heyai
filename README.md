<img src="docs/banner.png" width="100%" alt="hey ai">

# 🎤 hey ai

<img src="https://img.shields.io/badge/Swift-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift"> <img src="https://img.shields.io/badge/SwiftUI-0A84FF?style=flat-square&logo=swift&logoColor=white" alt="SwiftUI"> <img src="https://img.shields.io/badge/JavaScript-C9A400?style=flat-square&logo=javascript&logoColor=white" alt="JavaScript"> <img src="https://img.shields.io/badge/HTML5-E34F26?style=flat-square&logo=html5&logoColor=white" alt="HTML5">

[日本語](#日本語) | [한국어](#한국어)

## 日本語

**思いついたら話すだけ。机に戻ったら、まとめて AI に聞く。**

歩いているときに浮かんだ疑問を声で残すと、アプリが「疑問・やること・感想・アイデア」に分け、あとで AI への質問文にまとめてくれます。iPhone アプリと Web アプリがあり、画面は韓国語のみです。

- 🎙 **声で記録**：話し終わると保存。iPhone では Siri からアプリを開かずに残せます
- 🏷 **自動で分類**：言葉から種類とプロジェクトを判定。違っていればタグを押して直せます
- 📋 **質問文を作成**：プロジェクトと種類ごとにまとめ、答えの長さも選べます
- 📊 **1週間の振り返り**、🔎 検索、💾 バックアップ
- **サーバーなし・ライブラリ 0 個**：記録はその端末だけに残ります
- 動かし方：`npm run serve` → http://localhost:4400 、`npm test`

## 한국어


**떠오르면 말로 툭, 책상에 앉으면 AI 에게 한 번에.**

걷다가 "건물 사이에 저런 가게는 어떻게 짓지?" 같은 생각이 들면 그냥 말해 둡니다.
앱이 알아서 **궁금 · 할 일 · 후기 · 아이디어**로 나누고, 나중에 한 번에 AI 요청문으로 만들어 줍니다.

| 모으기 | 요청문 만들기 | 이번 주 돌아보기 |
|---|---|---|
| ![](docs/main.jpg) | ![](docs/prompt.jpg) | ![](docs/week.jpg) |

### 기능
| | |
|---|---|
| 🎙 말로 기록 | 말을 멈추면 저장. 아이폰은 **Siri "hey ai 기록"** 으로 앱을 안 열고도 저장 |
| 🏷 자동 분류 | 말 속 낱말로 종류와 프로젝트를 정함. 틀리면 태그를 눌러 바꾸기 |
| ★ 중요 | 표시한 것은 맨 위로, 요청문에서도 먼저 |
| 🔎 찾기 | 보낸 것과 받은 답까지 한 번에 |
| 📋 요청문 | 프로젝트 → 종류로 묶어서 생성. 답 길이(보통·짧게·자세히) 고르기 |
| 💬 받은 답 | AI 가 알려 준 것 중 남길 부분을 질문 아래에 붙여 두기 |
| 📊 돌아보기 | 최근 7일 동안 무엇을 얼마나 떠올렸는지 |
| 💾 백업 | 파일로 내보내기(웹은 불러오기도) |

### 만든 방식
- **서버 없음**: 기록은 그 기기에만 남습니다. 웹은 `localStorage`, 아이폰은 보호된 파일 하나.
- **규칙은 한 벌**: 분류·검색·요청문 규칙은 화면을 모르는 순수 함수(`public/core.js`)이고, 아이폰 앱(`Store.swift`)의 낱말 목록과 같은지 테스트가 확인합니다.
- **라이브러리 0개**: 웹은 HTML·CSS·JS 만, 아이폰은 SwiftUI · Speech · App Intents 만 썼습니다.
- 예전 버전에서 저장한 기록도 그대로 읽습니다(새 칸은 모두 선택값).

### 실행
```bash
npm run serve          # 웹 → http://localhost:4400
npm test               # 분류 · 검색 · 요청문 규칙 검사
cd ios && ./build.sh   # 아이폰 앱(시뮬레이터). Xcode 와 xcodegen 필요
```
내 아이폰에 넣으려면 `ios/Local.xcconfig` 에 `DEVELOPMENT_TEAM = 팀ID` 를 적고 `./install.sh`.

### 폴더
```
public/       웹앱 — core.js(규칙) · app.js(화면) · sw.js(오프라인)
ios/App/      아이폰 앱 — Store(저장·규칙) · Speech(음성) · ContentView · SheetViews · HeyAIApp(Siri)
test/         규칙 검사
```
