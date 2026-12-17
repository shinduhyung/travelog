# iOS 제휴업체 코드 추적 실험 — Mac mini용 인수인계

(항상 한국어로 답할 것. 아래는 Windows 쪽 Claude Code 세션이 만든 서버와 지금까지의 확인 결과다.)

## 1. 목표
Travelog(Flutter, iOS 번들 ID `com.ahnlee.travellog`, App Store Connect 앱 ID `6760092556`)에서
**아이폰으로 오퍼 코드를 교환했을 때 애플이 우리 서버로 알림을 보내고, 서버가 이를 제휴업체 구독으로 기록하는지**
진짜 애플 알림으로 확인한다. 서버 코드는 이미 배포돼 있고 단위 테스트(22개)와 위조 요청 거부만 확인됐다.
**진짜 애플 알림으로는 한 번도 검증하지 못했다.** 이번 실험이 그 첫 검증이다.

보상 규칙: 체험 시작 $1 + 유료 전환 $4 (전환 1건당 합계 $5).

## 2. 서버 쪽 현황 (Firebase 프로젝트 `proboscis-2025`, 리전 us-central1)
| 항목 | 값 |
|---|---|
| 애플 알림 수신 함수 | `appleNotifications` → `https://us-central1-proboscis-2025.cloudfunctions.net/appleNotifications` |
| 업체 통계 페이지 | `https://us-central1-proboscis-2025.cloudfunctions.net/partnerStats?t=07e715982142ee3fad98b108add5c34715981485d078b92a` |
| 테스트 업체 문서 | `partners/test`: `codes:["TRVLGTEST1106"]`, `appleOffers:["test_yearly_3m"]`, `rewardPerTrial:1`, `rewardPerConversion:4`, `minPayout:10`, `countTestPurchases:true` |
| 이벤트 문서 | `partner_events/ios_<originalTransactionId>` (status: trial → paid / expired / refunded) |
| 알림 기록 | `apple_notifications/<notificationUUID>` (type, subtype, sandbox, 그리고 `sample` = 오퍼 관련 필드) |
| 검증 실패 기록 | `apple_notifications_failed/<분 단위 버킷>` (count) |

소스(레포 `jidoapp/functions/`): `apple_notifications.js`, `partner_lifecycle.js`, `partner_page.js`, `partner_system.js`, `scripts/test_partner_lifecycle.js`.
로컬 테스트: `cd functions && node scripts/test_partner_lifecycle.js` (22개 통과해야 함).

동작: 애플이 POST → 애플 루트 인증서(G3)로 서명 검증(프로덕션 먼저, 실패하면 샌드박스) → 검증 실패 시 401 + 실패 기록 →
같은 `notificationUUID`는 한 번만 처리 → 거래의 `offerIdentifier`가 업체의 `codes` 또는 `appleOffers`에 있으면 기록.
- `SUBSCRIBED`/`OFFER_REDEEMED` → 체험 시작(status `trial`, 항상 trial로 시작)
- `DID_RENEW` → 오퍼 없는 갱신, 또는 오퍼가 붙어 있어도 `price>0`이면 **유료 전환**(`paid`)
- `DID_CHANGE_RENEWAL_STATUS` `AUTO_RENEW_DISABLED/ENABLED` → 체험 중 해지 표시 on/off
- `EXPIRED` → 전환 없이 만료, `REFUND`/`REVOKE` → 환불
- 샌드박스 환경 알림은 `isTest:true`(테스트 업체는 `countTestPurchases:true`라서 페이지에 집계됨)
이 서버는 푸시 알림을 절대 보내지 않는다. 일반 사용자에게 알림이 가는 경로를 만들지 말 것.

## 3. 아직 안 된 것 (실험 전에 확인)
1. **App Store Connect의 "App Store 서버 알림" URL이 비어 있을 수 있다** (마지막 확인 시점에 프로덕션/Sandbox 모두 "URL 설정"만 있었음).
   위치: App Store Connect → 앱 → 일반 정보 → 앱 정보 → "App Store 서버 알림".
   프로덕션 URL과 Sandbox URL **둘 다** 위 `appleNotifications` 주소로, 버전은 **V2**로 설정해야 한다.
   (이 설정은 사용자 계정 설정 변경이므로 사용자 확인을 받고 할 것. 사용자가 직접 해도 된다.)
2. 애플의 진짜 알림을 한 번도 못 받아 봤다. 아래 항목은 **가정**이다 (실험으로 확인해서 알려 줄 것).
   - 오퍼 코드 교환 시 거래의 `offerIdentifier`가 **오퍼 이름(`test_yearly_3m`)인지, 입력한 코드(`TRVLGTEST1106`)인지** 문서에 불명확하다.
     서버는 둘 다 매핑하게 해 뒀다.
   - `offerDiscountType`이 오는지, `price`가 체험 시작 때 0인지 / 첫 유료 갱신 때 정가인지.
   - 체험이 끝나고 첫 유료 결제가 `DID_RENEW`(오퍼 없음)로 오는지.
   - 한 번의 교환에 `SUBSCRIBED`와 `OFFER_REDEEMED`가 둘 다 오는지 (서버는 같은 구독 키로 중복을 막는다).

## 4. ASC에 이미 만들어 둔 오퍼
- 구독 `Premium Yearly v2` (`travelog_premium_yearly_v2`, ASC 구독 ID `6803462694`, 그룹 Premium).
- **테스트용 오퍼 `test_yearly_3m`**: 신규 구독자 대상, 첫 3개월 무료, 자동 갱신 유지, 175개 지역.
  전용(커스텀) 코드 `TRVLGTEST1106` (한도 500, 만료 2026-11-30).
