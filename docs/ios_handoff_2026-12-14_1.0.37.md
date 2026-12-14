# iOS 1.0.37 (1) 빌드 — 맥미니 전달용 (2026-12-14, Windows 세션)

(항상 한국어로 답할 것)

브랜치 `flight-search-wip`. Android 1.0.14 (105)와 같은 코드다.

## 할 일
1. 최신 코드 받기: `python3 scripts/sync_project.py`, 이 문서가 들어 있는 커밋인지 확인
2. `flutter pub get` (새 asset과 제거된 패키지가 있음), `pod install`
3. `platform_versions.json`의 iOS가 `1.0.37` / `1`인지 확인
4. 빌드: `python3 scripts/build_platform.py ios`
5. App Store Connect에 **업로드까지만** 한다. 심사 제출과 출시는 하지 않는다. Windows 세션이 사용자와 함께 진행한다.

## 이번에 들어간 것
- 새 랜드마크 619개(설명 25개 언어), 새 랜드마크 목록 화면, 탐색 탭 NEW와 목록 버튼, 안내 팝업
- 크리스마스 테마(앱 안 로고·헤더). 2027년이 되면 자동으로 꺼짐
- 평생 구독 크리스마스 할인(`travelog_lifetime_christmas`). 서버 스위치가 꺼져 있으면 아무에게도 보이지 않음
- 제3자 API 키를 앱에서 빼고 서버 함수로 옮김. 앱 번들에 `.env`가 들어가면 안 됨
- 예전 NEW 표시 제거

## 업로드 전에 확인할 것
- 빌드 결과물(.app)에 `.env`나 API 키가 없는지
- 시뮬레이터에서 앱이 켜지고, 탐색 > 새 랜드마크 목록이 열리는지(가능하면)

## 출시 노트 (영어)
- 619 new landmarks in 134 countries and territories
- A new list to browse every new landmark
- A little Christmas spirit across the app
- Bug fixes and performance improvements
