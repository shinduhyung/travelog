# iOS 1.0.40 (1) 빌드 — 맥미니 전달용 (2026-12-21, Windows 세션)

(항상 한국어로 답할 것)

## 할 일
1. 디스크 여유 공간 확인. 부족하면 **예전 빌드 산출물**을 지워 확보한다(사용자 승인됨): Flutter `build/`, Xcode DerivedData, 예전 Archives, 안 쓰는 시뮬레이터 캐시. 소스, 서명 인증서·프로비저닝 프로필, `.env`·키 파일, 커밋 안 한 작업은 지우지 않는다.
2. `python3 scripts/sync_project.py`로 flight-search-wip 최신을 받는다.
3. `flutter pub get` 후 `platform_versions.json`의 iOS가 `1.0.40` / `1`인지 확인
4. `python3 scripts/build_platform.py ios` (새 릴리즈 빌드)
5. 결과물에 `.env`나 API 키가 없는지, 앱 아이콘이 산타 모자 비행기인지 확인 (1월까지 유지)
6. App Store Connect에 업로드한다. 심사 제출과 출시 설정은 Windows 세션이 바로 이어서 한다.

업로드한 빌드 번호를, 실패하면 오류 원문을 바로 알린다.