- 교환 링크: `https://apps.apple.com/redeem?ctx=offercodes&id=6760092556&code=TRVLGTEST1106`
- **절대 건드리지 말 것**: 기존 오퍼 `partner_yearly_3m`과 그 일회용 코드들(이미 제휴 후보 약 590곳에 메일로 보냈다).

## 5. 실험 시나리오와 기대 결과
**A. 프로덕션 실제 교환 (체험 시작 + 해지 표시 확인)**
1. Travelog 구독 이력이 없는 Apple ID, **실기기**(오퍼 코드 교환은 시뮬레이터에서 안 된다).
2. 교환 링크를 열거나 App Store → 프로필 → "기프트 카드 또는 코드 교환"에 `TRVLGTEST1106` 입력 → 3개월 무료 확인.
3. 기대: `appleNotifications` 로그에 `[apple] SUBSCRIBED/INITIAL_BUY env=production offer=<값> -> start-recorded`
   (또는 `OFFER_REDEEMED`), `partner_events/ios_<원본거래ID>` 생성(status `trial`, platform `ios`),
   업체 페이지 목록에 `App Store · KOR · In trial` 한 줄, 확정 수익 +$1.
4. 설정 → Apple ID → 구독 → Travelog → 자동 갱신 끄기 → 기대: `AUTO_RENEW_DISABLED`, 페이지 상태 `Cancelled`.
   다시 켜기 → `AUTO_RENEW_ENABLED`, 해지 표시 사라짐.
5. **끝나면 반드시 구독을 취소한다.** 프로덕션 교환은 3개월 뒤 ₩19,900이 청구된다.
   프로덕션에서 유료 전환은 3개월이 걸려 이 방법으로는 확인할 수 없다.

**B. 샌드박스 (유료 전환 확인)**
- 샌드박스 환경은 시간이 압축돼 갱신이 빨리 온다 (3개월 오퍼가 대략 수십 분 이내라고 알고 있으나 **이 세션에서는 확인하지 못했다. 실제 걸린 시간을 기록할 것**).
- 필요: Xcode로 실기기에 설치하거나 TestFlight(둘 다 Sandbox 환경 알림이 Sandbox URL로 온다), ASC 샌드박스 테스터 계정,
  오퍼 페이지의 "샌드박스 코드 생성"으로 만든 일회용 샌드박스 코드(같은 오퍼 `test_yearly_3m`의 일부).
- 기대: 시작 후 `DID_RENEW`(오퍼 없음 또는 `price>0`) → 로그 `-> converted`, `partner_events.status=paid`,
  `paidAmount`/`paidCurrency` 기록, 페이지 `Paid 1`, 확정 수익 $1 + $4 = $5.

## 6. 확인 방법
```bash
firebase functions:log --only appleNotifications --project proboscis-2025 -n 40
TOKEN=$(gcloud auth print-access-token)   # leeahn137@gmail.com 로그인 필요
B=https://firestore.googleapis.com/v1/projects/proboscis-2025/databases/(default)/documents
curl -s -H "Authorization: Bearer $TOKEN" "$B/partner_events"
curl -s -H "Authorization: Bearer $TOKEN" "$B/apple_notifications"
curl -s -H "Authorization: Bearer $TOKEN" "$B/apple_notifications_failed"
```
- 로그에 `signature verification failed`가 보이거나 `apple_notifications_failed`의 count가 늘면 서명 검증이 실제 애플 서명과 안 맞는 것이다
  (루트 인증서는 `apple_root_certs/AppleRootCA-G3.cer` 하나뿐 — 애플이 다른 루트를 쓰면 실패한다). 이 경우 원인을 알려 줄 것.
- 알림이 아예 안 오면: ASC URL 설정과 V2 선택 여부, 함수 로그의 400/401/405 여부를 확인.
- Apple의 "테스트 알림 요청" API는 In-App Purchase 키(`SubscriptionKey_4A33FUJNJ9.p8`)가 필요한데 레포에 없다. 없으면 쓰지 말 것.

## 7. 실험 후 사용자에게 알려 줄 것 (Windows 세션에 그대로 전달할 수 있게)
1. 각 알림의 `type/subtype`과 `apple_notifications/<uuid>.sample` 값 전체:
   `offerType`, **`offerIdentifier`**, `offerDiscountType`, `offerPeriod`, `price`, `currency`, `storefront`, `productId`.
2. 로그 줄(`[apple] ... -> <결과>`) 원문, 업체 페이지 스크린샷(체험 시작/해지/전환 각 단계).
3. 유료 전환까지 걸린 시간(샌드박스), `partner_events` 문서의 `startAudit`/`convertAudit`.
4. `apple_notifications_failed`가 생겼는지, 어떤 이유였는지.
5. 서버 코드가 틀렸던 부분(예: offerIdentifier 값이 가정과 다름, 가격 필드가 다름)이 있으면 그 증거.

## 8. 하지 말 것
- Cloud Functions, Firestore 규칙, ASC 설정, 업체 문서를 사용자 확인 없이 바꾸지 말 것 (서버 수정이 필요하면 원인과 제안만 정리해서 알려 줄 것).
- 일회용 코드(`partner_yearly_3m`) 사용 금지. 실제 제휴업체 데이터 변경 금지.
- 푸시 알림을 보내는 코드 추가 금지.
- 테스트로 만든 프로덕션 구독은 실험이 끝나면 즉시 취소.
