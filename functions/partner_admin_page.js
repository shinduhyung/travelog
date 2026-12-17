// 앱 주인 전용 관리자 페이지 HTML (partner_admin.js가 사용). 디자인은 업체 페이지(partner_page.js)와 같은 것을 쓴다.
// 유저 id·이메일 등 개인정보는 받지도 그리지도 않는다.

const {
  esc, country, timeTag, fmtDate, money, dailyChart, platform, APPLE, ANDROID, STYLE, LOCAL_TIME_SCRIPT, LOGO,
} = require("./partner_page");

const PARTNER_PAGE_URL = "https://us-central1-proboscis-2025.cloudfunctions.net/partnerStats?t=";
const MAX_ROWS = 500;

const ADMIN_STYLE = `
.wrap{max-width:960px}
a{color:var(--brand-ink);font-weight:600}
.scroll{overflow-x:auto}
.partners th,.partners td{text-align:right;padding-left:0}
.partners th:first-child,.partners td:first-child{text-align:left}
.partners tfoot td{font-weight:700;border-top:2px solid var(--line)}
.partners .pay{font-weight:700;white-space:nowrap}
.btn{border:1px solid var(--brand-ink);background:transparent;color:var(--brand-ink);font:inherit;font-size:13px;font-weight:600;padding:4px 12px;border-radius:99px;cursor:pointer;margin-top:6px;white-space:nowrap}
.notice{background:var(--brand-soft);color:var(--brand-ink);border-radius:12px;padding:12px 16px;margin-top:16px;font-weight:600}
.test details{border:0;margin:0;padding:0}
@media (max-width:640px){
.c-who{order:0;grid-column:1/-1;font-weight:700}
.partners tbody tr,.partners tfoot tr{display:grid;grid-template-columns:1fr 1fr 1fr;gap:10px 12px}
.partners td,.partners th:first-child,.partners td:first-child,.partners td:last-child{text-align:left}
.partners td::before{content:attr(data-label);display:block;font-size:13px;color:var(--muted);font-weight:400}
.partners .p-name{grid-column:1/-1}.partners .p-name::before{content:none}
}`;

const NOTICES = {
  paid: "Payment recorded.",
  undone: "Payment record removed. The amount is due again.",
  stale: "Nothing changed: the amount was different by then. Check the numbers below.",
};

// 업체마다 통화가 다를 수 있어 통화별로 따로 더한다.
function total(rows, key) {
  const by = new Map();
  for (const r of rows) by.set(r.currency, (by.get(r.currency) ?? 0) + Math.round(r[key] * 100));
  if (!by.size) by.set("USD", 0);
  return [...by].map(([c, v]) => money(c, v / 100)).join(" + ");
}
const count = (rows, key) => rows.reduce((s, r) => s + r[key], 0);

function partnerCell(r) {
  const link = r.token
    ? `<a href="${PARTNER_PAGE_URL}${encodeURIComponent(r.token)}" target="_blank" rel="noreferrer">Open partner page</a>` : "";
  return `<td class="p-name"><b>${esc(r.name)}</b><small class="mono">${esc(r.codes.join(", "))}</small><small>${link}</small></td>`;
}

function payCell(r) {
  const notes = [];
  if (r.carried > 0) notes.push(`${money(r.currency, r.carried)} carried forward`);
  if (r.carried < 0) notes.push(`${money(r.currency, -r.carried)} to deduct next time`);
  if (r.waiting > 0) notes.push(`+ ${money(r.currency, r.waiting)} later`);
  const msg = `Record that you sent ${money(r.currency, r.payNow)} to ${r.name}? This only saves a note. It does not send money.`;
  const button = r.payNow > 0 ? `<form method="post" data-msg="${esc(msg)}" onsubmit="return confirm(this.dataset.msg)">
      <input type="hidden" name="action" value="pay"><input type="hidden" name="partnerId" value="${esc(r.id)}"><input type="hidden" name="amount" value="${r.payNow.toFixed(2)}">
      <button class="btn" type="submit">Record payment</button></form>` : "";
  return `<td data-label="To pay"><span class="pay">${esc(money(r.currency, r.payNow))}</span>${notes.map((n) => `<small>${esc(n)}</small>`).join("")}${button}</td>`;
}

