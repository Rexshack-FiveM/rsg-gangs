// The gang page and the small panel for a fight. It only shows what the server sends and asks for changes.
const app = document.getElementById('app')
const hud = document.getElementById('hud')
const START = { tab: 'zones', people: null, confirm: null, busy: false, colour: 1 }
const S = { labels: {}, data: null, fields: {}, ...START }

function h(tag, props, ...kids) {
  const el = document.createElement(tag)
  for (const [k, v] of Object.entries(props || {})) {
    if (v === undefined || v === null || v === false) continue
    if (k === 'class') el.className = v
    else if (k.startsWith('on')) el.addEventListener(k.slice(2), v)
    else if (k.includes('-')) el.setAttribute(k, v)
    else el[k] = v
  }
  for (const kid of kids.flat(Infinity)) if (kid !== null && kid !== undefined && kid !== false) el.append(kid)
  return el
}

const NS = 'http://www.w3.org/2000/svg'
const PATHS = { flag: 'M5 21V4M5 4h12l-2.500 4 2.500 4H5', close: 'M6 6l12 12M18 6L6 18' }
function icon(name) {
  const svg = document.createElementNS(NS, 'svg')
  svg.setAttribute('viewBox', '0 0 24 24')
  svg.setAttribute('aria-hidden', 'true')
  const path = document.createElementNS(NS, 'path')
  path.setAttribute('d', PATHS[name])
  svg.append(path)
  return svg
}

const list = (x) => (Array.isArray(x) ? x : []) // an empty Lua table can arrive as an object
const t = (key, ...args) => args.reduce((text, a) => text.replace(/%[sd]/, () => a), S.labels[key] ?? key).replaceAll('%%', '%')
const money = (n) => '$' + Number(n || 0).toLocaleString('en-US')

async function post(name, data = {}) {
  try {
    const res = await fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', body: JSON.stringify(data) })
    return (await res.json()) || { ok: false, err: 'err_generic' }
  } catch {
    return { ok: false, err: 'err_generic' }
  }
}

function toast(text, good) {
  app.querySelector('.toast')?.remove()
  const el = h('div', { class: good ? 'toast good' : 'toast', role: 'alert' }, text)
  app.append(el)
  setTimeout(() => el.remove(), 4500)
}

// One request at a time; afterwards the page is read again.
async function act(name, data) {
  if (S.busy) return
  S.busy = true
  S.confirm = null
  draw()
  const res = await post(name, data)
  if (!res.close) {
    const again = await post('page')
    if (again.ok) S.data = again
  }
  S.busy = false
  S.people = null
  if (res.ok) S.fields = {}
  draw()
  if (!res.ok || res.msg) toast(t(res.ok ? res.msg : res.err || 'err_generic', ...list(res.args)), res.ok)
}

const button = (cls, text, onclick, disabled) => h('button', { class: ('btn ' + cls).trim(), onclick, disabled: disabled || S.busy }, text)
// The first press asks, the second does it.
function sure(id, cls, text, question, go, disabled) {
  if (S.confirm === id) return button('stop', question, go, disabled)
  return button(cls, text, () => { S.confirm = id; draw() }, disabled)
}
function field(id, label, props) {
  return h('input', { class: 'field small', type: 'text', maxLength: 9, value: S.fields[id] ?? '', placeholder: label, 'aria-label': label, oninput: (e) => { S.fields[id] = e.target.value }, ...props })
}
const number = (id) => { const n = Math.floor(Number(S.fields[id])); return Number.isFinite(n) && String(S.fields[id] ?? '').trim() !== '' ? n : -1 }

function bar(label, value, max, text) {
  const fill = h('i')
  fill.style.width = Math.max(0, Math.min(100, value / Math.max(1, max) * 100)) + '%'
  return h('div', {}, h('div', { class: 'fact' }, h('span', {}, label), h('b', {}, text ?? `${value} / ${max}`)), h('div', { class: 'bar' }, fill))
}
const card = (...kids) => h('div', { class: 'card' }, ...kids)
const heading = (title, small, ...right) => h('div', { class: 'top' }, h('div', { class: 'name' }, title, small ? h('small', {}, small) : null), ...right)
const chip = (cls, text) => h('span', { class: ('chip ' + cls).trim() }, text)
function dot(colour) {
  const el = h('span', { class: 'dot', 'aria-hidden': 'true' })
  el.style.background = colour || '#6b7280'
  return el
}

