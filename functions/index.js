const { onSchedule } = require("firebase-functions/v2/scheduler");
const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const admin = require("firebase-admin");
const { google } = require("googleapis");
const { isFreeOrder } = require('./free_order_check');

admin.initializeApp();
exports.discoverCountryTwin = require('./discover/country_twin').discoverCountryTwin;
Object.assign(exports, require('./discover/friend_requests'));
Object.assign(exports, require('./discover/polls'));
Object.assign(exports, require('./trip_share')); // 여행 동행 초대
// 제휴업체용 쿠폰 사용 집계 (Play 실시간 알림 → partner_events → 업체 전용 페이지) — functions/partner_system.js
Object.assign(exports, require('./partner_system'));
exports.partnerAdmin = require('./partner_admin').partnerAdmin; // 앱 주인용 업체별·전체 실적 페이지
// 2026 크리스마스 평생권 할인 (대상 확인 + 1회 푸시) — functions/christmas_sale.js
const christmasSale = require('./christmas_sale');
exports.christmasSaleStatus = christmasSale.christmasSaleStatus;
exports.sendChristmasSalePush = christmasSale.sendChristmasSalePush;
exports.sendNewYearSalePush = christmasSale.sendNewYearSalePush;
// 애플 App Store Server Notifications 수신 (제휴업체 코드·전환 추적, iOS) — functions/apple_notifications.js
Object.assign(exports, require('./apple_notifications'));

// Flight price + booking link Cloud Functions (RapidAPI Sky-scrapper proxy) —
// see functions/flight_functions.js for the implementation.
// 서버에 배포된 상태(2026-08-12, flight_functions.js 동일)와 맞춰 둔다. 이 줄이 주석이면
// 다음 배포 때 CLI가 두 함수를 삭제할지 묻는다 — 앱이 실제로 호출하므로 지우면 안 됨.
const flightFunctions = require('./flight_functions');
exports.getFlightPrice = flightFunctions.getFlightPrice;
exports.getFlightBookingLink = flightFunctions.getFlightBookingLink;
exports.getFlightInsight = flightFunctions.getFlightInsight;
exports.lookupFlight = flightFunctions.lookupFlight;

// Trip Log AI (DeepSeek) — functions/trip_log_ai.js
exports.tripLogAi = require('./trip_log_ai').tripLogAi;

// iOS 구독 갱신 누락 감지 (App Store Server API 폴링) — see functions/subscription_renewal_check.js
// 아직 배포한 적 없음. functions/SubscriptionKey_4A33FUJNJ9.p8 키 파일이 없어서 지금 올리면
// 매일 실행 오류만 난다. 키를 넣고 켜면 첫 실행 때 놓친 갱신이 orders에 한꺼번에 들어가
// notifyNewSubscription 알림이 여러 개 오고 매출 통계가 바뀔 수 있다.
// const subscriptionRenewalCheck = require('./subscription_renewal_check');
// exports.checkIosSubscriptionRenewals = subscriptionRenewalCheck.checkIosSubscriptionRenewals;

// 통화 코드 -> 국가 코드 (Play 주문에서 국가를 못 가져왔을 때 폴백)
const CURRENCY_TO_COUNTRY = {
  USD: 'US', KRW: 'KR', JPY: 'JP', GBP: 'GB', EUR: 'EU',
  AUD: 'AU', CAD: 'CA', PHP: 'PH', PLN: 'PL', BRL: 'BR',
  MXN: 'MX', INR: 'IN', IDR: 'ID', VND: 'VN', THB: 'TH',
  TWD: 'TW', HKD: 'HK', SGD: 'SG', MYR: 'MY', CNY: 'CN',
  CHF: 'CH', SEK: 'SE', NOK: 'NO', DKK: 'DK', NZD: 'NZ',
  ZAR: 'ZA', TRY: 'TR', RUB: 'RU', AED: 'AE', SAR: 'SA',
};

const ANDROID_PACKAGE_NAME = 'com.ahnlee.jidoapp';

// Firebase Storage 경로 (Flutter 앱과 동일한 경로를 읽음)
const QUIZ_STORAGE_PATHS = {
  normal: 'functions/quizzes.json',
  expert: 'functions/quizzes_hard.json',
};