function partnerTable(rows) {
  const body = rows.map((r) => `
    <tr>${partnerCell(r)}
      <td data-label="Trials">${r.trials}</td>
      <td data-label="In trial">${r.active}</td>
      <td data-label="Paid">${r.converted}</td>
      <td data-label="Ended">${r.ended}</td>
      <td data-label="Earned">${esc(money(r.currency, r.earned))}</td>
      <td data-label="Paid out">${esc(money(r.currency, r.paidOut))}</td>
      ${payCell(r)}
    </tr>`).join("");
  return `<div class="scroll"><table class="partners">
    <thead><tr><th>Partner</th><th>Trials</th><th>In trial</th><th>Paid</th><th>Ended</th><th>Earned</th><th>Paid out</th><th>To pay</th></tr></thead>
    <tbody>${body}</tbody>
    <tfoot><tr><td class="p-name">Total</td>
      <td data-label="Trials">${count(rows, "trials")}</td><td data-label="In trial">${count(rows, "active")}</td>
      <td data-label="Paid">${count(rows, "converted")}</td><td data-label="Ended">${count(rows, "ended")}</td>
      <td data-label="Earned">${esc(total(rows, "earned"))}</td><td data-label="Paid out">${esc(total(rows, "paidOut"))}</td>
      <td data-label="To pay">${esc(total(rows, "payNow"))}</td></tr></tfoot>
  </table></div>`;
}

const STATUS = { trial: "In trial", paid: "Paid", expired: "Expired", refunded: "Refunded" };
function signupTable(events, rowById) {
  const rows = events.slice(0, MAX_ROWS).map((e) => {
    const p = rowById.get(e.partnerId);
    const st = e.status === "trial" && e.trialCanceled ? "Cancelled" : (STATUS[e.status] ?? "In trial");
    const cls = e.status === "paid" ? "pill ok" : (e.status === "trial" && !e.trialCanceled ? "pill" : "pill off");
    const amount = p.rewardPerTrial + (e.status === "paid" ? p.rewardPerConversion : 0);
    return `
    <tr>
      <td class="c-when">${timeTag(e.startedAt)}${e.status === "paid" && e.convertedAt ? `<small>Paid ${timeTag(e.convertedAt)}</small>` : ""}</td>
      <td class="c-who">${esc(p.name)}</td>
      <td class="c-os">${platform(e.platform)}</td>
      <td class="c-code"><span class="mono">${esc(e.code)}</span><small>${esc(country(e.regionCode))}</small></td>
      <td class="c-st"><span class="${cls}">${esc(st)}</span></td>
      <td class="c-amt">${esc(money(p.currency, amount))}</td>
    </tr>`;
  }).join("");
  const ios = events.filter((e) => e.platform === "ios").length;
  return `<div class="split"><span class="os">${APPLE}<span>iPhone <b>${ios}</b></span></span><span class="os android">${ANDROID}<span>Android <b>${events.length - ios}</b></span></span></div>
  <table><thead><tr><th>Started</th><th>Partner</th><th>Device</th><th>Code</th><th>Status</th><th>Earned</th></tr></thead><tbody>${rows}</tbody></table>
  ${events.length > MAX_ROWS ? `<p class="muted">Showing the latest ${MAX_ROWS} of ${events.length}.</p>` : ""}`;
}

function paymentTable(payouts, rowById) {
  const rows = payouts.map((x) => `
    <tr>
      <td class="c-when">${timeTag(x.paidAt)}</td>
      <td class="c-who">${esc(rowById.get(x.partnerId).name)}</td>
      <td class="c-amt">${esc(money(x.currency ?? "USD", x.amount))}</td>
      <td class="c-st"><form method="post" data-msg="Remove this payment record? The amount will show as due again." onsubmit="return confirm(this.dataset.msg)">
        <input type="hidden" name="action" value="void"><input type="hidden" name="payoutId" value="${esc(x.id)}">
        <button class="btn" type="submit">Undo</button></form></td>
    </tr>`).join("");
  return `<table><thead><tr><th>Recorded</th><th>Partner</th><th>Amount</th><th></th></tr></thead><tbody>${rows}</tbody></table>`;
}

