# iOS 1.0.38 (1) 빌드 — 맥미니 전달용 (2026-12-17, Windows 세션)

(항상 한국어로 답할 것)

## 할 일
1. `python3 scripts/sync_project.py`로 flight-search-wip 최신을 받는다. 커밋 `396d687`이 포함돼야 한다.
2. `flutter pub get` 후 `platform_versions.json`의 iOS가 `1.0.38` / `1`인지 확인
3. `python3 scripts/build_platform.py ios`
4. 결과물에 `.env`나 API 키가 없는지, 앱 아이콘이 산타 모자 비행기인지 확인 (1월까지 유지)
5. App Store Connect에 **업로드까지만** 한다. 심사 제출과 공개 설정은 Windows 세션이 한다.

성공하면 업로드한 빌드 번호를, 실패하면 오류 원문을 사용자에게 알린다.
디스크가 부족하면 임의로 지우기 전에 알린다.