// Storage에서 퀴즈 뱅크 JSON을 읽어옴 (배포 불필요, 파일만 교체하면 반영됨)
async function fetchQuizBankFromStorage(storagePath) {
  const bucket = admin.storage().bucket();
  const file = bucket.file(storagePath);
  const [exists] = await file.exists();
  if (!exists) {
    throw new Error(`Storage file not found: ${storagePath}`);
  }
  const [buffer] = await file.download();
  return JSON.parse(buffer.toString('utf-8'));
}

// 국가 코드 -> 국기 이모지
function countryFlag(countryCode) {
  if (!countryCode || countryCode.length !== 2) return '🌐';
  if (countryCode.toUpperCase() === 'EU') return '🇪🇺';
  const base = 0x1F1E6;
  const upper = countryCode.toUpperCase();
  const first = upper.codePointAt(0) - 65 + base;
  const second = upper.codePointAt(1) - 65 + base;
  return String.fromCodePoint(first) + String.fromCodePoint(second);
}

// Android 주문의 정확한 국가 + 결제 금액 + 실제 결제 시각을 orders.get으로 조회.
// 함수 런타임 기본 서비스 계정(ADC)으로 REST를 직접 호출한다 — partner_system.js의
// backfillPlayOrder와 같은 방식(이 googleapis 버전엔 purchases.orders.get이 없음).
let _playAuth = null;
async function fetchAndroidOrderInfo(orderId) {
  try {
    if (!_playAuth) {
      _playAuth = await new google.auth.GoogleAuth({
        scopes: ['https://www.googleapis.com/auth/androidpublisher'],
      }).getClient();
    }
    const url = `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${ANDROID_PACKAGE_NAME}/orders/${encodeURIComponent(orderId)}`;
    const data = (await _playAuth.request({ url })).data;
    const createTime = data.createTime ? new Date(data.createTime) : null;
    const country = data.buyerAddress?.buyerCountry ?? null;
    const total = data.total; // {currencyCode, units, nanos}
    let amountStr = null;
    let totalMicros = null; // 실제 결제 총액 (무료 체험이면 0)
    if (total) {
      const units = parseFloat(total.units ?? '0');
      const nanos = (total.nanos ?? 0) / 1e9;
      const amount = units + nanos;
      totalMicros = Math.round(amount * 1e6);
      amountStr = `${total.currencyCode} ${amount.toLocaleString('en-US', { maximumFractionDigits: 2 })}`;
    }
    return { country, amountStr, createTime, totalMicros };
  } catch (e) {
    console.error(`[Play] orders.get error (${orderId}):`, e.message ?? e);
    // 400/404 = Play에 그런 주문이 없다. 다른 오류(권한, 일시 장애)는 진위를 알 수 없으므로 구분한다.
    const status = Number(e.response?.status ?? e.status);
    return { country: null, amountStr: null, createTime: null, totalMicros: null, notFound: status === 404 || status === 400 };
  }
}