/* without a gang */
function startPage(d) {
  const s = d.start
  const why = s.blocked ? t('err_job') : s.wait ? t('err_rejoin', s.wait) : s.full ? t('err_max_gangs') : null
  const invites = list(d.invites)
  return [invites.length ? [h('h2', {}, t('ui_invites')), card(invites.map((g) => h('div', { class: 'row' }, h('div', { class: 'name' }, `${g.name} [${g.tag}]`, h('small', {}, t('ui_members_n', g.members))),
    button('', t('ui_refuse'), () => act('answer', { id: g.id, yes: false })), button('go', t('ui_join'), () => act('answer', { id: g.id, yes: true }), Boolean(s.blocked || s.wait)))))] : null,
  h('h2', {}, t('ui_start')), h('p', { class: 'help' }, t('ui_start_help')),
  why ? h('p', { class: 'notice' }, why) : null,
  card(h('label', { class: 'form' }, h('span', {}, t('ui_name')), field('name', t('ui_name_help'), { class: 'field text', maxLength: 24 })),
    h('label', { class: 'form' }, h('span', {}, t('ui_tag')), field('tag', t('ui_tag_help'), { class: 'field text', maxLength: 4 })),
    h('div', { class: 'form' }, h('span', {}, t('ui_colour')), h('div', { class: 'colours', role: 'radiogroup', 'aria-label': t('ui_colour') }, list(d.colours).map((c, i) => {
      const on = S.colour === i + 1
      const el = h('button', { class: 'colour', role: 'radio', 'aria-checked': String(on), title: t('colour_' + (i + 1)), 'aria-label': t('colour_' + (i + 1)), onclick: () => { S.colour = i + 1; draw() } }, on ? '✓' : '')
      el.style.background = c.hex
      return el
    }))),
    h('div', { class: 'acts' }, sure('start', 'go', t('ui_start_for', money(s.price)), t('ui_pay_sure', money(s.price)), () => act('start', { name: S.fields.name ?? '', tag: S.fields.tag ?? '', colour: S.colour, price: s.price }), Boolean(why))))]
}

/* tabs of a gang */
function zoneCard(z, d) {
  const here = d.here?.key === z.key ? d.here : null
  const fight = (kind) => {
    const f = here[kind] || {}
    return h('div', { class: 'row' }, h('div', { class: 'name' }, t('ui_' + kind), h('small', {}, f.err ? t(f.err, ...list(f.args)) : t(`ui_${kind}_help`))),
      sure(kind, 'go', t('ui_begin'), t('ui_sure'), () => act('fight', { zone: z.key, kind }), Boolean(f.err)))
  }
  const el = card(h('div', { class: 'top' }, dot(z.colour), h('div', { class: 'name' }, z.label, h('small', {}, t(z.npc ? 'ui_held_npc' : 'ui_held', z.holder))),
    z.fight ? chip('bad', t('ui_fight')) : z.mine ? chip('good', t('ui_yours')) : null,
    button('', t('ui_show'), async () => { const res = await post('show', { key: z.key }); toast(t(res.ok ? res.msg : res.err, ...list(res.args)), res.ok) })),
  h('div', { class: 'bars' }, bar(t('ui_influence'), z.points, 100),
    list(z.rivals).length ? h('div', { class: 'fact' }, h('span', {}, t('ui_rivals')), h('b', {}, list(z.rivals).map((r) => `${r.name} ${r.points}`).join(', '))) : null),
  h('div', { class: 'chips' }, z.protect ? chip('', t('ui_protected', z.protect)) : null, z.awake === false ? chip('', t('ui_asleep')) : null,
    !z.mine && !z.protect && z.points >= d.need ? chip('good', t('ui_ready')) : null),
  here ? [z.npc ? fight('hit') : null, z.mine ? null : fight('takeover')] : null)
  if (here) el.classList.add('here')
  return el
}
function tabZones(d) {
  const rank = (z) => (d.here?.key === z.key ? 0 : z.fight ? 1 : z.mine ? 2 : z.points > 0 ? 3 : 4)
  const zones = [...list(d.zones)].sort((a, b) => rank(a) - rank(b) || b.points - a.points || a.label.localeCompare(b.label))
  return [h('p', { class: 'help' }, t('ui_zones_help', d.need), h('small', {}, t('ui_zones_count', d.held, d.maxZones))), zones.map((z) => zoneCard(z, d))]
}

async function findPeople() {
  const res = await post('nearby')
  S.people = res.ok ? list(res.people) : []
  draw()
}
function tabMembers(d) {
  const may = (right) => d.grade >= d.rights[right]
  const members = list(d.members)
  return [h('h2', {}, t('ui_members', members.length, d.maxMembers)),
    card(members.map((m) => h('div', { class: 'row' }, h('div', { class: 'name' }, m.name, h('small', {}, `${t('rank_' + m.grade)} · ${t(m.online ? 'ui_online' : 'ui_offline')}`)),
      m.me || !may('manage') ? null : [
        m.grade < 3 ? button('', t('ui_promote'), () => act('rank', { cid: m.cid, grade: m.grade + 1 })) : sure('lead_' + m.cid, '', t('ui_lead'), t('ui_sure'), () => act('rank', { cid: m.cid, grade: 4 })),
        m.grade > 1 ? button('', t('ui_demote'), () => act('rank', { cid: m.cid, grade: m.grade - 1 })) : null],
      !m.me && may('kick') && m.grade < d.grade ? sure('kick_' + m.cid, '', t('ui_kick'), t('ui_sure'), () => act('kick', { cid: m.cid })) : null))),
    may('invite') && members.length < d.maxMembers ? card(heading(t('ui_invite'), t('ui_invite_help'), S.people ? null : button('', t('ui_find'), findPeople)),
      S.people ? h('div', { class: 'people' }, S.people.length ? S.people.map((p) => h('div', { class: 'person' }, h('span', {}, p.name), button('go', t('ui_invite'), () => act('invite', { target: p.id })))) : h('small', {}, t('ui_nobody'))) : null) : null,
    h('h2', {}, t('ui_ranks')), card(['4', '3', '2', '1'].map((r) => h('div', { class: 'row' }, h('div', { class: 'name' }, t('rank_' + r), h('small', {}, Object.keys(d.rights).filter((k) => d.rights[k] <= Number(r)).map((k) => t('right_' + k)).join(', ') || t('right_none')))))),
    h('h2', {}, t('ui_leave')),
    d.grade === 4 ? card(heading(t('ui_disband'), t('ui_disband_help'), sure('disband', '', t('ui_disband'), t('ui_sure'), () => act('disband'))))
      : card(heading(t('ui_leave'), t('ui_leave_help'), sure('leave', '', t('ui_leave'), t('ui_sure'), () => act('leave'))))]
}

