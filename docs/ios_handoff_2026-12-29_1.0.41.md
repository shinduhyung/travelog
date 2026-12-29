# iOS 1.0.41 (1) 빌드 — 맥미니 전달용 (2026-12-29, Windows 세션)

(항상 한국어로 답할 것)

## 할 일
1. `git status`를 본다. 맥에 커밋 안 한 작업(StateLog 그림 등)이 있으면 지우거나 되돌리지 말고, 무엇이 있는지 먼저 알린다.
2. `python3 scripts/sync_project.py`로 flight-search-wip 최신을 받는다.
3. `flutter pub get` 후 `platform_versions.json`의 iOS가 `1.0.41` / `1`인지 확인한다.
4. 디스크 여유 공간을 확인한다. 부족하면 얼마나 부족한지 알린다.
5. `python3 scripts/build_platform.py ios` (새 릴리즈 빌드, 추가 빌드 옵션 없음)
6. 결과물에 `.env`나 API 키가 없는지, 앱 아이콘이 새해 고깔모자 비행기인지 확인한다.
7. App Store Connect에 업로드한다. **심사 제출과 출시 설정은 하지 않는다.** 1월 1일 공개 예약과 새해 할인 상품 첨부는 Windows 세션이 한다.

업로드한 빌드 번호를, 실패하면 오류 원문을 바로 알린다.
