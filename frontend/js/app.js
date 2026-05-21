let selectedPlayer = null;
let currentData = { overall: {summary: {}, players: []}, matches: [], days: [], tournament: {}, settings: {}, warnings: [] };
let selectedDay = null;
let latestPlayersForCompare = [];
let selectedComparePlayers = [];
let activeClassFilter = "all";

function isUnknownWinner(match) {
  const winner = String(match?.winner ?? '').trim().toLowerCase();
  return winner === '' || winner === '-' || winner === 'unknown' || winner === 'none' || winner === 'null' || winner.startsWith('unknown ');
}

function markUnknownWinner(match) {
  const copy = { ...(match || {}) };
  if (isUnknownWinner(copy)) {
    copy.winner = 'Unknown (Might be map restart)';
    copy.possible_restart = true;
  }
  return copy;
}

function visibleMatchesFrom(matches, settings = currentData.settings || {}) {
  const showUnknown = settings.show_unknown_winner_rounds === false;
  return (matches || [])
    .filter(row => showUnknown || !isUnknownWinner(row.match || {}))
    .map(row => ({ ...row, match: showUnknown ? markUnknownWinner(row.match || {}) : (row.match || {}) }));
}

function visibleDaysFrom(days, settings = currentData.settings || {}) {
  const matches = [];
  (days || []).forEach(day => (day.matches || []).forEach(row => matches.push(row)));
  return groupDays(visibleMatchesFrom(matches, settings));
}

