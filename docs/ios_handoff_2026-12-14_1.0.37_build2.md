# iOS 1.0.37 (2) 빌드 — 맥미니 전달용 (2026-12-14, Windows 세션)

(항상 한국어로 답할 것)

1.0.37 (1)과 코드는 같고 **앱 아이콘만 산타 아이콘**으로 바뀌었다. 사용자가 iOS도 아이콘을 바꾸라고 지시했다.

## 할 일
1. `python3 scripts/sync_project.py`로 최신 코드 받기. 이 문서가 들어 있는 커밋인지 확인
2. `platform_versions.json`의 iOS가 `1.0.37` / `2`인지 확인
3. 빌드: `python3 scripts/build_platform.py ios`
4. 빌드 결과물의 앱 아이콘이 산타 모자 비행기인지, `.env`나 API 키가 없는지 확인
5. App Store Connect에 **업로드까지만** 한다. 심사 취소, 제출, 출시는 하지 않는다. Windows 세션이 한다.

## 1월 업데이트 때
`python tool/christmas/build_ios_icon.py restore`로 원래 아이콘으로 되돌린다.
