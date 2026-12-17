// 제휴업체 전용 통계 페이지 HTML 렌더링 (partner_system.js의 partnerStats가 사용).
// 외부 리소스 없이 인라인 CSS/SVG만 쓴다. 라이트/다크 모드와 모바일 폭을 지원한다.
// 개인정보(유저 id, 이메일 등)는 받지도 그리지도 않는다 — 건수, 날짜, 국가 코드만.

const LOGO = require("./partner_logo");

function esc(s) {
  return String(s ?? "").replace(/[&<>"']/g, (c) => (
    { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]
  ));
}

const countryNames = new Intl.DisplayNames(["en"], { type: "region" });
// 애플은 3글자(KOR), 구글은 2글자(KR) 국가 코드를 준다.
const ALPHA3 = Object.fromEntries("ABWAW AFGAF AGOAO AIAAI ALAAX ALBAL ANDAD AREAE ARGAR ARMAM ASMAS ATAAQ ATFTF ATGAG AUSAU AUTAT AZEAZ BDIBI BELBE BENBJ BFABF BGDBD BGRBG BHRBH BHSBS BIHBA BLMBL BLRBY BLZBZ BMUBM BOLBO BRABR BRBBB BRNBN BTNBT BWABW CAFCF CANCA CHECH CHLCL CHNCN CIVCI CMRCM CODCD COGCG COKCK COLCO COMKM CPVCV CRICR CUBCU CUWCW CYMKY CYPCY CZECZ DEUDE DJIDJ DMADM DNKDK DOMDO DZADZ ECUEC EGYEG ERIER ESHEH ESPES ESTEE ETHET FINFI FJIFJ FLKFK FRAFR FROFO FSMFM GABGA GBRGB GEOGE GGYGG GHAGH GIBGI GINGN GMBGM GNBGW GNQGQ GRCGR GRDGD GRLGL GTMGT GUMGU GUYGY HKGHK HMDHM HNDHN HRVHR HTIHT HUNHU IDNID IMNIM INDIN IOTIO IRLIE IRNIR IRQIQ ISLIS ISRIL ITAIT JAMJM JEYJE JORJO JPNJP KAZKZ KENKE KGZKG KHMKH KIRKI KNAKN KORKR KOSXK KWTKW LAOLA LBNLB LBRLR LBYLY LCALC LIELI LKALK LSOLS LTULT LUXLU LVALV MACMO MAFMF MARMA MCOMC MDAMD MDGMG MDVMV MEXMX MHLMH MKDMK MLIML MLTMT MMRMM MNEME MNGMN MNPMP MOZMZ MRTMR MSRMS MUSMU MWIMW MYSMY NAMNA NCLNC NERNE NFKNF NGANG NICNI NIUNU NLDNL NORNO NPLNP NRUNR NZLNZ OMNOM PAKPK PANPA PCNPN PERPE PHLPH PLWPW PNGPG POLPL PRIPR PRKKP PRTPT PRYPY PSEPS PYFPF QATQA ROURO RUSRU RWARW SAUSA SDNSD SENSN SGPSG SGSGS SHNSH SLBSB SLESL SLVSV SMLXX SMRSM SOMSO SPMPM SRBRS SSDSS STPST SURSR SVKSK SVNSI SWESE SWZSZ SXMSX SYCSC SYRSY TCATC TCDTD TGOTG THATH TJKTJ TKMTM TLSTL TONTO TTOTT TUNTN TURTR TUVTV TWNTW TZATZ UGAUG UKRUA URYUY USAUS UZBUZ VATVA VCTVC VENVE VGBVG VIRVI VNMVN VUTVU WLFWF WSMWS XKSXK YEMYE ZAFZA ZMBZM ZWEZW"
  .split(" ").map((p) => [p.slice(0, 3), p.slice(3)]));
function country(code) {
  const c = String(code ?? "").toUpperCase();
  const two = c.length === 3 ? ALPHA3[c] : c;
  if (!/^[A-Z]{2}$/.test(two ?? "")) return "Unknown country";
  return countryNames.of(two);
}

const MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
function fmtDate(d) {
  return `${MONTHS[d.getUTCMonth()]} ${d.getUTCDate()}, ${d.getUTCFullYear()}`;
}
// 서버는 UTC로 쓰고, 브라우저가 보는 사람의 현지 시각으로 바꾼다 (페이지 아래 스크립트).
function timeTag(d) {
  return `<time datetime="${d.toISOString()}">${esc(fmtDate(d))}, ${d.toISOString().slice(11, 16)} UTC</time>`;
}
function dayKey(d) {
  return d.toISOString().slice(0, 10);
}