exports.addDailyQuiz = onSchedule(
  {
    schedule: "0 0 * * *",
    timeZone: "Etc/UTC",
  },
  async (event) => {
    const db = admin.firestore();
    const messaging = admin.messaging();

    const today = new Date();
    const year = today.getUTCFullYear();
    const month = String(today.getUTCMonth() + 1).padStart(2, '0');
    const day = String(today.getUTCDate()).padStart(2, '0');
    const dateStr = `${year}${month}${day}`;

    try {
      const tokensSnapshot = await db.collection('fcm_tokens').get();
      if (tokensSnapshot.empty) {
        console.log('No FCM tokens found.');
        return;
      }

      const eligibleDocs = tokensSnapshot.docs.filter(
        doc => doc.data().device !== 'revenue_dashboard'
      );

      // 각 기기가 DailyQuizScreen에서 저장해둔 기본 모드(quizMode 필드)에 따라
      // Normal/Expert 중 하나만 발송함. 필드가 없으면(구버전 앱 등) Normal로 취급.
      const normalTokens = eligibleDocs
        .filter(doc => doc.data().quizMode !== 'expert')
        .map(doc => doc.data().token)
        .filter(Boolean);
      const expertTokens = eligibleDocs
        .filter(doc => doc.data().quizMode === 'expert')
        .map(doc => doc.data().token)
        .filter(Boolean);

      if (normalTokens.length === 0 && expertTokens.length === 0) {
        console.log('No eligible device tokens.');
        return;
      }

      console.log(
        `Sending Normal to ${normalTokens.length} devices, Expert to ${expertTokens.length} devices for date: ${dateStr}`
      );

      // Normal + Expert 퀴즈 푸시를 각각 독립적으로 시도 (하나가 실패해도 다른 하나는 발송됨)
      await Promise.all([
        normalTokens.length > 0
          ? sendDailyQuizPush({
              db,
              messaging,
              tokens: normalTokens,
              dateStr,
              storagePath: QUIZ_STORAGE_PATHS.normal,
              mode: null, // Normal 모드는 mode 필드를 넣지 않음 (기존 앱과 호환)
              notificationTitle: `🌍 Today's Travel Quiz`,
              channelId: 'daily_quiz',
              color: '#6366F1', // Normal 테마 (인디고)
            })
          : Promise.resolve(),
        expertTokens.length > 0
          ? sendDailyQuizPush({
              db,
              messaging,
              tokens: expertTokens,
              dateStr,
              storagePath: QUIZ_STORAGE_PATHS.expert,
              mode: 'expert',
              notificationTitle: `🧠 Today's Expert Quiz`,
              channelId: 'daily_quiz', // 별도 채널을 앱에 만들어두었다면 여기서 바꿔주면 됨
              color: '#7C3AED', // Expert 테마 (보라 → 핑크 그라데이션의 시작색)
            })
          : Promise.resolve(),
      ]);
    } catch (error) {
      console.error(`Error in addDailyQuiz: ${error}`);
    }
  }
);

// 퀴즈 뱅크(Storage) 하나를 읽어서 해당 날짜 문제를 찾고 FCM 발송까지 처리
async function sendDailyQuizPush({ db, messaging, tokens, dateStr, storagePath, mode, notificationTitle, channelId, color }) {
  try {
    const quizBank = await fetchQuizBankFromStorage(storagePath);

    if (!quizBank || quizBank.length === 0) {
      console.log(`Quiz bank is empty: ${storagePath}`);
      return;
    }

    const todayQuiz = quizBank.find(q => q.date === dateStr);
    if (!todayQuiz) {
      console.log(`No quiz found for date: ${dateStr} (${storagePath})`);
      return;
    }

    const notificationBody = `${todayQuiz.question} 👉 Tap to answer!`;
    const dataPayload = {
      type: 'daily_quiz',
      date: dateStr,
    };
    if (mode) {
      dataPayload.mode = mode;
    }

    const BATCH_SIZE = 500;
    let successCount = 0;
    let failCount = 0;

    for (let i = 0; i < tokens.length; i += BATCH_SIZE) {
      const batch = tokens.slice(i, i + BATCH_SIZE);

      const message = {
        notification: {
          title: notificationTitle,
          body: notificationBody,
        },
        data: dataPayload,
        android: {
          notification: {
            channelId: channelId,
            priority: 'high',
            sound: 'default',
            color: color,
          },
        },
        apns: {
          payload: {
            aps: {
              sound: 'default',
              badge: 1,
            },
          },
        },
        tokens: batch,
      };

      const response = await messaging.sendEachForMulticast(message);
      successCount += response.successCount;
      failCount += response.failureCount;

      const deletePromises = [];
      response.responses.forEach((resp, idx) => {
        if (!resp.success) {
          const errorCode = resp.error?.code;
          if (
            errorCode === 'messaging/invalid-registration-token' ||
            errorCode === 'messaging/registration-token-not-registered'
          ) {
            const invalidToken = batch[idx];
            deletePromises.push(
              db.collection('fcm_tokens').doc(invalidToken).delete()
            );
          }
        }
      });
      await Promise.all(deletePromises);
    }

    console.log(`✅ FCM 발송 완료 (${storagePath}, mode=${mode ?? 'normal'}) — 성공: ${successCount}, 실패: ${failCount}`);
  } catch (error) {
    console.error(`Error sending push for ${storagePath}:`, error);
  }
}