function tabMoney(d) {
  const log = list(d.log)
  return [card(heading(t('ui_bank'), t('ui_bank_help'), h('div', { class: 'price' }, money(d.gang.bank))),
    h('div', { class: 'acts' }, field('amount', t('ui_amount'), { inputMode: 'numeric' }), button('go', t('ui_deposit'), () => act('deposit', { amount: number('amount') })),
      d.grade >= d.rights.withdraw ? button('', t('ui_withdraw'), () => act('withdraw', { amount: number('amount') })) : null)),
  card(bar(t('ui_cut'), d.cutToday, d.cutMax, `${money(d.cutToday)} / ${money(d.cutMax)}`), h('small', {}, t('ui_cut_help', d.cut))),
  card(heading(t('ui_hideout'), t(d.gang.hideout ? 'ui_hideout_have' : 'ui_hideout_help'),
    d.grade >= d.rights.hideout ? sure('hideout', '', t(d.gang.hideout ? 'ui_hideout_move' : 'ui_hideout_set', money(d.hideoutPrice)), t('ui_pay_sure', money(d.hideoutPrice)), () => act('hideout', { price: d.hideoutPrice })) : null)),
  h('h2', {}, t('ui_history')),
  log.length ? card(log.map((l) => h('div', { class: 'row' }, h('div', { class: 'name' }, t('log_' + l.kind) + (l.text ? ': ' + l.text : ''), h('small', {}, [l.name, new Date(l.created * 1000).toLocaleString()].filter(Boolean).join(' · '))),
    l.amount ? h('b', {}, money(l.amount)) : null))) : h('p', { class: 'help' }, t('ui_no_history'))]
}

const TABS = { zones: tabZones, members: tabMembers, money: tabMoney }

function draw() {
  const d = S.data
  if (!d) return
  const close = t('ui_close')
  const scroll = app.querySelector('.view')?.scrollTop || 0
  const label = document.activeElement?.getAttribute?.('aria-label')
  const logo = h('div', { class: 'logo' }, icon('flag'))
  if (d.gang) logo.style.background = d.gang.colour
  app.replaceChildren(
    h('div', { class: 'head' }, logo, h('h1', {}, d.gang ? `${d.gang.name} [${d.gang.tag}]` : t('ui_title'), h('small', {}, d.gang ? t('rank_' + d.grade) : t('ui_none'))),
      h('button', { class: 'x', title: close, 'aria-label': close, onclick: () => post('close') }, icon('close'))),
    d.gang ? h('div', { class: 'tabs', role: 'tablist' }, Object.keys(TABS).map((k) => h('button', { class: 'btn', role: 'tab', 'aria-selected': String(S.tab === k),
      onclick: () => { S.tab = k; S.confirm = null; draw(); app.querySelector('.view').scrollTop = 0 } }, t('tab_' + k)))) : '',
    h('div', { class: 'view' }, ...[d.gang ? TABS[S.tab](d) : startPage(d)].flat(Infinity).filter(Boolean)))
  app.querySelector('.view').scrollTop = scroll
  if (label) [...app.querySelectorAll('[aria-label]')].find((el) => el.getAttribute('aria-label') === label)?.focus()
}

function drawHud(d) {
  hud.replaceChildren(...(d ? [h('div', { class: 'box', role: 'status' }, h('b', {}, d.title), h('small', {}, d.text), list(d.rows).map((r) => h('div', { class: 'fact' }, h('span', {}, r[0]), h('b', {}, r[1]))),
    list(d.bars).map((b) => bar(b[0], b[1], b[2])))] : []))
}

window.addEventListener('message', ({ data }) => {
  if (data.action === 'close') app.hidden = true
  if (data.action === 'open') {
    Object.assign(S, START, { labels: data.labels, data: data.data, fields: {} })
    app.hidden = false
    draw()
    app.querySelector('.view').scrollTop = 0
  }
  if (data.action === 'hud') drawHud(data.data)
})
window.addEventListener('keydown', (e) => { if (e.key === 'Escape' && !app.hidden) post('close') })