function safeText(value, fallback = '-') { return value === undefined || value === null || value === '' ? fallback : value; }
function escapeHtml(value) { return String(value ?? '').replace(/[&<>'"]/g, ch => ({'&':'&amp;','<':'&lt;','>':'&gt;',"'":'&#39;','"':'&quot;'}[ch])); }
function scoreText(scores) {
  if (!scores || typeof scores !== 'object') return '-';
  const parts = Object.entries(scores).map(([team, score]) => `${team}: ${score}`);
  return parts.length ? parts.join('  |  ') : '-';
}
function sum(players, key) { return players.reduce((a,p)=>a+Number(p[key]||0),0); }

function setupTabs() {
  document.querySelectorAll('.tab').forEach(button => {
    button.addEventListener('click', () => {
      document.querySelectorAll('.tab').forEach(item => item.classList.remove('active'));
      document.querySelectorAll('.tab-page').forEach(item => item.classList.remove('active'));
      button.classList.add('active');
      document.getElementById(button.dataset.tab).classList.add('active');
    });
  });
}

function applyManualJsonVisibility(settings = {}) {
  const enabled = !!settings.manual_json_enabled;
  document.body.classList.toggle('manual-json-off', !enabled);
  const checkbox = document.getElementById('manualJsonEnabled');
  if (checkbox) checkbox.checked = enabled;
}

async function loadDashboard() {
  const response = await fetch('/api/dashboard');
  currentData = await response.json();
  if (!response.ok || currentData.error) throw new Error(currentData.error || 'Dashboard API failed');
  const visibleMatches = visibleMatchesFrom(currentData.matches || [], currentData.settings || {});
  const days = groupDays(visibleMatches);
  renderOverall(currentData.overall || {summary:{},players:[]});
  renderDayList(days);
  renderTournament(currentData.tournament || {});
  renderSettings(currentData.settings || {}, currentData.scan_results || []);
  if ((currentData.overall?.players || []).length) selectPlayer(currentData.overall.players[0]);
  if (days.length) renderDayDetails(days[0]);
  else renderDayDetails({day: 1, rounds: 0, maps: [], winners: [], matches: []});
}

function groupDays(matches) {
  const groups = {};
  (matches || []).forEach(row => {
    const day = Number(row.day || 1);
    if (!groups[day]) groups[day] = { day, rounds: 0, maps: [], winners: [], matches: [] };
    groups[day].matches.push(row);
    groups[day].rounds += 1;
    const map = row.match?.map_name || 'Unknown';
    const winner = row.match?.winner || '-';
    if (!groups[day].maps.includes(map)) groups[day].maps.push(map);
    if (winner !== '-' && !groups[day].winners.includes(winner)) groups[day].winners.push(winner);
  });
  return Object.values(groups).sort((a,b)=>a.day-b.day);
}

function renderOverall(overall) {
  const summary = overall.summary || {};
  document.getElementById('winnerStamp').textContent = `TOP IMPACT: ${safeText(summary.top_player, 'NONE')}`;
  document.getElementById('overallMatches').textContent = summary.total_matches ?? 0;
  document.getElementById('overallPlayers').textContent = summary.total_players ?? 0;
  document.getElementById('overallMaps').textContent = (summary.maps || []).join(', ') || '-';
  document.getElementById('overallTopScore').textContent = summary.top_worthy_score ?? 0;
  renderPlayers(overall.players || []);
}

function renderPlayers(players) {
  const root = document.getElementById('playerCards');
  root.innerHTML = '';
  latestPlayersForCompare = players || [];
  renderClassFilter(players || []);
  const visiblePlayers = (players || []).filter(p => activeClassFilter === 'all' || String(p.class || '').toLowerCase() === activeClassFilter || (p.class_breakdown || []).some(c => String(c.class || '').toLowerCase() === activeClassFilter));
  renderComparePanel();
  if (!visiblePlayers.length) {
    root.innerHTML = '<div class="empty-state">No players found for this class filter.</div>';
    return;
  }
  visiblePlayers.forEach(player => {
    const key = player.steam_id || player.name;
    const checked = selectedComparePlayers.some(p => (p.steam_id || p.name) === key);
    const extraStats = Number(player.destructions||0) + Number(player.dominations||0) + Number(player.revenges||0) + Number(player.invulns||0) + Number(player.teleports||0) + Number(player.backstabs||0) + Number(player.sentry_kills||0) + Number(player.teleporter_uses||0);
    const card = document.createElement('article');
    card.className = 'player-card neutral' + (checked ? ' compare-selected' : '');
    card.innerHTML = `
      <div class="player-card-actions overall-card-actions">
        <span class="overall-card-spacer"></span>
        <label class="card-compare-check" title="Compare this player">
          <input type="checkbox" ${checked ? 'checked' : ''}> Compare
        </label>
      </div>
      <div class="player-top">
        <div><div class="player-name">${escapeHtml(player.name)}</div><span class="class-pill">${escapeHtml(player.class)}</span></div>
        <div class="score">${player.worthy_score}</div>
      </div>
      <div class="stat-row"><span>Role Impact</span><span>${escapeHtml(player.impact_title || player.worthy_title)}</span></div>
      <div class="stat-row"><span>Matches</span><span>${player.matches_played || 1}</span></div>
      <div class="stat-row"><span>K / D / A</span><span>${player.kills} / ${player.deaths} / ${player.assists}</span></div>
      <div class="stat-row"><span>Teams Played</span><span>${escapeHtml(player.teams_played || player.team || '-')}</span></div>
      <div class="stat-row"><span>Damage / Heal</span><span>${player.damage} / ${player.healing}</span></div>
      ${extraStats ? `<div class="stat-row"><span>Special Impact</span><span>${Number(player.destructions||0)} dest • ${Number(player.teleports||0) + Number(player.teleporter_uses||0)} tp • ${Number(player.backstabs||0)} stab</span></div>` : ''}
    `;
    card.querySelector('input').addEventListener('click', event => {
      event.stopPropagation();
      toggleComparePlayer(player, event.target.checked);
    });
    card.addEventListener('mouseenter', () => previewPlayer(player));
    card.addEventListener('mouseleave', restoreSpiderPanel);
    card.onclick = () => selectPlayer(player);
    root.appendChild(card);
  });
}

function renderClassBreakdown(c) {
  const isEngineer = String(c.class || '').toLowerCase() === 'engineer';
  return `
    <div class="class-break-card">
      <div class="class-break-head"><b>+ ${escapeHtml(c.class || 'Unknown')}</b><strong>${safeText(c.worthy_score, 0)}</strong></div>
      <div class="stat-row"><span>K / D / A</span><span>${Number(c.kills||0)} / ${Number(c.deaths||0)} / ${Number(c.assists||0)}</span></div>
      <div class="stat-row"><span>Damage / Heal</span><span>${Number(c.damage||0)} / ${Number(c.healing||0)}</span></div>
      <div class="stat-row"><span>Objective</span><span>${Number(c.captures||0)} cap • ${Number(c.defenses||0)} def</span></div>
      ${isEngineer ? `<div class="stat-row"><span>Engineer Utility</span><span>${Number(c.sentry_kills||0)} sentry kills • ${Number(c.teleporter_uses||c.teleports||0)} teleports</span></div>
      <div class="stat-row"><span>Builds</span><span>${Number(c.sentry_builds||0)} sentry • ${Number(c.dispenser_builds||0)} dispenser • ${Number(c.teleporter_builds||0)} teleporter</span></div>` : ''}
      ${Number(c.backstabs||0) ? `<div class="stat-row"><span>Backstabs</span><span>${Number(c.backstabs||0)}</span></div>` : ''}
      ${Number(c.invulns||0) ? `<div class="stat-row"><span>Invulns</span><span>${Number(c.invulns||0)}</span></div>` : ''}
    </div>`;
}

function renderClassFilter(players) {
  const select = document.getElementById('classFilter');
  if (!select) return;
  const classSet = new Set();
  (players || []).forEach(p => {
    if (p.class) classSet.add(String(p.class));
    (p.class_breakdown || []).forEach(c => { if (c.class) classSet.add(String(c.class)); });
  });
  const classes = [...classSet].filter(Boolean).sort();
  const current = activeClassFilter;
  select.innerHTML = '<option value="all">All Classes</option>' + classes.map(cls => `<option value="${escapeHtml(cls.toLowerCase())}">${escapeHtml(cls)}</option>`).join('');
  select.value = current;
  select.onchange = () => {
    activeClassFilter = select.value || 'all';
    renderPlayers(latestPlayersForCompare || []);
  };
}

function toggleComparePlayer(player, checked) {
  const key = player.steam_id || player.name;
  selectedComparePlayers = selectedComparePlayers.filter(p => (p.steam_id || p.name) !== key);
  if (checked) {
    if (selectedComparePlayers.length >= 2) selectedComparePlayers.shift();
    selectedComparePlayers.push(player);
  }
  renderPlayers(latestPlayersForCompare || []);
}

function renderComparePanel() {
  const panel = document.getElementById('playerComparePanel');
  const result = document.getElementById('playerCompareResult');
  if (!panel || !result) return;
  panel.classList.toggle('hidden', selectedComparePlayers.length !== 2);
  if (selectedComparePlayers.length === 2) updatePlayerComparison();
  else if (selectedPlayer) {
    selectPlayer(selectedPlayer);
  }
}

function renderCompareControls(players) { renderClassFilter(players || []); renderComparePanel(); }

function playerCompareStat(label, a, b, suffix = '') {
  const aNum = Number(a || 0);
  const bNum = Number(b || 0);
  let note = 'Even';
  if (aNum > bNum) note = 'Player 1 leads';
  if (bNum > aNum) note = 'Player 2 leads';
  return `<div class="compare-stat-row"><span>${escapeHtml(label)}</span><b>${escapeHtml(a)}${suffix}</b><em>${escapeHtml(note)}</em><b>${escapeHtml(b)}${suffix}</b></div>`;
}

function updatePlayerComparison() {
  const panel = document.getElementById('playerComparePanel');
  const result = document.getElementById('playerCompareResult');
  const profileText = document.getElementById('profileText');
  if (!panel || !result) return;
  if (selectedComparePlayers.length !== 2) {
    panel.classList.add('hidden');
    return;
  }
  panel.classList.remove('hidden');
  const [a, b] = selectedComparePlayers;
  const supportA = Number(a.healing || 0) + Number(a.assists || 0) * 250;
  const supportB = Number(b.healing || 0) + Number(b.assists || 0) * 250;
  const objectiveA = Number(a.captures || 0) * 500 + Number(a.defenses || 0) * 350;
  const objectiveB = Number(b.captures || 0) * 500 + Number(b.defenses || 0) * 350;
  const combatA = Number(a.damage || 0) + Number(a.kills || 0) * 200;
  const combatB = Number(b.damage || 0) + Number(b.kills || 0) * 200;
  const specialA = Number(a.destructions||0)+Number(a.teleports||0)+Number(a.backstabs||0)+Number(a.sentry_kills||0);
  const specialB = Number(b.destructions||0)+Number(b.teleports||0)+Number(b.backstabs||0)+Number(b.sentry_kills||0);
  const verdicts = [];
  verdicts.push(combatA === combatB ? 'Combat pressure is close.' : `${combatA > combatB ? a.name : b.name} has stronger combat pressure.`);
  verdicts.push(supportA === supportB ? 'Support value is close.' : `${supportA > supportB ? a.name : b.name} has stronger support value.`);
  verdicts.push(objectiveA === objectiveB ? 'Objective value is close.' : `${objectiveA > objectiveB ? a.name : b.name} has stronger objective value.`);
  if (profileText) {
    profileText.innerHTML = `<b>Comparing 2 Players</b><br><span class="compare-red-dot">■</span> Player A: ${escapeHtml(a.name)}<br><span class="compare-cyan-dot">■</span> Player B: ${escapeHtml(b.name)}<br><br>Radar uses red for Player A and cyan for Player B.`;
  }
  drawRadarCompare(a, b);
  result.innerHTML = `
    <div class="compare-name-row compare-name-colored">
      <div class="compare-a"><b>${escapeHtml(a.name)}</b><span>${escapeHtml(a.class)} • ${escapeHtml(a.impact_title || '-')}</span></div>
      <strong>VS</strong>
      <div class="compare-b"><b>${escapeHtml(b.name)}</b><span>${escapeHtml(b.class)} • ${escapeHtml(b.impact_title || '-')}</span></div>
    </div>
    ${playerCompareStat('Worthy', a.worthy_score, b.worthy_score)}
    ${playerCompareStat('K / D / A', `${a.kills}/${a.deaths}/${a.assists}`, `${b.kills}/${b.deaths}/${b.assists}`)}
    ${playerCompareStat('Damage', a.damage, b.damage)}
    ${playerCompareStat('Healing', a.healing, b.healing)}
    ${playerCompareStat('Accuracy', a.accuracy, b.accuracy, '%')}
    ${playerCompareStat('Special', specialA, specialB)}
    <div class="compare-verdict">${verdicts.map(escapeHtml).join('<br>')}</div>
  `;
}

function renderProfilePlayer(player, isHover = false) {
  const profileText = document.getElementById('profileText');
  if (!player || !profileText) return;
  profileText.innerHTML = `
    ${isHover ? '<span class="hover-preview-pill">Hover Preview</span><br>' : ''}
    <b>${escapeHtml(player.name)}</b><br>
    Main Class: ${escapeHtml(player.class)}<br>
    Teams Played: ${escapeHtml(player.teams_played || player.team || '-')}<br>
    Matches Played: ${player.matches_played || 1}<br>
    Worthy Score: ${player.worthy_score}/100<br>
    Role Impact: ${escapeHtml(player.impact_title || player.worthy_title)}<br><br>
    ${escapeHtml(player.impact_reason || player.funny_verdict || 'No verdict generated yet.')}
  `;
  drawRadar(player.radar || {});
}

function previewPlayer(player) {
  // While hovering cards, the spider card previews that player immediately.
  // It does not change compare selection; mouse leave restores comparison/selected state.
  renderProfilePlayer(player, true);
}

function restoreSpiderPanel() {
  if (selectedComparePlayers.length === 2) {
    updatePlayerComparison();
  } else if (selectedPlayer) {
    renderProfilePlayer(selectedPlayer, false);
  }
}

function selectPlayer(player) {
  selectedPlayer = player;
  if (selectedComparePlayers.length === 2) { updatePlayerComparison(); return; }
  renderProfilePlayer(player, false);
}

function drawRadar(radar) {
  const canvas = document.getElementById('radar');
  const ctx = canvas.getContext('2d');
  ctx.clearRect(0, 0, canvas.width, canvas.height);
  const preferredLabels = ['Aim', 'Damage', 'Survival', 'Teamwork', 'Objective', 'Consistency'];
  const labels = preferredLabels.filter(label => radar[label] !== undefined);
  if (!labels.length) return;
  const values = labels.map(label => Number(radar[label] || 0));
  const cx = canvas.width / 2, cy = canvas.height / 2, radius = 115, steps = 5;
  ctx.lineWidth = 2;
  ctx.font = '900 13px Arial';
  ctx.textAlign = 'center';
  for (let s = 1; s <= steps; s++) {
    ctx.beginPath();
    const r = radius * (s / steps);
    labels.forEach((label, i) => {
      const angle = -Math.PI / 2 + (i * 2 * Math.PI / labels.length);
      const x = cx + Math.cos(angle) * r;
      const y = cy + Math.sin(angle) * r;
      if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
    });
    ctx.closePath(); ctx.strokeStyle = 'rgba(37, 27, 22, 0.25)'; ctx.stroke();
  }
  labels.forEach((label, i) => {
    const angle = -Math.PI / 2 + (i * 2 * Math.PI / labels.length);
    ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(cx + Math.cos(angle) * radius, cy + Math.sin(angle) * radius);
    ctx.strokeStyle = 'rgba(37, 27, 22, 0.18)'; ctx.stroke();
    ctx.fillStyle = '#251b16'; ctx.fillText(label, cx + Math.cos(angle) * (radius + 35), cy + Math.sin(angle) * (radius + 25));
  });
  ctx.beginPath();
  values.forEach((value, i) => {
    const angle = -Math.PI / 2 + (i * 2 * Math.PI / labels.length);
    const r = radius * (value / 100);
    const x = cx + Math.cos(angle) * r, y = cy + Math.sin(angle) * r;
    if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
  });
  ctx.closePath(); ctx.fillStyle = 'rgba(176, 68, 46, 0.42)'; ctx.strokeStyle = '#b0442e'; ctx.lineWidth = 4; ctx.fill(); ctx.stroke();
}

function drawRadarCompare(playerA, playerB) {
  const radarA = playerA.radar || {};
  const radarB = playerB.radar || {};
  const canvas = document.getElementById('radar');
  const ctx = canvas.getContext('2d');
  ctx.clearRect(0, 0, canvas.width, canvas.height);
  const preferredLabels = ['Aim', 'Damage', 'Survival', 'Teamwork', 'Objective', 'Consistency'];
  const labelSet = new Set([...Object.keys(radarA), ...Object.keys(radarB)]);
  const labels = preferredLabels.filter(label => labelSet.has(label));
  if (!labels.length) return;
  const cx = canvas.width / 2, cy = canvas.height / 2, radius = 105, steps = 5;
  ctx.lineWidth = 2;
  ctx.font = '900 13px Arial';
  ctx.textAlign = 'center';
  for (let s = 1; s <= steps; s++) {
    ctx.beginPath();
    const r = radius * (s / steps);
    labels.forEach((label, i) => {
      const angle = -Math.PI / 2 + (i * 2 * Math.PI / labels.length);
      const x = cx + Math.cos(angle) * r;
      const y = cy + Math.sin(angle) * r;
      if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
    });
    ctx.closePath(); ctx.strokeStyle = 'rgba(37, 27, 22, 0.25)'; ctx.stroke();
  }
  labels.forEach((label, i) => {
    const angle = -Math.PI / 2 + (i * 2 * Math.PI / labels.length);
    ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(cx + Math.cos(angle) * radius, cy + Math.sin(angle) * radius);
    ctx.strokeStyle = 'rgba(37, 27, 22, 0.18)'; ctx.stroke();
    ctx.fillStyle = '#251b16'; ctx.fillText(label, cx + Math.cos(angle) * (radius + 35), cy + Math.sin(angle) * (radius + 25));
  });
  function plot(radar, stroke, fill) {
    ctx.beginPath();
    labels.forEach((label, i) => {
      const value = Number(radar[label] || 0);
      const angle = -Math.PI / 2 + (i * 2 * Math.PI / labels.length);
      const r = radius * (value / 100);
      const x = cx + Math.cos(angle) * r, y = cy + Math.sin(angle) * r;
      if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
    });
    ctx.closePath(); ctx.fillStyle = fill; ctx.strokeStyle = stroke; ctx.lineWidth = 4; ctx.fill(); ctx.stroke();
  }
  plot(radarA, '#b0442e', 'rgba(176,68,46,0.28)');
  plot(radarB, '#14b8d4', 'rgba(20,184,212,0.24)');
  ctx.textAlign = 'left';
  ctx.font = '900 13px Arial';
  ctx.fillStyle = '#b0442e'; ctx.fillText(`■ ${playerA.name}`, 16, canvas.height - 30);
  ctx.fillStyle = '#008ca8'; ctx.fillText(`■ ${playerB.name}`, 16, canvas.height - 12);
}

function renderDayList(days) {
  const root = document.getElementById('dailyMatchList');
  root.innerHTML = '';
  if (!days.length) {
    root.innerHTML = '<div class="empty-state">No daily matches loaded yet.</div>';
    return;
  }
  days.forEach((day, idx) => {
    const card = document.createElement('button');
    card.className = 'match-list-card day-list-card day-tab-card' + (idx === 0 ? ' active-day' : '');
    card.dataset.day = day.day;
    card.innerHTML = `
      <b>Day ${day.day}</b>
      <span>(R: ${day.rounds})</span>
      <small>${escapeHtml((day.maps || []).join(', ') || '-')}</small>
    `;
    card.onclick = () => {
      document.querySelectorAll('.day-list-card').forEach(item => item.classList.remove('active-day'));
      card.classList.add('active-day');
      renderDayDetails(day);
    };
    root.appendChild(card);
  });
}

function rowAccuracy(player) {
  const acc = Number(player.accuracy || 0);
  return Number.isFinite(acc) ? acc : 0;
}

function classRowHasStats(row) {
  const stats = ['kills','deaths','assists','headshots','damage','healing','captures','defenses','destructions','dominations','revenges','invulns','teleports','backstabs','sentry_kills','teleporter_uses','sentry_builds','dispenser_builds','teleporter_builds'];
  return stats.some(k => Number(row && row[k] || 0) !== 0);
}

function dailyBreakdownRowsForPlayer(player) {
  const rows = Array.isArray(player.class_breakdown) ? player.class_breakdown : [];
  return rows
    .filter(classRowHasStats)
    .map(c => ({
      ...c,
      name: player.name,
      steam_id: player.steam_id,
      team: player.team,
      class: c.class || 'Unknown',
      accuracy: c.accuracy !== undefined ? c.accuracy : rowAccuracy(c),
      worthy_score: c.worthy_score !== undefined ? c.worthy_score : 0
    }));
}

function aggregatePlayerRows(players) {
  const map = new Map();
  (players || []).forEach((p, index) => {
    const key = p.steam_id || p.steamId || p.id || p.name || `player_${index}`;
    if (!map.has(key)) {
      map.set(key, {
        ...p,
        name: p.name || 'Unknown',
        classes: [],
        classRows: [],
        kills: 0, deaths: 0, assists: 0, headshots: 0, damage: 0, healing: 0,
        captures: 0, defenses: 0, destructions: 0, dominations: 0, revenges: 0, invulns: 0, teleports: 0, backstabs: 0,
        sentry_kills: 0, teleporter_uses: 0, sentry_builds: 0, dispenser_builds: 0, teleporter_builds: 0,
        worthy_score_total: 0, worthy_score_count: 0, accuracy_total: 0, accuracy_count: 0
      });
    }
    const g = map.get(key);
    const breakdownRows = dailyBreakdownRowsForPlayer(p);

    // Totals must come from the player row itself. Do not sum breakdown rows into totals again,
    // otherwise class breakdown values would double count the player's K/D/Damage.
    ['kills','deaths','assists','headshots','damage','healing','captures','defenses','destructions','dominations','revenges','invulns','teleports','backstabs','sentry_kills','teleporter_uses','sentry_builds','dispenser_builds','teleporter_builds'].forEach(k => g[k] += Number(p[k] || 0));
    if (p.worthy_score !== undefined && p.worthy_score !== null) { g.worthy_score_total += Number(p.worthy_score || 0); g.worthy_score_count += 1; }
    if (p.accuracy !== undefined && p.accuracy !== null) { g.accuracy_total += rowAccuracy(p); g.accuracy_count += 1; }

    if (breakdownRows.length) {
      breakdownRows.forEach(c => {
        const cls = c.class || 'Unknown';
        if (!g.classes.includes(cls)) g.classes.push(cls);
        g.classRows.push(c);
      });
    } else {
      const cls = p.class || 'Unknown';
      if (!g.classes.includes(cls)) g.classes.push(cls);
      g.classRows.push({ ...p, class: cls });
    }
  });
  return [...map.values()].map(g => {
    g.classRows = (g.classRows || []).filter(classRowHasStats);
    if (!g.classRows.length && classRowHasStats(g)) {
      g.classRows = [{ ...g, class: g.class || 'Unknown' }];
    }
    g.classes = [...new Set((g.classRows || []).map(r => r.class || 'Unknown'))];
    g.class = g.classes.length > 1 ? `${g.classes.length} classes` : (g.classes[0] || g.class || 'Unknown');
    g.accuracy = g.accuracy_count ? +(g.accuracy_total / g.accuracy_count).toFixed(1) : 0;
    g.worthy_score = g.worthy_score_count ? +(g.worthy_score_total / g.worthy_score_count).toFixed(1) : Number(g.worthy_score || 0);
    return g;
  });
}

function renderDailyClassRows(player, uid) {
  if (!player.classRows || player.classRows.length <= 1) return '';
  return player.classRows.map(c => `
    <tr class="daily-class-row hidden" data-class-parent="${uid}">
      <td class="daily-class-indent">↳ ${escapeHtml(c.class || 'Unknown')}</td>
      <td>${escapeHtml(c.class || 'Unknown')}</td>
      <td>${Number(c.kills||0)}</td><td>${Number(c.deaths||0)}</td><td>${Number(c.assists||0)}</td><td>${Number(c.headshots||0)}</td><td>${rowAccuracy(c)}%</td><td>${Number(c.damage||0)}</td><td>${Number(c.healing||0)}</td><td>${safeText(c.worthy_score, 0)}</td>
    </tr>`).join('');
}

function teamColumn(team, players) {
  const groupedPlayers = aggregatePlayerRows(players);
  const rows = groupedPlayers.map((p, index) => {
    const uid = `team_${String(team).replace(/[^a-z0-9]/gi,'_')}_${index}_${String(p.name).replace(/[^a-z0-9]/gi,'_')}`;
    const hasMulti = (p.classRows || []).length > 1;
    const playerCell = hasMulti
      ? `<button class="daily-player-expand" type="button" onclick="toggleDailyClassBreak('${uid}', this)">+</button><span>${escapeHtml(p.name)}</span>`
      : `<span class="daily-player-noexpand"></span><span>${escapeHtml(p.name)}</span>`;
    return `
      <tr class="daily-player-main ${hasMulti ? 'has-class-breakdown' : ''}">
        <td class="daily-player-cell">${playerCell}</td><td>${escapeHtml(p.class)}</td><td>${p.kills}</td><td>${p.deaths}</td><td>${p.assists}</td><td>${p.headshots}</td><td>${p.accuracy}%</td><td>${p.damage}</td><td>${p.healing}</td><td>${p.worthy_score}</td>
      </tr>${renderDailyClassRows(p, uid)}`;
  }).join('');
  const kills = sum(players, 'kills');
  const damage = sum(players, 'damage');
  const healing = sum(players, 'healing');
  const worthyAvg = players.length ? (players.reduce((a,p)=>a+Number(p.worthy_score||0),0)/players.length).toFixed(1) : '0.0';
  return `<div class="round-team-card">
    <div class="team-worthy-meter"><span>Team Worthy Meter</span><b>${worthyAvg}</b></div>
    <div class="round-team-title"><span>${escapeHtml(team)}</span><small>${groupedPlayers.length} players • ${kills} kills • ${damage} dmg • ${healing} heal</small></div>
    <div class="table-wrap mini-table-wrap"><table class="stats-table team-stats-table"><thead><tr><th>Player</th><th>Class</th><th>K</th><th>D</th><th>A</th><th>HS</th><th>Acc</th><th>DMG</th><th>Heal</th><th>Worthy</th></tr></thead><tbody>${rows}</tbody></table></div>
  </div>`;
}

function toggleDailyClassBreak(uid, button) {
  const rows = document.querySelectorAll(`[data-class-parent="${uid}"]`);
  const willOpen = [...rows].some(row => row.classList.contains('hidden'));
  rows.forEach(row => row.classList.toggle('hidden', !willOpen));
  if (button) button.textContent = willOpen ? '–' : '+';
}
window.toggleDailyClassBreak = toggleDailyClassBreak;

function impactCard(title, player, reason) {
  if (!player) return '';
  return `<div class="impact-card"><span>${escapeHtml(title)}</span><b>${escapeHtml(player.name)}</b><small>${escapeHtml(player.class)} • ${escapeHtml(reason)}</small></div>`;
}

function buildImpactBoard(players) {
  if (!players.length) return '';
  const combat = [...players].sort((a,b)=>((b.damage||0)+(b.kills||0)*200)-((a.damage||0)+(a.kills||0)*200))[0];
  const support = [...players].sort((a,b)=>((b.healing||0)+(b.assists||0)*250)-((a.healing||0)+(a.assists||0)*250))[0];
  const objective = [...players].sort((a,b)=>((b.captures||0)*500+(b.defenses||0)*350)-((a.captures||0)*500+(a.defenses||0)*350))[0];
  const precision = [...players].sort((a,b)=>((b.headshots||0)*300+(b.accuracy||0)*20)-((a.headshots||0)*300+(a.accuracy||0)*20))[0];
  const entries = [];
  entries.push(impactCard('Combat Impact', combat, `${combat.damage || 0} damage, ${combat.kills || 0} kills`));
  if ((support.healing||0) || (support.assists||0)) entries.push(impactCard('Support Impact', support, `${support.healing || 0} healing, ${support.assists || 0} assists`));
  if ((objective.captures||0) || (objective.defenses||0)) entries.push(impactCard('Objective Impact', objective, `${objective.captures || 0} captures, ${objective.defenses || 0} defenses`));
  if ((precision.headshots||0) || (precision.accuracy||0)) entries.push(impactCard('Precision Impact', precision, `${precision.headshots || 0} headshots, ${precision.accuracy || 0}% accuracy`));
  return `<h3>Role Impact Board</h3><p class="story tiny-story">No single MVP is based only on K/D. These highlights respect combat, support, objective, and precision roles.</p><div class="impact-grid">${entries.join('')}</div>`;
}

function renderRoundBlock(row, displayIndex = 1) {
  const match = row.match || {};
  const players = row.players || [];
  const teamGroups = {};
  players.forEach(p => {
    const team = p.team || 'Unknown';
    teamGroups[team] = teamGroups[team] || [];
    teamGroups[team].push(p);
  });
  const teamTables = Object.entries(teamGroups).map(([team, teamPlayers]) => teamColumn(team, teamPlayers)).join('');
  const displayLabel = `Round ${displayIndex}`;
  return `
    <article class="round-detail-block">
      <div class="match-detail-header">
        <h2>${escapeHtml(displayLabel)} <span class="small-muted">${escapeHtml(safeText(match.map_name))} • Day ${row.day}</span></h2>
        <div class="pill">Winner: ${escapeHtml(safeText(match.winner))}</div>
      </div>
      <div class="match-meta-grid">
        <div><span>Match ID</span><b>${escapeHtml(safeText(match.match_id))}</b></div>
        <div><span>Duration</span><b>${escapeHtml(safeText(match.duration))}</b></div>
        <div><span>Score</span><b>${escapeHtml(scoreText(match.scores))}</b></div>
        <div><span>Teams From JSON</span><b>${escapeHtml((match.teams || []).join(', ') || '-')}</b></div>
      </div>
      <div class="round-worthy-banner">Round Worthy Meter: ${players.length ? (players.reduce((a,p)=>a+Number(p.worthy_score||0),0)/players.length).toFixed(1) : '0.0'}</div>
      ${buildImpactBoard(players)}
      <h3>${escapeHtml(displayLabel)} Player Match Stats</h3>
      <div class="round-side-by-side">${teamTables || '<div class="empty-state">No team/player data found.</div>'}</div>
    </article>`;
}

function renderDayDetails(day) {
  selectedDay = day.day;
  const root = document.getElementById('matchDetails');
  if (!day || !(day.matches || []).length) {
    root.innerHTML = '<div class="empty-state">No rounds found for this day.</div>';
    return;
  }
  root.innerHTML = `
    <div class="day-detail-title">
      <h2>Day ${day.day}: ${day.rounds} Round${day.rounds === 1 ? '' : 's'}</h2>
      <div class="pill">${escapeHtml((day.maps || []).join(', ') || '-')}</div>
    </div>
    ${(day.matches || []).map((row, index) => renderRoundBlock(row, index + 1)).join('')}
  `;
}

async function submitDailyJson(day, file, statusElement) {
  if (!file) {
    statusElement.textContent = 'Please choose a Daily Matches JSON file first.';
    return;
  }
  const form = new FormData();
  form.append('file', file);
  form.append('day', day);
  statusElement.textContent = `Uploading Day ${day} Daily Matches JSON...`;
  const response = await fetch('/api/daily/upload', { method: 'POST', body: form });
  const data = await response.json();
  if (!response.ok) {
    statusElement.textContent = data.error || 'Upload failed.';
    return;
  }
  currentData = { ...currentData, ...data };
  statusElement.textContent = `Uploaded Day ${data.uploaded_day}. Matches loaded: ${data.matches.length}. Overall section recalculated.`;
  renderOverall(data.overall);
  const visibleMatches = visibleMatchesFrom(data.matches || [], data.settings || currentData.settings || {});
  const days = groupDays(visibleMatches);
  renderDayList(days);
  renderTournament(data.tournament);
  if (data.overall.players.length) selectPlayer(data.overall.players[0]);
  const dayGroup = days.find(d => Number(d.day) === Number(data.uploaded_day)) || days[days.length - 1];
  if (dayGroup) renderDayDetails(dayGroup);
  else renderDayDetails({day: Number(data.uploaded_day || 1), rounds: 0, maps: [], winners: [], matches: []});
}

async function uploadDailyJson() {
  const file = document.getElementById('dailyFile').files[0];
  const day = document.getElementById('dailyDay').value || 1;
  const status = document.getElementById('uploadStatus');
  await submitDailyJson(day, file, status);
}

function renderTournament(tournament) {
  document.getElementById('tournamentName').textContent = `${tournament.name || 'Tournament'} • ${tournament.status || 'Draft'}`;
  const fixturesRoot = document.getElementById('fixtures');
  fixturesRoot.innerHTML = '';
  if (!(tournament.days || []).length) {
    fixturesRoot.innerHTML = '<div class="empty-state">Create a tournament to generate day upload slots.</div>';
    return;
  }
  tournament.days.forEach(day => {
    const card = document.createElement('div');
    card.className = 'day-card';
    const events = (day.events || []).map(event => `
      <div class="event-row">
        <span>${escapeHtml(event.label || event.match_id)}</span>
        <span>${escapeHtml(event.map_name || '-')}</span>
        <span>${escapeHtml(event.winner || '-')}</span>
        <span>${escapeHtml(scoreText(event.scores))}</span>
      </div>
    `).join('');
    card.innerHTML = `
      <div class="day-title">Day ${day.day}: ${escapeHtml(day.status || 'Waiting for Daily Matches JSON')}</div>
      <div class="tournament-day-upload">
        <input id="tournamentFile_${day.day}" class="native-file tournament-file" type="file" accept="application/json,.json" data-day="${day.day}">
        <label class="file-button small-file-button" for="tournamentFile_${day.day}">Choose Day ${day.day} JSON</label>
        <span id="tournamentFileName_${day.day}" class="file-name-pill tournament-file-name">No file chosen</span>
        <button class="button upload-action small-upload" data-upload-day="${day.day}">Upload Day ${day.day} JSON</button>
        <span id="dayUploadStatus_${day.day}" class="day-upload-status">${day.events?.length ? `${day.events.length} round(s) loaded` : 'No Daily Matches JSON uploaded for this day yet.'}</span>
      </div>
      <div class="tournament-events">${events || '<div class="empty-state inner">No rounds shown yet.</div>'}</div>
    `;
    fixturesRoot.appendChild(card);
  });

  fixturesRoot.querySelectorAll('.tournament-file').forEach(input => {
    input.addEventListener('change', () => {
      const day = input.dataset.day;
      const label = document.getElementById(`tournamentFileName_${day}`);
      label.textContent = input.files[0]?.name || 'No file chosen';
    });
  });
  fixturesRoot.querySelectorAll('[data-upload-day]').forEach(button => {
    button.addEventListener('click', async () => {
      const day = button.dataset.uploadDay;
      const input = document.getElementById(`tournamentFile_${day}`);
      const status = document.getElementById(`dayUploadStatus_${day}`);
      await submitDailyJson(day, input.files[0], status);
    });
  });
}

async function createTournament() {
  const payload = {
    name: document.getElementById('newTournamentName').value,
    days_count: Number(String(document.getElementById('newTournamentDays').value || '1').replace(/\D/g, '') || 1),
    start_date: document.getElementById('newTournamentStart').value,
  };
  const response = await fetch('/api/tournament/create', {
    method: 'POST', headers: {'Content-Type': 'application/json'}, body: JSON.stringify(payload)
  });
  const data = await response.json();
  renderTournament(data.tournament);
}

function renderSettings(settings, scanResults = []) {
  const roots = settings.network_roots || ['', ''];
  document.getElementById('networkRoot1').value = roots[0] || '';
  document.getElementById('networkRoot2').value = roots[1] || '';
  document.getElementById('autoLoadOnLaunch').checked = settings.auto_load_on_launch !== false;
  const syncBox = document.getElementById('syncNetworkRoots');
  if (syncBox) syncBox.checked = settings.sync_between_available_roots !== false;
  const unknownBox = document.getElementById('showUnknownWinnerRounds');
  if (unknownBox) unknownBox.checked = settings.show_unknown_winner_rounds === true;
  applyManualJsonVisibility(settings);
  const status = document.getElementById('settingsStatus');
  const results = scanResults.length ? scanResults : (settings.last_scan_summary || []);
  const lines = [];
  if (settings.last_scan_at) lines.push(`Last scan: ${settings.last_scan_at}`);
  lines.push(`Manual JSON Upload Mode: ${settings.manual_json_enabled ? 'ON - upload panels are visible' : 'OFF - network auto-load only'}`);
  lines.push(`Network sync: ${settings.sync_between_available_roots !== false ? 'ON' : 'OFF'}`);
  lines.push(`Winner Unknown rounds: ${settings.show_unknown_winner_rounds ? 'VISIBLE - marked as possible map restart' : 'HIDDEN - skipped from Overall/Daily stats'}`);
  results.forEach(r => lines.push(`${r.kind}: ${r.available ? 'Available' : 'Not available'} | ${r.message || ''} | ${r.path || '-'}`));
  status.textContent = lines.join('\n') || 'Settings not loaded yet.';
}

async function saveSettings() {
  const payload = {
    network_roots: [
      document.getElementById('networkRoot1').value,
      document.getElementById('networkRoot2').value,
    ],
    auto_load_on_launch: document.getElementById('autoLoadOnLaunch').checked,
    manual_json_enabled: document.getElementById('manualJsonEnabled').checked,
    sync_between_available_roots: document.getElementById('syncNetworkRoots')?.checked !== false,
    show_unknown_winner_rounds: document.getElementById('showUnknownWinnerRounds')?.checked === true,
  };
  const response = await fetch('/api/settings', { method: 'POST', headers: {'Content-Type': 'application/json'}, body: JSON.stringify(payload) });
  const data = await response.json();
  currentData.settings = data.settings;
  renderSettings(data.settings, []);
  await loadDashboard();
}

async function scanSettingsNow() {
  const status = document.getElementById('settingsStatus');
  status.textContent = 'Scanning configured network paths...';
  const response = await fetch('/api/settings/scan', { method: 'POST' });
  const data = await response.json();
  currentData = { ...currentData, ...data };
  renderSettings(data.settings, data.scan_results || []);
  renderOverall(data.overall);
  const visibleMatches = visibleMatchesFrom(data.matches || [], data.settings || currentData.settings || {});
  const days = groupDays(visibleMatches);
  renderDayList(days);
  renderTournament(data.tournament);
  if (days.length) renderDayDetails(days[0]);
  else renderDayDetails({day: 1, rounds: 0, maps: [], winners: [], matches: []});
}

function setupFileNameMirror() {
  const daily = document.getElementById('dailyFile');
  daily.addEventListener('change', () => {
    document.getElementById('dailyFileName').textContent = daily.files[0]?.name || 'No file chosen';
  });
}


function formatDateForField(date = new Date()) {
  const dd = String(date.getDate()).padStart(2, '0');
  const mm = String(date.getMonth() + 1).padStart(2, '0');
  const yyyy = date.getFullYear();
  return `${dd}/${mm}/${yyyy}`;
}

function parseDateField(value) {
  const match = String(value || '').match(/^(\d{1,2})\/(\d{1,2})\/(\d{4})$/);
  if (!match) return null;
  const dd = Number(match[1]);
  const mm = Number(match[2]) - 1;
  const yyyy = Number(match[3]);
  const date = new Date(yyyy, mm, dd);
  if (date.getFullYear() !== yyyy || date.getMonth() !== mm || date.getDate() !== dd) return null;
  return date;
}

let calendarViewDate = new Date();

function renderToonCalendar() {
  const root = document.getElementById('toonCalendar');
  const label = document.getElementById('calendarMonthLabel');
  const daysRoot = document.getElementById('calendarDays');
  const dateInput = document.getElementById('newTournamentStart');
  if (!root || !label || !daysRoot || !dateInput) return;

  const selected = parseDateField(dateInput.value);
  const today = new Date();
  const month = calendarViewDate.getMonth();
  const year = calendarViewDate.getFullYear();
  const monthName = calendarViewDate.toLocaleString('en-US', { month: 'long' });
  label.textContent = `${monthName} ${year}`;

  const first = new Date(year, month, 1);
  const startOffset = first.getDay();
  const daysInMonth = new Date(year, month + 1, 0).getDate();
  const prevMonthDays = new Date(year, month, 0).getDate();
  const cells = [];

  for (let i = startOffset - 1; i >= 0; i--) {
    const day = prevMonthDays - i;
    const date = new Date(year, month - 1, day);
    cells.push({ day, date, muted: true });
  }
  for (let day = 1; day <= daysInMonth; day++) {
    const date = new Date(year, month, day);
    cells.push({ day, date, muted: false });
  }
  while (cells.length % 7 !== 0 || cells.length < 42) {
    const day = cells.length - startOffset - daysInMonth + 1;
    const date = new Date(year, month + 1, day);
    cells.push({ day, date, muted: true });
  }

  daysRoot.innerHTML = cells.map(cell => {
    const isToday = cell.date.toDateString() === today.toDateString();
    const isSelected = selected && cell.date.toDateString() === selected.toDateString();
    const classes = ['calendar-day'];
    if (cell.muted) classes.push('muted');
    if (isToday) classes.push('today');
    if (isSelected) classes.push('selected');
    return `<button type="button" class="${classes.join(' ')}" data-date="${formatDateForField(cell.date)}">${cell.day}</button>`;
  }).join('');

  daysRoot.querySelectorAll('.calendar-day').forEach(button => {
    button.addEventListener('click', () => {
      dateInput.value = button.dataset.date;
      hideToonCalendar();
    });
  });
  positionToonCalendar();
}

function positionToonCalendar() {
  const root = document.getElementById('toonCalendar');
  const toggle = document.getElementById('datePickerToggle') || document.getElementById('newTournamentStart');
  if (!root || !toggle) return;
  const rect = toggle.getBoundingClientRect();
  const width = Math.min(360, window.innerWidth - 24);
  root.style.width = `${width}px`;
  let left = rect.right - width;
  left = Math.max(12, Math.min(left, window.innerWidth - width - 12));
  let top = rect.bottom + 10;
  const estimatedHeight = Math.min(560, window.innerHeight - 32);
  if (top + estimatedHeight > window.innerHeight - 12) {
    top = Math.max(12, rect.top - estimatedHeight - 10);
  }
  root.style.left = `${left}px`;
  root.style.top = `${top}px`;
}

function showToonCalendar() {
  const root = document.getElementById('toonCalendar');
  const dateInput = document.getElementById('newTournamentStart');
  if (!root || !dateInput) return;
  calendarViewDate = parseDateField(dateInput.value) || new Date();
  calendarViewDate = new Date(calendarViewDate.getFullYear(), calendarViewDate.getMonth(), 1);
  root.classList.remove('hidden');
  root.setAttribute('aria-hidden', 'false');
  renderToonCalendar();
  positionToonCalendar();
}

function hideToonCalendar() {
  const root = document.getElementById('toonCalendar');
  if (!root) return;
  root.classList.add('hidden');
  root.setAttribute('aria-hidden', 'true');
}

function toggleToonCalendar() {
  const root = document.getElementById('toonCalendar');
  if (!root) return;
  if (root.classList.contains('hidden')) showToonCalendar(); else hideToonCalendar();
}

function setupThemedDateAndNumber() {
  const dateIcon = document.getElementById('datePickerToggle');
  const dateInput = document.getElementById('newTournamentStart');
  const prev = document.getElementById('calendarPrev');
  const next = document.getElementById('calendarNext');
  const todayButton = document.getElementById('calendarToday');
  const clearButton = document.getElementById('calendarClear');

  if (dateIcon && dateInput) {
    dateIcon.addEventListener('click', (event) => { event.stopPropagation(); toggleToonCalendar(); });
    dateInput.addEventListener('focus', () => showToonCalendar());
    dateInput.addEventListener('input', () => {
      dateInput.value = String(dateInput.value || '').replace(/[^0-9/]/g, '').slice(0, 10);
      renderToonCalendar();
    });
  }
  if (prev) prev.addEventListener('click', (event) => { event.stopPropagation(); calendarViewDate.setMonth(calendarViewDate.getMonth() - 1); renderToonCalendar(); });
  if (next) next.addEventListener('click', (event) => { event.stopPropagation(); calendarViewDate.setMonth(calendarViewDate.getMonth() + 1); renderToonCalendar(); });
  if (todayButton && dateInput) todayButton.addEventListener('click', (event) => { event.stopPropagation(); dateInput.value = formatDateForField(); calendarViewDate = new Date(); renderToonCalendar(); hideToonCalendar(); });
  if (clearButton && dateInput) clearButton.addEventListener('click', (event) => { event.stopPropagation(); dateInput.value = ''; hideToonCalendar(); });
  const calendar = document.getElementById('toonCalendar');
  if (calendar) calendar.addEventListener('click', event => event.stopPropagation());
  document.addEventListener('click', () => hideToonCalendar());

  const daysInput = document.getElementById('newTournamentDays');
  if (daysInput) {
    daysInput.addEventListener('input', () => {
      daysInput.value = String(daysInput.value || '').replace(/\D/g, '').slice(0, 3);
    });
  }
}


window.addEventListener('resize', () => {
  const root = document.getElementById('toonCalendar');
  if (root && !root.classList.contains('hidden')) positionToonCalendar();
});
window.addEventListener('scroll', () => {
  const root = document.getElementById('toonCalendar');
  if (root && !root.classList.contains('hidden')) positionToonCalendar();
}, true);

window.addEventListener('DOMContentLoaded', async () => {
  setupTabs();
  setupFileNameMirror();
  setupThemedDateAndNumber();
  document.getElementById('uploadDailyBtn').addEventListener('click', uploadDailyJson);
  document.getElementById('createTournamentBtn').addEventListener('click', createTournament);
  document.getElementById('saveSettingsBtn').addEventListener('click', saveSettings);
  document.getElementById('scanSettingsBtn').addEventListener('click', scanSettingsNow);
  const manualToggle = document.getElementById('manualJsonEnabled');
  if (manualToggle) manualToggle.addEventListener('change', () => applyManualJsonVisibility({ manual_json_enabled: manualToggle.checked }));
  const compareToggle = document.getElementById('comparePlayersEnabled');
  if (compareToggle) compareToggle.addEventListener('change', updatePlayerComparison);
  const compareA = document.getElementById('comparePlayerA');
  const compareB = document.getElementById('comparePlayerB');
  if (compareA) compareA.addEventListener('change', updatePlayerComparison);
  if (compareB) compareB.addEventListener('change', updatePlayerComparison);
  try { await loadDashboard(); }
  catch (error) { document.body.insertAdjacentHTML('afterbegin', `<div class="error-banner">${escapeHtml(error.message)}</div>`); }
});