exports.notifyNewSubscription = onDocumentCreated(
  // 무료 체험 여부 확인을 위해 애플 알림을 최대 45초 기다리므로 기본 60초보다 길게 둔다.
  { document: "orders/{orderId}", timeoutSeconds: 120 },
  async (event) => {
    const db = admin.firestore();
    const messaging = admin.messaging();

    const order = event.data?.data();
    if (!order) return;

    // purchased 상태만 알림 발송 (Android + iOS 모두)
    if (order.status !== 'purchased') {
      console.log(`Skipping notification for status: ${order.status}`);
      return;
    }

    const orderId = event.params.orderId;
    const platform = order.platform ?? 'unknown';

    // 늦게 기록된 옛 결제는 조용히 원래 날짜로 옮기고 알림/폭죽 없이 끝낸다.
    // 예: 주문 기록 기능(2026-06) 이전에 산 사용자가 재설치 후 복원하면, 구버전 앱은
    // 그 옛 주문을 '저장한 순간' 날짜로 새로 만든다. Android는 Play 실제 결제 시각,
    // iOS는 문서의 purchaseTime(transactionDate)을 기준으로 48시간 넘게 지났으면 늦은 기록.
    const LATE_MS = 48 * 3600e3;
    let androidInfo = null;
    let realTime = order.purchaseTime?.toDate?.() ?? null;
    if (platform === 'android') {
      androidInfo = await fetchAndroidOrderInfo(orderId);
      if (androidInfo.notFound) {
        // 방금 결제한 주문이 조회에 늦게 잡히는 경우를 위해 한 번 더 물어본다.
        await new Promise((r) => setTimeout(r, 20000));
        androidInfo = await fetchAndroidOrderInfo(orderId);
      }
      // orders는 로그인 없이도 만들 수 있어서, Play에 없는 주문은 가짜로 보고 알림도 폭죽도 내지 않는다.
      if (androidInfo.notFound) {
        await event.data.ref.update({ storeNotFound: true });
        console.warn(`Order ${orderId} does not exist in Play: no notification`);
        return;
      }
      if (androidInfo.createTime) realTime = androidInfo.createTime;
    }
    if (realTime && Date.now() - realTime.getTime() > LATE_MS) {
      const upd = { lateRecorded: true };
      const stored = order.purchaseTime?.toDate?.();
      if (platform === 'android' && androidInfo?.createTime &&
          (!stored || Math.abs(stored - androidInfo.createTime) > 3600e3)) {
        upd.purchaseTime = admin.firestore.Timestamp.fromDate(androidInfo.createTime);
        upd.recordedAt = order.purchaseTime ?? admin.firestore.FieldValue.serverTimestamp();
      }
      // 늦게 기록된 주문도 0원이면 무료 표시를 붙인다 (이미 지난 결제라 애플 알림을 기다리지 않는다).
      if (await isFreeOrder(db, { platform, orderId, order, androidTotalMicros: androidInfo?.totalMicros ?? null }, { waitMs: 0 })) {
        upd.isPromoOverride = true;
      }
      await event.data.ref.update(upd);
      console.log(`Late-recorded order ${orderId} (real ${realTime.toISOString()}): no notification`);
      return;
    }
    // 무료 체험 시작처럼 실제 결제액이 0원인 주문은 푸시도 폭죽도 없이 끝낸다.
    // 앱이 정가로 저장해 두므로 무료 표시(대시보드 🎁)를 붙여 매출에 0원으로 잡히게 한다.
    if (await isFreeOrder(db, { platform, orderId, order, androidTotalMicros: androidInfo?.totalMicros ?? null })) {
      await event.data.ref.update({ isPromoOverride: true });
      console.log(`Skipping notification for free order (trial/promo): ${orderId}`);
      return;
    }
    // 대시보드(PC) 폭죽은 이 필드로 트리거된다 — 늦은 기록과 0원 주문은 위에서 걸러져 이 값이 없다.
    // 갱신에도 찍히며(목록 새로 고침용), 갱신 폭죽은 대시보드 쪽에서 막는다.
    await event.data.ref.update({ liveAt: admin.firestore.FieldValue.serverTimestamp() });

    // 재결제(갱신)는 대시보드 구독 목록에만 남기고 푸시는 보내지 않는다.
    // Android: 주문번호 "<최초>..N" / iOS: transactionId가 최초 originalTransactionId와 다르거나 갱신 감지 표시.
    const isRenewal = platform === 'android'
      ? (order.isRenewal === true || orderId.includes('..'))
      : (order.isAutoDetectedRenewal === true ||
         (!!order.originalTransactionId && order.originalTransactionId !== orderId));
    if (isRenewal) {
      console.log(`Skipping notification for renewal: ${orderId}`);
      return;
    }

    // 국가/금액 정보 조회
    let country = null;
    let amountStr = null;

    if (platform === 'android' && androidInfo) {
      country = androidInfo.country;
      amountStr = androidInfo.amountStr;
    }

    // 국가를 못 얻었으면 통화 코드 기반 폴백
    const currencyCode = order.priceCurrencyCode ?? null;
    if (!country && currencyCode) {
      country = CURRENCY_TO_COUNTRY[currencyCode] ?? null;
    }
    // 금액을 못 얻었으면 priceAmountMicros 기반 폴백
    if (!amountStr && order.priceAmountMicros != null && currencyCode) {
      const amount = order.priceAmountMicros / 1e6;
      amountStr = `${currencyCode} ${amount.toLocaleString('en-US', { maximumFractionDigits: 2 })}`;
    }

    // 상품 종류 라벨 (알림만 보고 monthly/yearly/lifetime 바로 구분되도록)
    const PRODUCT_LABELS = {
      travelog_premium_yearly: 'Yearly (Legacy)',
      travelog_premium_yearly_v2: 'Yearly',
      travelog_premium_monthly: 'Monthly',
      travelog_lifetime: 'Lifetime',
      travelog_lifetime_christmas: 'Lifetime (Christmas)',
      travelog_lifetime_newyear: 'Lifetime (New Year)',
    };
    const productLabel = PRODUCT_LABELS[order.productId] ?? '';

    const flag = countryFlag(country);
    const titleParts = [flag];
    if (country) titleParts.push(country);
    if (amountStr) titleParts.push(amountStr);
    const title = titleParts.join(' ');
    const body = amountStr
      ? `Travelog Premium ${productLabel ? productLabel + ' ' : ''}${amountStr}`
      : 'Travelog Premium 결제 완료';

    // revenue_dashboard 기기 토큰만 조회
    const tokensSnapshot = await db.collection('fcm_tokens')
        .where('device', '==', 'revenue_dashboard')
        .get();

    if (tokensSnapshot.empty) {
      console.log('No revenue_dashboard tokens found.');
      return;
    }

    const tokens = tokensSnapshot.docs.map(doc => doc.data().token).filter(Boolean);

    const BATCH_SIZE = 500;
    for (let i = 0; i < tokens.length; i += BATCH_SIZE) {
      const batch = tokens.slice(i, i + BATCH_SIZE);

      const message = {
        // notification 없이 data만 보낸다 — 대시보드 앱이 플랜 색으로 건당 하나씩 직접 띄운다.
        data: {
          type: 'new_subscription',
          orderId: orderId,
          platform: platform,
          productId: order.productId ?? '',
          title: title,
          body: body,
        },
        android: { priority: 'high' },
        tokens: batch,
      };

      const response = await messaging.sendEachForMulticast(message);

      const deletePromises = [];
      response.responses.forEach((resp, idx) => {
        if (!resp.success) {
          const errorCode = resp.error?.code;
          if (
            errorCode === 'messaging/invalid-registration-token' ||
            errorCode === 'messaging/registration-token-not-registered'
          ) {
            deletePromises.push(
              db.collection('fcm_tokens').doc(batch[idx]).delete()
            );
          }
        }
      });
      await Promise.all(deletePromises);
    }

    console.log(`✅ 구독 알림 발송 (${platform}): ${orderId}`);
  }
);
