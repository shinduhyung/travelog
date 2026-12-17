# 지도 색칠 테마 (2026-12-15)

앱: 세계 지도 화면의 팔레트 버튼 → `lib/widgets/themed_map_view.dart` (테마 목록, 그리기, 고르기 메뉴).
방문(거주, 고향 포함)한 나라만 칠한다. 대륙 화면, 강조 화면, 지역 보기에서는 기본 지도만 나온다.
시험: `flutter test test/themed_map_view_test.dart` (`MAP_THEME_SHOTS=<폴더>`를 주면 화면을 PNG로 남김).

## 현대 테마 9종
`modern/render.py <NASA 그림 폴더> <출력 폴더> 0|1` → `<이름>_0.webp`(아무도 안 감), `_1.webp`(다 감), `world_vector.json`, `pixel_vector.json`.
앱은 방문국 모양대로 `_1`을 `_0` 위에 올린다. NASA 폴더에는 커먼즈의 `Land_shallow_topo_2048.jpg`, `Earthlights_dmsp.jpg`(퍼블릭 도메인).

## 고지도 추가하기
1. `maps/<이름>/source.jpg`(폭 3840 정도, 커밋 안 함)와 `tasks/<이름>.txt`(지도 설명과 주의점)를 만든다.
2. `bash batch.sh <이름> ...` : API 작업자(`api_worker.py`, 기본 Sonnet, `.env`의 키, 지도당 상한 CAP=$4)가 `maps/<이름>/config.json`을 만들고 계산한다. 규칙은 `KIT_GUIDE.md`.
3. `python kit.py view <이름> x0,y0,x1,y1 out.png`로 검수. 고칠 점을 `maps/<이름>/fb.txt`에 쓰고 `bash batch.sh <이름>:fb.txt`. 작은 수정은 config.json을 고치고 `python kit.py build <이름>`.
4. `python finalize.py` : 앱 배경(`assets/old_maps/*.webp`)과 목록 그림(`assets/map_themes/thumb_*.webp`).
5. `themed_map_view.dart`의 목록에 추가하고 `python translate_themes.py`(문구 번역). 번역은 `tool/l10n`의 build/publish를 해야 앱에 나온다.

`imperial`만 AI 없이 `imperial_auto.py`가 메르카토르 식을 해안선에 맞춰 설정을 만든다.

| 이름 | 지도 (위키미디어 커먼즈, 모두 퍼블릭 도메인) |
|---|---|
| rogeriana | 알이드리시 타불라 로제리아나 1154, 밀러 복원본(북쪽이 위) |
| catalan | 카탈루냐 지도첩 1375 |
| kangnido | 혼일강리역대국도지도 1402, 규장각 모사본 |
| framauro | 프라 마우로 1459, 1804년 모사본(남쪽이 위) |
| cantino | 칸티노 1502 |
| wald | 발트제뮐러 1507 |
| piri | 피리 레이스 1513(대서양만, 39개국) |
| clover | 뷘팅 클로버잎 1581(도식 지도라 나라 자리는 씨앗점으로 배분) |
| fool | 광대 모자 1590년경 |
| kunyu | 곤여만국전도 1602 |
| verbiest | 곤여전도 1674, BnF btv1b53066754n (1860년 조선 중간본) |
| homann | 호만 양반구도 1716 |
| imperial | Imperial Federation 1886 |

제외: TO 지도(베아투스, 시편, 헤리퍼드), 바빌로니아 점토판, 천하도(나라로 읽히는 땅이 거의 없음), 대명혼일도(공개 원본이 895px), 포이팅거(가로가 세로의 16배).

## 고지도 색칠 테마 - 처음 만든 두 지도의 방식

해안선은 고지도 그림 그대로 쓰고, 그 육지를 고지도 좌표로 변환한 현대 국경으로 나눈다.
`assets/old_maps/<이름>_vector.json`의 좌표 단위는 원본의 절반 픽셀(앱은 파일의 width/height로 맞춘다). 배경 그림이 함께 필요하다.

| 이름 | 원본(퍼블릭 도메인) | 나라 수 |
|---|---|---|
| ptolemy | 바르샤바 국립도서관 Rps BOZ 2, 1467년경. commons `Cosmographia_Claudii_Ptolomaei_ante_1467_(7455943).jpg` | 130 |
| ortelius | Ortelius, Typus Orbis Terrarum, 1570. commons `OrteliusWorldMap1570.jpg` | 190 |

각 폴더에서 `make_land_mask.py` -> `build_vector.py`, 그다음 이 폴더의 도구:
- `verify_vector.py <json>` 무효 도형/겹침/틈, `adjacency.py <labels.npz>` 실제 국경 인접과 대조
- `zoom_vector.py <원본> <json> <출력폴더> 이름:x0,y0,x1,y1` 확대 검수, `render_mock.py <이름> <출력.jpg> ISO3,ISO3` 앱 모습

- 국경이 어색하면 `control_points.py`, 해안선/섬이 어색하면 `regions.py`(ptolemy는 `make_regions.py`)만 고친다.
- `arcs.py`: 이웃 나라가 같은 경계선을 공유하는 벡터화(두 지도 공용).
- ortelius: 한국/북한, 뉴질랜드, 태평양 섬나라는 원본에 없어 제외. Terra Australis = 남극, Beach/Lucach/Maletur 반도 = 호주, Frieslant = 페로로 해석.

## idrisi/ (쓰지 않음)
이미지 없이 벡터만 그리던 옛 시도. `rogeriana`가 대신한다. 데이터는 `idrisi/idrisi_vector.json`, 위젯은 주석 처리된 `lib/widgets/old_map_view.dart`.