function money(currency, amount) {
  const sym = currency === "USD" ? "$" : `${currency} `;
  return `${sym}${amount.toFixed(2)}`;
}

// 최근 30일 일별 건수 막대 차트 (인라인 SVG)
function dailyChart(events, now) {
  const days = [];
  for (let i = 29; i >= 0; i--) {
    const d = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate() - i));
    days.push({ key: dayKey(d), date: d, n: 0 });
  }
  const idx = new Map(days.map((d, i) => [d.key, i]));
  for (const e of events) {
    const i = idx.get(dayKey(e.startedAt));
    if (i !== undefined) days[i].n++;
  }
  const max = Math.max(1, ...days.map((d) => d.n));
  const W = 600, H = 120, gap = 4, bw = (W - gap * 29) / 30;
  const bars = days.map((d, i) => {
    const h = d.n === 0 ? 3 : Math.max(8, (d.n / max) * (H - 8));
    const x = i * (bw + gap);
    const cls = d.n === 0 ? "bar zero" : "bar";
    return `<rect class="${cls}" x="${x.toFixed(1)}" y="${(H - h).toFixed(1)}" width="${bw.toFixed(1)}" height="${h.toFixed(1)}" rx="3"><title>${fmtDate(d.date)}: ${d.n}</title></rect>`;
  }).join("");
  const total = days.reduce((s, d) => s + d.n, 0);
  return { total, svg: `<svg viewBox="0 0 ${W} ${H}" role="img" aria-label="Trials per day, last 30 days" preserveAspectRatio="none">${bars}</svg>`,
    from: fmtDate(days[0].date), to: fmtDate(days[29].date) };
}

// 아래 STYLE·아이콘·LOCAL_TIME_SCRIPT는 관리자 페이지(partner_admin_page.js)도 같이 쓴다.
const STYLE = `:root{--bg:#f3f6f8;--card:#fff;--ink:#13202b;--muted:#566573;--line:#e3e9ee;--brand:#1abfbc;--brand-ink:#08706e;--brand-soft:#dff6f5;--bar-zero:#dfe6ec;--on-brand:#06302f}
@media (prefers-color-scheme:dark){:root{--bg:#0e1419;--card:#17202a;--ink:#e8eef3;--muted:#a3b1bf;--line:#2a3745;--brand:#2dd4d0;--brand-ink:#7ee8e5;--brand-soft:#12383a;--bar-zero:#2a3745}}
*{box-sizing:border-box}
body{margin:0;background:var(--bg);color:var(--ink);font:16px/1.5 -apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,Helvetica,Arial,sans-serif}
.wrap{max-width:860px;margin:0 auto;padding:0 16px 40px}
header{display:flex;align-items:center;gap:14px;padding:24px 0 4px}
header img{width:56px;height:56px;border-radius:13px;flex:none}
header p{margin:0;color:var(--muted);font-size:15px}
h1{font-size:26px;line-height:1.2;margin:0}
h2{font-size:19px;margin:0 0 14px}
small{display:block;font-size:13px;color:var(--muted);font-weight:400}
.muted{color:var(--muted);font-size:14px}
.card{background:var(--card);border:1px solid var(--line);border-radius:16px;padding:20px;margin-top:16px}
.top{display:grid;grid-template-columns:3fr 2fr;gap:24px;align-items:center}
.big{font-size:48px;line-height:1.1;font-weight:800;letter-spacing:-.02em;margin:2px 0}
.rates{margin:0;display:grid;gap:10px}
.rates div{display:flex;justify-content:space-between;gap:12px;border-bottom:1px solid var(--line);padding-bottom:10px}
.rates div:last-child{border:0;padding:0}
.rates dt{color:var(--muted);font-size:15px}.rates dd{margin:0;font-weight:700}
.bar-track{height:10px;border-radius:99px;background:var(--line);overflow:hidden;margin:14px 0 8px}
.bar-fill{height:100%;border-radius:99px;background:var(--brand)}
.stats{display:grid;grid-template-columns:repeat(4,1fr);gap:12px;margin-top:16px}
.stats .card{margin:0;padding:16px}
.num{font-size:30px;line-height:1.2;font-weight:700}.num.ok{color:var(--brand-ink)}
.os{display:inline-flex;align-items:center;gap:8px;font-weight:600}
.os small{line-height:1.2}.os svg{width:22px;height:22px;flex:none;fill:var(--ink)}.os.android svg{fill:#2b9a57}
.split{display:flex;flex-wrap:wrap;gap:10px 28px;margin:-4px 0 12px}
.split .os{font-weight:400;color:var(--muted)}.split b{color:var(--ink)}
table{width:100%;border-collapse:collapse;font-size:15px}
th{text-align:left;font-size:13px;font-weight:600;color:var(--muted);padding:0 12px 8px 0}
td{padding:12px 12px 12px 0;border-top:1px solid var(--line);vertical-align:middle}
th:last-child,td:last-child{text-align:right;padding-right:0}
.c-when{white-space:nowrap}.c-amt{font-weight:700}
.mono,.code-name{font-family:ui-monospace,SFMono-Regular,Menlo,Consolas,monospace;font-weight:700;overflow-wrap:anywhere}
.pill{display:inline-block;font-size:13px;font-weight:600;padding:3px 10px;border-radius:99px;background:var(--brand-soft);color:var(--brand-ink);white-space:nowrap}
.pill.ok{background:var(--brand);color:var(--on-brand)}.pill.off{background:var(--line);color:var(--muted)}
.code{display:flex;align-items:center;justify-content:space-between;gap:12px;padding:12px 0;border-top:1px solid var(--line)}
.code:first-of-type{border-top:0;padding-top:0}.code-name{font-size:19px}
.copy{border:1px solid var(--brand-ink);background:transparent;color:var(--brand-ink);font:inherit;font-size:15px;font-weight:600;padding:8px 18px;border-radius:99px;cursor:pointer}
.copy.done{background:var(--brand);color:var(--on-brand)}
details{border-top:1px solid var(--line);margin-top:8px;padding-top:14px}
summary{cursor:pointer;font-weight:600;color:var(--brand-ink)}
.how ol{margin:6px 0 0;padding-left:20px}.how>div{margin-top:14px}.how a{color:var(--brand-ink);font-weight:600}
.chart svg{width:100%;height:110px;display:block}.bar{fill:var(--brand)}.bar.zero{fill:var(--bar-zero)}
.axis{display:flex;justify-content:space-between;margin-top:6px}
.empty{padding:20px 0;text-align:center;color:var(--muted)}
footer{margin-top:24px;font-size:14px;color:var(--muted);text-align:center}
@media (max-width:640px){
.top{grid-template-columns:1fr}.stats{grid-template-columns:1fr 1fr}
thead{display:none}tr{display:grid;grid-template-columns:1fr auto;gap:6px 12px;padding:14px 0;border-top:1px solid var(--line)}
tr:first-child{border-top:0;padding-top:0}td{border:0;padding:0}
.c-when{order:1}.c-st{order:2;text-align:right}.c-os{order:3}.c-amt{order:4;align-self:center}.c-code{order:5;grid-column:1/-1}.c-code small{display:inline;margin-left:8px}}`;

