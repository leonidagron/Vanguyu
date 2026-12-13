// Письма «Вангую!»: новый вопрос и «приём закрывается».
// Один и тот же код потом переезжает в Google Apps Script.
const C = { p:'#4b17c8', a:'#dcf54a', k:'#ff2e93', cr:'#fff6e6', ink:'#17121f', mute:'#5b5368' };
const F = "Montserrat,'Helvetica Neue',Arial,sans-serif";
const esc = s => String(s ?? '').replace(/[&<>"]/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));

function face(p, size) {
  if (!p.avatar) return `<table role="presentation" cellpadding="0" cellspacing="0" border="0"><tr><td width="${size}" height="${size}" align="center" valign="middle" style="width:${size}px;height:${size}px;border-radius:50%;border:3px solid ${C.ink};background:${p.color};font-family:${F};font-size:${Math.round(size*.36)}px;font-weight:900;color:${C.ink}">${esc(p.initials || p.name[0])}</td></tr></table>`;
  return `<img src="${esc(p.avatar)}" width="${size}" height="${size}" alt="${esc(p.name)}" style="display:block;width:${size}px;height:${size}px;border-radius:50%;border:3px solid ${C.ink};background:${p.color}">`;
}
function button(text, url) {
  return `<table role="presentation" cellpadding="0" cellspacing="0" border="0" align="center"><tr>
<td bgcolor="${C.k}" style="background:${C.k};border:3px solid ${C.ink};border-radius:999px;box-shadow:4px 4px 0 ${C.ink}">
<a href="${esc(url)}" style="display:inline-block;padding:15px 34px;font-family:${F};font-size:19px;font-weight:900;color:#ffffff;text-decoration:none;letter-spacing:.01em">${text}</a>
</td></tr></table>`;
}
function stat(label, value) {
  return `<td width="33%" valign="top" style="padding:0 4px"><table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0"><tr>
<td style="background:#ffffff;border:2.5px solid ${C.ink};border-radius:14px;padding:10px 6px;text-align:center;font-family:${F}">
<div style="font-size:11px;font-weight:700;color:${C.mute};text-transform:uppercase;letter-spacing:.06em">${label}</div>
<div style="font-size:20px;font-weight:900;color:${C.ink};margin-top:2px;white-space:nowrap">${value}</div></td></tr></table></td>`;
}
function voters(d) {
  if (!d.voters.length) return `<p style="margin:14px 0 0;font-family:${F};font-size:14px;font-weight:600;color:${C.mute};text-align:center">Пока никто не вангонул — будь первым!</p>`;
  const faces = d.voters.map(v => `<td style="padding:0 3px">${face(v, 34)}</td>`).join('');
  return `<table role="presentation" align="center" cellpadding="0" cellspacing="0" border="0" style="margin-top:14px"><tr>${faces}
<td style="padding-left:8px;font-family:${F};font-size:14px;font-weight:700;color:${C.ink}">уже вангуют</td></tr></table>`;
}
function options(d) {
  if (!d.options || !d.options.length) return '';
  return `<table role="presentation" align="center" cellpadding="0" cellspacing="0" border="0" style="margin:14px auto 0"><tr><td style="font-family:${F};text-align:center">` +
    d.options.map(o => `<span style="display:inline-block;margin:3px;padding:6px 12px;border:2px solid ${C.ink};border-radius:999px;background:#ffffff;font-size:14px;font-weight:700;color:${C.ink}">${esc(o)}</span>`).join('') +
    `</td></tr></table>`;
}

function frame({ preheader, badge, badgeBg, badgeColor, body, settings }) {
  return `<!DOCTYPE html><html lang="ru"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="color-scheme" content="light only"><meta name="supported-color-schemes" content="light only">
<link href="https://fonts.googleapis.com/css2?family=Montserrat:wght@600;700;900&display=swap" rel="stylesheet">
<title>Вангую!</title></head>
<body style="margin:0;padding:0;background:${C.p}">
<div style="display:none;max-height:0;overflow:hidden;opacity:0">${esc(preheader)}</div>
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" bgcolor="${C.p}" style="background:${C.p}">
<tr><td align="center" style="padding:26px 12px 30px">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="max-width:560px">
<tr><td align="center" style="padding-bottom:6px;font-family:${F};font-size:46px;line-height:1;font-weight:900;color:${C.a};letter-spacing:-.02em;text-shadow:4px 4px 0 ${C.ink}">Вангую!</td></tr>
<tr><td align="center" style="padding-bottom:18px;font-family:${F};font-size:14px;font-weight:700;color:#ffffff">Будущее покажет, кто прав</td></tr>
<tr><td style="background:${C.cr};border:3px solid ${C.ink};border-radius:26px;box-shadow:7px 7px 0 ${C.ink};padding:22px 20px 24px">
<table role="presentation" align="center" cellpadding="0" cellspacing="0" border="0" style="margin-bottom:16px"><tr>
<td style="background:${badgeBg};border:2.5px solid ${C.ink};border-radius:999px;padding:6px 16px;font-family:${F};font-size:13px;font-weight:900;color:${badgeColor};text-transform:uppercase;letter-spacing:.08em">${badge}</td></tr></table>
${body}
</td></tr>
<tr><td align="center" style="padding-top:20px;font-family:${F};font-size:12px;font-weight:600;line-height:1.5;color:#d9ccff">
Письмо пришло, потому что ты в «Вангую!».<br>
<a href="${esc(settings)}" style="color:#ffffff;font-weight:800">Какие письма получать</a> — в разделе «Мои прогнозы».</td></tr>
</table></td></tr></table></body></html>`;
}

function question(d) {
  return `<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0"><tr>
<td width="76" valign="top">${face(d.author, 64)}</td>
<td valign="middle" style="font-family:${F}">
<div style="font-size:15px;font-weight:700;color:${C.mute}">${esc(d.author.name)} спрашивает:</div>
<div style="font-size:24px;line-height:1.2;font-weight:900;color:${C.ink};margin-top:4px">${esc(d.emoji)} ${esc(d.title)}</div>
</td></tr></table>
${d.note ? `<p style="margin:12px 0 0;font-family:${F};font-size:15px;font-weight:600;line-height:1.45;color:${C.ink}">${esc(d.note)}</p>` : ''}
${options(d)}`;
}

function renderNew(d) {
  const body = question(d) + `
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="margin-top:18px"><tr>
${stat('Тип', esc(d.type_label))}${stat('Приём до', esc(d.deadline_short))}${stat('В банке', d.pot + ' ф.')}</tr></table>
${voters(d)}
<div style="height:20px;line-height:20px">&nbsp;</div>
${button('Вангую! →', d.url)}
<p style="margin:14px 0 0;font-family:${F};font-size:13px;font-weight:600;color:${C.mute};text-align:center">У тебя ${d.balance} фишек. Приём прогнозов закроется ${esc(d.deadline_long)}.</p>`;
  return {
    subject: `${d.emoji} ${d.author.name} спрашивает: ${d.title}`,
    html: frame({ preheader: `Новый вопрос в «Вангую!». Приём до ${d.deadline_long}.`, badge: 'Новый вопрос', badgeBg: C.a, badgeColor: C.ink, body, settings: d.settings_url })
  };
}

function renderClosing(d) {
  const mine = d.my_bet
    ? `<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="margin-top:16px"><tr>
<td style="background:#ffffff;border:2.5px solid ${C.ink};border-radius:16px;padding:12px 14px;font-family:${F};font-size:15px;font-weight:700;color:${C.ink};text-align:center">
Твой прогноз: <b style="font-weight:900">${esc(d.my_bet.value)}</b> <span style="white-space:nowrap">· ставка ${d.my_bet.stake} ф.</span><br>
<span style="font-size:13px;font-weight:600;color:${C.mute}">Передумал? Ещё можно поменять.</span></td></tr></table>`
    : `<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="margin-top:16px"><tr>
<td style="background:${C.a};border:2.5px solid ${C.ink};border-radius:16px;padding:12px 14px;font-family:${F};font-size:16px;font-weight:900;color:${C.ink};text-align:center">
Ты ещё не вангонул!<br><span style="font-size:13px;font-weight:700">Без прогноза в раздаче не участвуешь.</span></td></tr></table>`;
  const body = `
<p style="margin:0 0 16px;font-family:${F};font-size:30px;line-height:1.05;font-weight:900;color:${C.k};text-align:center">Осталось ${esc(d.left)}</p>
${question(d)}
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="margin-top:18px"><tr>
${stat('Закроется', esc(d.deadline_short))}${stat('В банке', d.pot + ' ф.')}${stat('Ванганули', d.voted + ' из ' + d.total)}</tr></table>
${voters(d)}${mine}
<div style="height:20px;line-height:20px">&nbsp;</div>
${button(d.my_bet ? 'Открыть вопрос →' : 'Успеть вангануть →', d.url)}`;
  return {
    subject: `⏳ Осталось ${d.left}: ${d.emoji} ${d.title}`,
    html: frame({ preheader: d.my_bet ? `Приём закроется ${d.deadline_long}. Твой прогноз: ${d.my_bet.value}.` : `Приём закроется ${d.deadline_long}, а ты ещё не вангонул.`, badge: 'Приём закрывается', badgeBg: C.k, badgeColor: '#ffffff', body, settings: d.settings_url })
  };
}

if (typeof module !== 'undefined') module.exports = { renderNew, renderClosing };

// ───────────── Рассылка «Вангую!» ─────────────
// Запустите setup один раз: скрипт сам получит ключ от базы и будет проверять её каждые 5 минут.
// Для проверки — testLetters (три пробных письма вам).
const SITE = 'https://leonidagron.github.io/Vanguyu/';
const PHOTOS = ['leonid', 'katerina', 'ilya', 'lin', 'masha'];
const MONTHS = ['января','февраля','марта','апреля','мая','июня','июля','августа','сентября','октября','ноября','декабря'];
const MON = ['янв','фев','мар','апр','мая','июн','июл','авг','сен','окт','ноя','дек'];
const TYPES = { yesno: 'Да / нет', date: 'Дата', option: 'Вариант', number: 'Число' };

function plural(n, one, few, many) { const a = n % 10, b = n % 100; return n + ' ' + (a == 1 && b != 11 ? one : a >= 2 && a <= 4 && (b < 12 || b > 14) ? few : many); }
function mskParts(date) {
  const t = new Date(date.getTime() + 3 * 3600 * 1000); // Москва: UTC+3 круглый год
  return { d: t.getUTCDate(), m: t.getUTCMonth(), y: t.getUTCFullYear(), hm: ('0' + t.getUTCHours()).slice(-2) + ':' + ('0' + t.getUTCMinutes()).slice(-2) };
}
function fmtShort(date) { const p = mskParts(date); return p.d + ' ' + MON[p.m] + ', ' + p.hm; }
function fmtLong(date) { const p = mskParts(date); return p.d + ' ' + MONTHS[p.m] + ' в ' + p.hm; }
function fmtLeft(date, now) {
  const h = (date - now) / 3600000;
  if (h >= 24) return plural(Math.round(h / 24), 'день', 'дня', 'дней');
  if (h >= 1) return plural(Math.round(h), 'час', 'часа', 'часов');
  return 'меньше часа';
}
function fmtValue(q, v) {
  if (q.type == 'yesno') return v == 'yes' ? 'Да' : v == 'no' ? 'Нет' : v;
  if (q.type == 'date') { const m = /^(\d{4})-(\d{2})-(\d{2})/.exec(v); return m ? (+m[3]) + ' ' + MONTHS[+m[2] - 1] + ' ' + m[1] : v; }
  if (q.type == 'number') return v + (q.unit ? ' ' + q.unit : '');
  return v;
}
function person(p) { return { name: p.name, color: p.color, initials: p.initials, avatar: PHOTOS.indexOf(p.id) >= 0 ? SITE + 'av/' + p.id + '.jpg' : '' }; }

function letter(item, now) {
  const q = item.q, dl = new Date(q.deadline);
  const d = {
    author: person(q.author), emoji: q.emoji, title: q.title, type_label: TYPES[q.type] || q.type,
    options: q.type == 'option' ? (q.options || []) : [],
    deadline_short: fmtShort(dl), deadline_long: fmtLong(dl), left: fmtLeft(dl, now || new Date()),
    pot: q.pot, voted: q.voted, total: q.total, voters: (q.voters || []).map(person),
    balance: item.balance, url: SITE + '#q-' + q.id, settings_url: SITE + '#me',
    my_bet: item.my_bet ? { value: fmtValue(q, item.my_bet.value), stake: item.my_bet.stake } : null
  };
  const m = item.kind == 'new' ? renderNew(d) : renderClosing(d);
  m.text = (item.kind == 'new' ? d.author.name + ' спрашивает: ' : 'Осталось ' + d.left + ': ') + q.title + '\nПриём прогнозов до ' + d.deadline_long + '.\n' + d.url;
  return m;
}

function config() {
  const js = UrlFetchApp.fetch(SITE + 'config.js', { muteHttpExceptions: true }).getContentText();
  const url = /url\s*:\s*['"]([^'"]+)/.exec(js), key = /anonKey\s*:\s*['"]([^'"]+)/.exec(js);
  if (!url || !key) throw new Error('Не нашёл адрес базы в config.js');
  return { url: url[1].replace(/\/$/, ''), key: key[1] };
}

// Запускается сама раз в 5 минут (после setup).
function rpc(c, fn, args) {
  return UrlFetchApp.fetch(c.url + '/rest/v1/rpc/' + fn, {
    method: 'post', contentType: 'application/json', muteHttpExceptions: true,
    headers: { apikey: c.key, Authorization: 'Bearer ' + c.key }, payload: JSON.stringify(args || {})
  });
}
function secret(c) {
  const props = PropertiesService.getScriptProperties();
  let s = props.getProperty('SECRET');
  if (!s) {
    const r = rpc(c, 'mail_claim', {});
    if (r.getResponseCode() != 200) throw new Error('Ключ рассылки уже забран другим скриптом. Сбросьте его в Supabase (см. README). ' + r.getContentText().slice(0, 120));
    s = JSON.parse(r.getContentText());
    if (typeof s != 'string' || s.length < 20) throw new Error('База не выдала ключ рассылки: ' + r.getContentText().slice(0, 120));
    props.setProperty('SECRET', s);
  }
  return s;
}

function check() {
  const c = config(), SECRET = secret(c);
  const r = rpc(c, 'mail_pull', { p_secret: SECRET });
  if (r.getResponseCode() != 200) throw new Error('База ответила ' + r.getResponseCode() + ': ' + r.getContentText().slice(0, 200));
  const items = JSON.parse(r.getContentText()), now = new Date();
  if (!Array.isArray(items)) throw new Error('Странный ответ базы: ' + r.getContentText().slice(0, 200));
  items.forEach(function (it) {
    try { const m = letter(it, now); MailApp.sendEmail({ to: it.to, subject: m.subject, htmlBody: m.html, body: m.text, name: 'Вангую!' }); }
    catch (e) { console.error('Не ушло письмо на ' + it.to + ': ' + e); }
  });
  if (items.length) console.log('Отправлено писем: ' + items.length);
}

// Запустите один раз: включает проверку каждые 5 минут.
function setup() {
  ScriptApp.getProjectTriggers().forEach(function (t) { if (t.getHandlerFunction() == 'check') ScriptApp.deleteTrigger(t); });
  ScriptApp.newTrigger('check').timeBased().everyMinutes(5).create();
  check();
  console.log('Готово: рассылка проверяет базу каждые 5 минут.');
}

// Пробные письма себе — посмотреть, как выглядят.
function testLetters() {
  const me = Session.getEffectiveUser().getEmail(), now = new Date();
  const P = function (id, name, color, initials) { return { id: id, name: name, color: color, initials: initials }; };
  const kat = P('katerina', 'Катерина', '#dcf54a', 'К'), lin = P('lin', 'Лин', '#ff2e93', 'Лин'), masha = P('masha', 'Маша', '#b58cf5', 'М'), ilya = P('ilya', 'Илья', '#ff9a1f', 'И');
  const q = { id: 1, title: 'Илья приедет на Новый год вовремя?', type: 'yesno', emoji: '🎄', deadline: new Date(now.getTime() + 26 * 3600000).toISOString(), author: kat, pot: 150, voted: 2, total: 5, voters: [lin, masha] };
  [{ kind: 'new', q: q, balance: 1100, my_bet: null },
   { kind: 'close', q: Object.assign({}, q, { deadline: new Date(now.getTime() + 23.5 * 3600000).toISOString(), voters: [lin, masha, ilya], voted: 3, pot: 600 }), balance: 1100, my_bet: null },
   { kind: 'close', q: Object.assign({}, q, { deadline: new Date(now.getTime() + 23.5 * 3600000).toISOString(), voters: [lin, masha, ilya], voted: 3, pot: 600 }), balance: 1000, my_bet: { value: 'no', stake: 100 } }
  ].forEach(function (it) { const m = letter(it, now); MailApp.sendEmail({ to: me, subject: '[проба] ' + m.subject, htmlBody: m.html, body: m.text, name: 'Вангую!' }); });
  console.log('Три пробных письма ушли на ' + me);
}