function renderAdminPage(s, { notice = "" } = {}) {
  const { rows, testRows, events, testEvents, rowById, payouts, now, payoutDate } = s;
  const chart = dailyChart(events, now);
  const due = rows.filter((r) => r.payNow > 0).length;
  const anyWaiting = rows.some((r) => r.waiting > 0);

  return `<!doctype html>
<html lang="en"><head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="robots" content="noindex,nofollow"><meta name="color-scheme" content="light dark"><meta name="referrer" content="no-referrer">
<title>Travelog partner admin</title>
<link rel="icon" href="${LOGO}">
<style>
${STYLE}${ADMIN_STYLE}
</style></head>
<body><div class="wrap">
<header><img src="${LOGO}" alt="Travelog"><div><h1>All partners</h1><p>Travelog partner admin · ${rows.length} ${rows.length === 1 ? "partner" : "partners"}</p></div></header>
${NOTICES[notice] ? `<div class="notice" role="status">${esc(NOTICES[notice])}</div>` : ""}

<section class="card top">
  <div>
    <div class="muted">To pay at the next payout · ${esc(fmtDate(payoutDate))}</div>
    <div class="big">${esc(total(rows, "payNow"))}</div>
    ${anyWaiting ? `<div class="muted">+ ${esc(total(rows, "waiting"))} in conversion rewards, payable at a later month end</div>` : ""}
    <div class="muted">${due ? `${due} ${due === 1 ? "partner has" : "partners have"} reached the payout minimum.` : "Nothing to pay yet. Balances under the minimum carry forward."}</div>
  </div>
  <dl class="rates">
    <div><dt>Total rewards earned</dt><dd>${esc(total(rows, "earned"))}</dd></div>
    <div><dt>Paid out so far</dt><dd>${esc(total(rows, "paidOut"))}</dd></div>
    <div><dt>Carried forward</dt><dd>${esc(total(rows, "carried"))}</dd></div>
  </dl>
</section>

<section class="stats">
  <div class="card"><div class="num">${count(rows, "trials")}</div><div class="muted">Trials started</div></div>
  <div class="card"><div class="num">${count(rows, "active")}</div><div class="muted">In trial now</div></div>
  <div class="card"><div class="num ok">${count(rows, "converted")}</div><div class="muted">Became paid</div></div>
  <div class="card"><div class="num">${count(rows, "ended")}</div><div class="muted">Cancelled or expired</div></div>
</section>

<section class="card">
  <h2>By partner</h2>
  ${rows.length ? partnerTable(rows) : '<div class="empty">No real partners yet. Test data is listed at the bottom.</div>'}
</section>

<section class="card">
  <h2>All sign-ups</h2>
  ${events.length ? signupTable(events, rowById) : '<div class="empty">No sign-ups yet.</div>'}
</section>

<section class="card">
  <h2>Trials per day, last 30 days: ${chart.total}</h2>
  <div class="chart">${chart.svg}<div class="axis muted"><span>${esc(chart.from)}</span><span>${esc(chart.to)}</span></div></div>
</section>

<section class="card">
  <h2>Payments you recorded</h2>
  ${payouts.length ? paymentTable(payouts, rowById) : '<div class="empty">None yet. After you send money on PayPal, press "Record payment" next to that partner.</div>'}
  <p class="muted">Trial rewards are payable at the next month end. Conversion rewards are payable at the end of the month after the conversion. Refunds are left out; a refund after payment is taken off the next payout. Months are counted in UTC.</p>
</section>

${testRows.length || testEvents.length ? `<section class="card test">
  <details class="how"><summary>Test data, not counted above (${testEvents.length} ${testEvents.length === 1 ? "sign-up" : "sign-ups"})</summary>
    ${testRows.map((r) => `<div><b>${esc(r.name)}</b> <small class="mono">${esc(r.codes.join(", "))}</small>${r.token ? `<a href="${PARTNER_PAGE_URL}${encodeURIComponent(r.token)}" target="_blank" rel="noreferrer">Open partner page</a>` : ""}</div>`).join("")}
    <div>${testEvents.length ? signupTable(testEvents, rowById) : ""}</div>
  </details>
</section>` : ""}

<footer>Updated ${timeTag(now)}. <span id="tz">Times are in UTC.</span></footer>
</div>
<script>
${LOCAL_TIME_SCRIPT}
</script>
</body></html>`;
}

module.exports = { renderAdminPage };