const LOCAL_TIME_SCRIPT = `try{
  var f=new Intl.DateTimeFormat('en-US',{month:'short',day:'numeric',year:'numeric',hour:'numeric',minute:'2-digit'});
  document.querySelectorAll('time').forEach(function(t){t.textContent=f.format(new Date(t.getAttribute('datetime')))});
  var z=document.getElementById('tz');if(z)z.textContent='Times are in your local time ('+f.resolvedOptions().timeZone+').';
}catch(e){}`;

const APPLE = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M16.6 12.7c0-2.4 2-3.6 2.1-3.7-1.1-1.7-2.9-1.9-3.5-1.9-1.5-.2-2.9.9-3.7.9-.8 0-1.9-.9-3.1-.8-1.6 0-3.1.9-3.9 2.4-1.7 2.9-.4 7.2 1.2 9.5.8 1.2 1.7 2.4 3 2.4 1.2 0 1.7-.8 3.1-.8s1.9.8 3.1.8c1.3 0 2.1-1.2 2.9-2.3.9-1.3 1.3-2.6 1.3-2.7 0 0-2.5-1-2.5-3.8zM14.2 5.6c.7-.8 1.1-1.9 1-3-.9 0-2.1.6-2.8 1.4-.6.7-1.1 1.8-1 2.9 1.1.1 2.1-.5 2.8-1.3z"/></svg>';
const ANDROID = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M17.5 9.3l1.8-3.1a.4.4 0 0 0-.7-.4l-1.8 3.2A11 11 0 0 0 12 8c-1.7 0-3.4.4-4.8 1L5.4 5.8a.4.4 0 0 0-.7.4l1.8 3.1A10 10 0 0 0 1.5 17.500h21a10 10 0 0 0-5-8.200zM7.200 14.700a1 1 0 1 1 0-2 1 1 0 0 1 0 2zm9.600 0a1 1 0 1 1 0-2 1 1 0 0 1 0 2z"/></svg>';
const platform = (p) => p === "ios"
  ? `<span class="os">${APPLE}<span>iPhone<small>App Store</small></span></span>`
  : `<span class="os android">${ANDROID}<span>Android<small>Google Play</small></span></span>`;

// payouts: 주인이 업체에 이미 보낸 지급 기록 [{ amount, paidAt: Date }]. 비어 있으면 화면은 예전과 똑같다.
function renderPartnerPage({ partner, events, now = new Date(), payouts = [] }) {
  const reward = Number(partner.rewardPerTrial ?? 1);
  const convReward = Number(partner.rewardPerConversion ?? 3);
  const minPayout = Number(partner.minPayout ?? 10);
  const currency = partner.currency ?? "USD";
  const total = events.length;
  const converted = events.filter((e) => e.status === "paid").length;
  const active = events.filter((e) => e.status === "trial" && !e.trialCanceled).length;
  const ended = events.filter((e) => e.status === "expired" || e.status === "refunded" || (e.status === "trial" && e.trialCanceled)).length;
  const earned = total * reward + converted * convReward;      // 확정: 체험 시작 + 유료 전환
  const potential = active * convReward;                         // 진행 중인 체험이 전환되면 추가될 금액
  const paidOut = payouts.reduce((s, p) => s + Math.round(Number(p.amount) * 100), 0) / 100;
  const balance = earned - paidOut;                              // 아직 못 받은 금액 (최소 지급액 판단 기준)
  const toGo = Math.max(0, minPayout - balance);
  const pct = Math.max(0, Math.min(100, (balance / minPayout) * 100));
  const byCode = {};
  for (const e of events) byCode[e.code] = (byCode[e.code] ?? 0) + 1;
  const codes = partner.codes ?? [];
  const hasApple = (partner.appleOffers ?? []).length > 0;
  const chart = dailyChart(events, now);

  const ios = events.filter((e) => e.platform === "ios").length;
  const android = total - ios;

  const codeCards = codes.map((c) => `
    <div class="code">
      <div>
        <div class="code-name">${esc(c)}</div>
        <div class="muted">${byCode[c] ?? 0} ${(byCode[c] ?? 0) === 1 ? "trial" : "trials"} started</div>
      </div>
      <button class="copy" type="button" data-code="${esc(c)}">Copy</button>
    </div>`).join("");

  const label = { trial: "In trial", paid: "Paid", expired: "Expired", refunded: "Refunded" };
  const rows = events.slice(0, 50).map((e) => {
    const st = e.status === "trial" && e.trialCanceled ? "Cancelled" : (label[e.status] ?? "In trial");
    const cls = e.status === "paid" ? "pill ok" : (e.status === "trial" && !e.trialCanceled ? "pill" : "pill off");
    const amount = reward + (e.status === "paid" ? convReward : 0);
    return `
    <tr>
      <td class="c-when">${timeTag(e.startedAt)}${e.status === "paid" && e.convertedAt ? `<small>Paid ${timeTag(e.convertedAt)}</small>` : ""}</td>
      <td class="c-os">${platform(e.platform)}</td>
      <td class="c-code"><span class="mono">${esc(e.code)}</span><small>${esc(country(e.regionCode))}</small></td>
      <td class="c-st"><span class="${cls}">${esc(st)}</span></td>
      <td class="c-amt">${esc(money(currency, amount))}</td>
    </tr>`;
  }).join("");

  const payoutRows = payouts.map((p) => `
    <tr>
      <td class="c-when">${timeTag(p.paidAt)}</td>
      <td class="c-amt">${esc(money(currency, Number(p.amount)))}</td>
    </tr>`).join("");

  const payoutLine = balance >= minPayout
    ? `You've reached the ${esc(money(currency, minPayout))} payout minimum. Paid monthly via PayPal.`
    : `${esc(money(currency, toGo))} to go until the ${esc(money(currency, minPayout))} payout minimum. Unpaid balance carries forward.`;

  return `<!doctype html>
<html lang="en"><head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="robots" content="noindex,nofollow"><meta name="color-scheme" content="light dark">
<title>Travelog partner dashboard</title>
<link rel="icon" href="${LOGO}">
<style>
${STYLE}
</style></head>
<body><div class="wrap">
<header><img src="${LOGO}" alt="Travelog"><div><h1>${esc(partner.name)}</h1><p>Travelog partner dashboard</p></div></header>

<section class="card top">
  <div>
    <div class="muted">Confirmed earnings</div>
    <div class="big">${esc(money(currency, earned))}</div>
    ${potential > 0 ? `<div class="muted">+ ${esc(money(currency, potential))} if active trials convert</div>` : ""}
    <div class="bar-track" role="progressbar" aria-label="Progress to payout minimum" aria-valuemin="0" aria-valuemax="100" aria-valuenow="${pct.toFixed(0)}"><div class="bar-fill" style="width:${pct.toFixed(1)}%"></div></div>
    <div class="muted">${payoutLine}</div>
  </div>
  <dl class="rates">
    <div><dt>Each trial started</dt><dd>${esc(money(currency, reward))}</dd></div>
    <div><dt>When a trial becomes paid</dt><dd>+ ${esc(money(currency, convReward))}</dd></div>
    <div><dt>Payout</dt><dd>Monthly, PayPal</dd></div>${payouts.length ? `
    <div><dt>Paid to you so far</dt><dd>${esc(money(currency, paidOut))}</dd></div>` : ""}
  </dl>
</section>

<section class="stats">
  <div class="card"><div class="num">${total}</div><div class="muted">Trials started</div></div>
  <div class="card"><div class="num">${active}</div><div class="muted">In trial now</div></div>
  <div class="card"><div class="num ok">${converted}</div><div class="muted">Became paid</div></div>
  <div class="card"><div class="num">${ended}</div><div class="muted">Cancelled or expired</div></div>
</section>

${payouts.length ? `<section class="card">
  <h2>Payments sent to you</h2>
  <table><thead><tr><th>Sent</th><th>Amount</th></tr></thead><tbody>${payoutRows}</tbody></table>
  <p class="muted">If a paid subscription is refunded after you were paid, that amount is taken off your next payout.</p>
</section>

` : ""}<section class="card">
  <h2>Sign-ups with your codes</h2>
  ${rows ? `<div class="split"><span class="os">${APPLE}<span>iPhone <b>${ios}</b></span></span><span class="os android">${ANDROID}<span>Android <b>${android}</b></span></span></div>
  <table><thead><tr><th>Started</th><th>Device</th><th>Code</th><th>Status</th><th>Earned</th></tr></thead><tbody>${rows}</tbody></table>
  <p class="muted">Only subscriptions started with your codes are listed. <span id="tz">Times are in UTC.</span>${total > 50 ? ` Showing the latest 50 of ${total}.` : ""}</p>`
    : '<div class="empty">No sign-ups yet. They appear here within minutes of a trial starting.</div>'}
</section>

<section class="card">
  <h2>Your codes</h2>
  ${codeCards || '<div class="empty">No codes assigned yet.</div>'}
  <details class="how"><summary>How people redeem a code</summary>
    <div><b>Android</b>
    <ol><li>Open the Travelog app and tap <b>Go Premium</b>.</li>
    <li>On the payment sheet, open the payment method and tap <b>Redeem code</b>.</li>
    <li>Enter the code, then confirm to start the free trial.</li></ol></div>
    ${hasApple ? `<div><b>iPhone</b>
    <ol><li>Open the App Store, tap your profile picture, then <b>Redeem Gift Card or Code</b>, and enter the code. Or open the code's link below on the iPhone.</li>
    <li>Confirm the free trial, then open Travelog.</li></ol>
    ${codes.map((c) => `<div><a href="https://apps.apple.com/redeem?ctx=offercodes&amp;id=6760092556&amp;code=${encodeURIComponent(c)}">iPhone link for ${esc(c)}</a></div>`).join("")}</div>` : ""}
    <div class="muted">Codes are for people who haven't subscribed to Travelog Premium before. The trial renews into an annual plan unless cancelled.</div>
  </details>
</section>

<section class="card">
  <h2>Trials per day, last 30 days: ${chart.total}</h2>
  <div class="chart">${chart.svg}<div class="axis muted"><span>${esc(chart.from)}</span><span>${esc(chart.to)}</span></div></div>
</section>

<footer>Updated ${timeTag(now)}</footer>
</div>
<script>
${LOCAL_TIME_SCRIPT}
document.querySelectorAll('.copy').forEach(function(b){b.addEventListener('click',function(){
  var t=b.getAttribute('data-code');
  var done=function(){b.textContent='Copied';b.classList.add('done');setTimeout(function(){b.textContent='Copy';b.classList.remove('done')},1500)};
  if(navigator.clipboard&&navigator.clipboard.writeText){navigator.clipboard.writeText(t).then(done,function(){})}
})});
</script>
</body></html>`;
}

module.exports = { renderPartnerPage, esc, country, timeTag, fmtDate, money, dailyChart, platform, APPLE, ANDROID, STYLE, LOCAL_TIME_SCRIPT, LOGO };
