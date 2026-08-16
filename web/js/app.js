/* ============================================================
   VINTAGEPVP — NUI (web/js/app.js)
   ============================================================ */

"use strict";

const state = {
    view: null,
    self: { name: "—", avatar: null, level: 1, xp: 0 },
    match: null,
    lobby: null,
    ranking: { mode: "general", seasonId: "", rows: [] },
    seasons: [],
    countdownTimer: null,
    page: 1,
    pageSize: 6,
};

const $ = (sel) => document.querySelector(sel);
const $$ = (sel) => Array.from(document.querySelectorAll(sel));

/* ------------------------------------------------------------
   Comunicación con el cliente (Lua)
   ------------------------------------------------------------ */
function fetchNui(action, data) {
    return fetch("https://vintage_matches/action", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ action, ...(data || {}) }),
    }).catch(() => {});
}

/* Cambia la pestaña visible del menú (JUGAR | CREAR MATCH | RANKING) */
function setTab(name) {
    $$(".w-tab").forEach((t) => t.classList.toggle("active", t.dataset.tab === name));
    $$(".tab-panel").forEach((p) => p.classList.remove("active"));
    const panel = $(`#tab-${name}`);
    if (panel) panel.classList.add("active");
    if (name === "ranking") {
        fetchNui("action", { action: "requestSeasons" });
        fetchNui("action", { action: "requestRanking", mode: state.ranking.mode, seasonId: null });
    }
    if (name === "crear") {
        renderCreatePanel(); // formulario o lobby embebido de mi partida
    }
}

/* ------------------------------------------------------------
   Utilidades
   ------------------------------------------------------------ */
function esc(s) {
    return String(s == null ? "" : s)
        .replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
        .replace(/"/g, "&quot;").replace(/'/g, "&#39;");
}

function renderAvatar(el, avatar, name) {
    if (!el) return;
    const letter = (name || "?").charAt(0).toUpperCase();
    if (avatar) {
        el.style.backgroundImage = `url('${avatar}')`;
        el.textContent = "";
    } else {
        el.style.backgroundImage = "";
        el.textContent = letter;
    }
}

function updateProfileChips() {
    $$(".profile-name").forEach((el) => { el.textContent = state.self.name || "—"; });
    $$(".profile-level-num").forEach((el) => { el.textContent = String(state.self.level || 1).padStart(2, "0"); });
    $$(".profile-avatar").forEach((el) => renderAvatar(el, state.self.avatar, state.self.name));
}

/* Sincroniza los selectores personalizados (icono/miniatura + etiqueta) */
function syncCreateSelects() {
    const opts = (state.lobby && state.lobby.options) || {};
    const weapons = opts.weapons || [];
    const maps = opts.maps || [];
    const wSel = $("#create-weapon");
    const mSel = $("#create-map");
    const w = weapons.find((x) => x.key === wSel.value);
    const m = maps.find((x) => x.key === mSel.value);
    $("#weapon-label").textContent = w ? w.label : "—";
    $("#weapon-icon").innerHTML = w ? (WEAPON_ICONS[w.icon || "pistol"] || WEAPON_ICONS.pistol) : "";
    $("#map-label").textContent = m ? m.label : "—";
    $("#map-thumb").textContent = m ? m.label.slice(0, 2).toUpperCase() : "—";
}


function fmtTime(secs) {
    secs = Math.max(0, Math.floor(secs));
    const m = Math.floor(secs / 60);
    const s = secs % 60;
    return `${m}:${String(s).padStart(2, "0")}`;
}

function fmtKD(k, d) {
    const kd = d > 0 ? k / d : k;
    return kd.toFixed(2);
}

function fmtRatio(w, l) {
    const r = l > 0 ? w / l : w;
    return r.toFixed(2);
}

function fmtXP(n) {
    return String(Math.max(0, Math.floor(n || 0))).replace(/\B(?=(\d{3})+(?!\d))/g, ".");
}

function showView(view) {
    state.view = view;
    $$(".view").forEach((v) => v.classList.add("hidden"));
    if (view) {
        const el = document.getElementById(view);
        if (el) el.classList.remove("hidden");
    }
}

function toast(msg, type) {
    const box = $("#toasts");
    const el = document.createElement("div");
    el.className = `toast ${type || "info"}`;
    el.textContent = msg;
    box.appendChild(el);
    setTimeout(() => el.remove(), 4600);
}

/* ------------------------------------------------------------
   Iconos (monocromo, estilo línea)
   ------------------------------------------------------------ */
const WEAPON_ICONS = {
    pistol: `<svg viewBox="0 0 24 24" width="17" height="17" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><path d="M2.5 15h8.5l2.5-4.5h5A1.5 1.5 0 0 1 20 12v1a1.5 1.5 0 0 1-1.5 1.5h-2l-1.7 3H8l-1.8-3H3z"/><path d="M5 11V8h2.5"/></svg>`,
    rifle: `<svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><path d="M2 18h3l2-1.5h3l1.5-1.5h2l1.5-1.5H16l1-1.5 1.5-.5L17 8l-1.5.5-1 1.5-1.5.5-1.5 1.5H8z"/><path d="M7 16.5V19M5 14v2.5"/></svg>`,
    shotgun: `<svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><path d="M2.5 18h3l2-1.5h3l1.5-1.5h4l1.5-2h2l1.5 2H22"/><path d="M6.5 16.5v3M10 12l-1.5 3"/></svg>`,
    smg: `<svg viewBox="0 0 24 24" width="17" height="17" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><path d="M3 16h9l1.5-2h4L19 9h3"/><path d="M13.5 14v5M8 14l1 3"/></svg>`,
    sniper: `<svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><path d="M2 19h4l2-1h6l3-3h4"/><path d="M14 15l1.5 2M17 12l-1.5 2"/><circle cx="18.5" cy="10.5" r="1.2"/></svg>`,
};

/* Iconos de modo (insignia circular) */
const MODE_ICONS = {
    "1v1": `<svg viewBox="0 0 24 24" width="15" height="15" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="8" r="3.5"/><path d="M5 20c0-3.5 3-6 7-6s7 2.5 7 6"/></svg>`,
    "2v2": `<svg viewBox="0 0 24 24" width="15" height="15" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><circle cx="12" cy="12" r="8"/><circle cx="12" cy="12" r="1.6" fill="currentColor" stroke="none"/><path d="M12 4v3M12 17v3M4 12h3M17 12h3"/></svg>`,
    "3v3": `<svg viewBox="0 0 24 24" width="15" height="15" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M12 3 4.5 6v5c0 4.5 3.2 8.2 7.5 10 4.3-1.8 7.5-5.5 7.5-10V6z"/><path d="m9.5 12 1.8 1.8 3.4-3.6"/></svg>`,
    "4v4": `<svg viewBox="0 0 24 24" width="15" height="15" fill="none" stroke="currentColor" stroke-width="1.8"><rect x="4" y="4" width="7" height="7"/><rect x="13" y="4" width="7" height="7"/><rect x="4" y="13" width="7" height="7"/><rect x="13" y="13" width="7" height="7"/></svg>`,
};

const LOCK_SVG = `<svg viewBox="0 0 24 24" width="11" height="11" fill="none" stroke="currentColor" stroke-width="2"><rect x="5" y="11" width="14" height="9" rx="1.5"/><path d="M8 11V7a4 4 0 0 1 8 0v4"/></svg>`;

const MEDAL_COLORS = ["#d4af37", "#b0b4bc", "#cd7f32"];

function medalSVG(color) {
    return `<svg class="medal" viewBox="0 0 24 24" width="13" height="13"><circle cx="12" cy="14.5" r="6" fill="${color}"/><path d="M9 9 7.5 2.5 12 5l4.5-2.5L15 9" stroke="#000" stroke-width="1.4" fill="none" stroke-linejoin="round"/></svg>`;
}

/* ------------------------------------------------------------
   MENÚ — JUGAR (filtros + lista + paginación)
   ------------------------------------------------------------ */
function filteredMatches() {
    const mode = $("#filter-mode").value;
    const weapon = $("#filter-weapon").value;
    const map = $("#filter-map").value;
    const q = $("#filter-search").value.trim().toLowerCase();

    return ((state.lobby && state.lobby.matches) || [])
        .filter((m) => {
            if (mode && m.mode !== mode) return false;
            if (weapon && m.weaponLabel !== weapon) return false;
            if (map && m.mapLabel !== map) return false;
            if (q) {
                const hay = `${m.modeLabel} ${m.modeDesc || ""} ${m.mapLabel} ${m.weaponLabel} ${m.createdByName || ""}`.toLowerCase();
                if (!hay.includes(q)) return false;
            }
            return true;
        })
        .sort((a, b) => b.id - a.id);
}

function renderMatchList() {
    const list = $("#match-list");

    if (!state.lobby) {
        list.innerHTML = `<div class="loading-block"><span class="spinner"></span></div>`;
        return;
    }

    const all = filteredMatches();
    const pages = Math.max(1, Math.ceil(all.length / state.pageSize));
    if (state.page > pages) state.page = pages;
    const pageMatches = all.slice((state.page - 1) * state.pageSize, state.page * state.pageSize);

    $("#page-info").textContent = `${state.page}/${pages}`;
    $("#page-prev").disabled = state.page <= 1;
    $("#page-next").disabled = state.page >= pages;

    if (all.length === 0) {
        list.innerHTML = `
            <div class="empty-state">
                <div class="empty-title">NO HAY PARTIDAS</div>
                <div class="empty-sub">Crea la primera y que empiece el espectáculo.</div>
            </div>`;
        return;
    }

    list.innerHTML = pageMatches.map((m) => {
        const full = m.count >= m.maxPlayers || m.status !== "lobby";
        let avatars = (m.avatars || []).map((a) =>
            `<span class="avatar-sq" style="background-image:url('${esc(a)}')"></span>`).join("");
        const emptySlots = Math.max(0, 4 - (m.avatars || []).length);
        for (let i = 0; i < emptySlots; i++) avatars += `<span class="avatar-sq empty"></span>`;

        // Barra de ocupación de jugadores
        let slots = "";
        for (let i = 0; i < m.maxPlayers; i++) {
            slots += `<span class="slot-seg ${i < m.count ? "filled" : ""}"></span>`;
        }

        let action;
        if (m.isCreator) {
            // El creador decide cuándo empieza: solo cuando el lobby está lleno
            action = m.canStart
                ? `<button class="row-btn start" data-action="startMatch" data-match="${m.id}">INICIAR MATCH</button>`
                : `<button class="row-btn" disabled>ESPERANDO ${m.count}/${m.maxPlayers}</button>`;
        } else if (m.isMember) {
            action = `<button class="row-btn full" disabled>EN LOBBY</button>`;
        } else if (m.status !== "lobby") {
            action = `<button class="row-btn full" disabled>EN CURSO</button>`;
        } else if (full) {
            action = `<button class="row-btn full" disabled>LLENA</button>`;
        } else if (m.locked) {
            action = `<span class="row-btn lock" data-action="joinMatch" data-match="${m.id}" data-locked="1">${LOCK_SVG} ESPERANDO</span>`;
        } else {
            action = `<button class="row-btn" data-action="joinMatch" data-match="${m.id}">ESPERANDO</button>`;
        }

        const modeIco = MODE_ICONS[m.mode] || MODE_ICONS["1v1"];
        const wpIco = WEAPON_ICONS[m.weaponIcon] || WEAPON_ICONS.pistol;
        const wpSub = (m.weaponIcon || "pistol").toUpperCase();

        return `
        <div class="match-row">
            <div class="m-mode">
                <span class="m-mode-ico">${modeIco}</span>
                <div class="m-mode-txt">
                    <span class="m-mode-label">${esc(m.modeLabel)}</span>
                    <span class="m-mode-desc">${esc(m.modeDesc || "")}</span>
                </div>
            </div>
            <div class="m-weapon">
                <span class="m-w-ico">${wpIco}</span>
                <div class="m-w-txt">
                    <span class="m-w-name">${esc(m.weaponLabel)}</span>
                    <span class="m-w-sub">${esc(wpSub)}</span>
                </div>
            </div>
            <div class="m-map">
                <div class="m-map-thumb map-${esc(m.map)}"><span class="m-map-tag">${esc(m.mapLabel)}</span></div>
            </div>
            <div class="m-players">
                <div class="m-avatars">${avatars}</div>
                <div class="m-count-wrap">
                    <span class="m-count ${full ? "full" : ""}">${m.count}<span class="max">/${m.maxPlayers}</span></span>
                    <span class="mc-label">JUGADORES</span>
                    <div class="slots-bar">${slots}</div>
                </div>
            </div>
            <div class="m-action">${action}</div>
        </div>`;
    }).join("");
}

function populateFilters() {
    const opts = (state.lobby && state.lobby.options) || {};

    const modes = opts.modes || [];
    $("#filter-mode").innerHTML = `<option value="">TIPO · TODOS</option>` +
        modes.map((m) => `<option value="${esc(m.key)}">${esc(m.label)}</option>`).join("");

    const weapons = opts.weapons || [];
    $("#filter-weapon").innerHTML = `<option value="">ARMA · TODOS</option>` +
        weapons.map((w) => `<option value="${esc(w.label)}">${esc(w.label)}</option>`).join("");

    const maps = opts.maps || [];
    $("#filter-map").innerHTML = `<option value="">MAPA · TODOS</option>` +
        maps.map((m) => `<option value="${esc(m.label)}">${esc(m.label)}</option>`).join("");
}

/* ------------------------------------------------------------
   MENÚ — CREAR MATCH
   ------------------------------------------------------------ */
const create = { mode: "1v1", map: null, weapon: null, rounds: 3, visibility: "public", password: "" };

function renderCreateOptions() {
    const opts = (state.lobby && state.lobby.options) || {};
    const modes = opts.modes || [];
    const maps = opts.maps || [];
    const weapons = opts.weapons || [];
    const rounds = opts.rounds || [3];

    $("#create-modes").innerHTML = modes.map((m) => `
        <div class="mode-card ${create.mode === m.key ? "active" : ""}" data-mode="${esc(m.key)}">
            <span class="mode-label">${esc(m.label)}</span>
            <span class="mode-players">${m.players} JUGADORES</span>
        </div>`).join("");

    $("#create-rounds").innerHTML = rounds.map((r) => `
        <div class="round-card ${create.rounds === r ? "active" : ""}" data-round="${r}">${r}</div>`).join("");

    if (!create.map && maps.length) create.map = maps[0].key;
    if (!create.weapon && weapons.length) create.weapon = weapons[0].key;

    $("#create-map").innerHTML = maps.map((m) => `<option value="${esc(m.key)}">${esc(m.label)}</option>`).join("");
    $("#create-weapon").innerHTML = weapons.map((w) => `<option value="${esc(w.key)}">${esc(w.label)}</option>`).join("");

    $("#create-map").value = create.map;
    $("#create-weapon").value = create.weapon;
    syncCreateSelects();
}

/* ------------------------------------------------------------
   MENÚ — RANKING
   ------------------------------------------------------------ */
function renderSeasons() {
    const sel = $("#ranking-season");
    sel.innerHTML = `<option value="">TODAS</option>` +
        state.seasons.map((s) => `<option value="${s.id}" ${s.active ? "selected" : ""}>${esc(s.name)}</option>`).join("");
    renderSeasonFooter();
}

function renderSeasonFooter() {
    const footer = $("#season-footer");
    const active = state.seasons.find((s) => s.active);
    if (!active || !active.endDate) {
        footer.textContent = "";
        return;
    }
    const end = new Date(String(active.endDate).replace(" ", "T"));
    const diff = end.getTime() - Date.now();
    if (diff <= 0) {
        footer.textContent = "LA TEMPORADA HA TERMINADO";
        return;
    }
    const d = Math.floor(diff / 86400000);
    const h = Math.floor((diff % 86400000) / 3600000);
    const m = Math.floor((diff % 3600000) / 60000);
    footer.textContent = `LA TEMPORADA TERMINA EN: ${d}D ${h}H ${m}M`;
}

function renderRanking() {
    const rows = state.ranking.rows;
    const body = $("#ranking-body");

    if (!rows.length) {
        body.innerHTML = `<tr><td colspan="5"><div class="empty-state"><div class="empty-title">SIN DATOS</div><div class="empty-sub">Juega partidas para aparecer en el ranking.</div></div></td></tr>`;
        return;
    }

    body.innerHTML = rows.map((r) => `
        <tr>
            <td class="num"><span class="rank-pos ${r.pos <= 3 ? `top-${r.pos}` : ""}">${String(r.pos).padStart(2, "0")}</span></td>
            <td>
                <div class="rank-player">
                    <div class="rank-avatar" data-avatar="${esc(r.avatar || "")}" data-name="${esc(r.name)}"></div>
                    <span class="rank-name">${esc(r.name)}</span>
                    ${r.pos <= 3 ? medalSVG(MEDAL_COLORS[r.pos - 1]) : ""}
                </div>
            </td>
            <td class="num">${r.wins}</td>
            <td class="num rank-ratio">${fmtRatio(r.wins, r.losses)}</td>
            <td class="num rank-xp">${fmtXP(r.xp)} XP</td>
        </tr>`).join("");

    $$("#ranking-body .rank-avatar").forEach((el) => renderAvatar(el, el.dataset.avatar, el.dataset.name));
}

/* ------------------------------------------------------------
   LOBBY
   ------------------------------------------------------------ */
function renderLobby() {
    const m = state.match;
    if (!m) return;

    $("#lobby-mode").textContent = m.modeLabel;
    $("#lobby-map").textContent = m.mapLabel;
    $("#lobby-weapon").textContent = m.weaponLabel;
    $("#lobby-rounds").textContent = m.rounds;
    $("#lobby-id").textContent = m.id;
    $("#lobby-lock").classList.toggle("hidden", m.visibility !== "private");
    $("#lobby-score-a").textContent = m.score.A;
    $("#lobby-score-b").textContent = m.score.B;
    $("#team-a-count").textContent = `${m.players.filter((p) => p.team === "A").length}/${m.maxPerTeam}`;
    $("#team-b-count").textContent = `${m.players.filter((p) => p.team === "B").length}/${m.maxPerTeam}`;

    const readyCount = m.players.filter((p) => p.ready).length;
    $("#ready-count").textContent = readyCount;
    $("#ready-total").textContent = m.players.length;
    $("#ready-fill").style.width = `${m.players.length ? (readyCount / m.players.length) * 100 : 0}%`;

    const my = m.players.find((p) => p.source === m.me);
    const isCreator = m.createdBySource === m.me;
    const teamsFull = countTeam(m, "A") >= m.maxPerTeam && countTeam(m, "B") >= m.maxPerTeam;

    if (teamsFull) {
        $("#lobby-status").textContent = isCreator
            ? "¡EQUIPOS COMPLETOS — PULSA INICIAR MATCH!"
            : "SALA LLENA — ESPERANDO AL CREADOR";
    } else {
        $("#lobby-status").textContent = `ESPERANDO JUGADORES (${m.players.length}/${m.maxPlayers})`;
    }

    $("#btn-ready").textContent = my && my.ready ? "QUITAR READY" : "LISTO";

    // INICIAR MATCH: solo lo ve el creador y solo con el formato completo
    const startBtn = $("#btn-start-lobby");
    startBtn.classList.toggle("hidden", !isCreator);
    if (isCreator) {
        startBtn.disabled = !teamsFull;
        startBtn.textContent = teamsFull ? "INICIAR MATCH" : `ESPERANDO ${m.players.length}/${m.maxPlayers}`;
    }

    ["A", "B"].forEach((team) => {
        const panel = $(`#team-${team.toLowerCase()}`);
        const teamPlayers = m.players.filter((p) => p.team === team).sort((a, b) => a.source - b.source);

        let html = "";
        for (let i = 0; i < m.maxPerTeam; i++) {
            const p = teamPlayers[i];
            html += p ? teamSlotHTML(p, m.me) : `<div class="slot empty">VACÍO</div>`;
        }
        panel.innerHTML = html;

        // Cambio de equipo: se deshabilita si el equipo está lleno
        const joinBtn = $(`#lobby button[data-team="${team}"]`);
        if (joinBtn) {
            const full = teamPlayers.length >= m.maxPerTeam;
            joinBtn.disabled = full;
            joinBtn.textContent = full ? "EQUIPO LLENO" : `UNIRME A TEAM ${team}`;
        }
    });

    $$(".slot .avatar").forEach((el) => renderAvatar(el, el.dataset.avatar, el.dataset.name));
}

function countTeam(m, team) {
    return m.players.filter((p) => p.team === team).length;
}

function teamSlotHTML(p, me) {
    return `
        <div class="slot">
            <div class="avatar" data-avatar="${esc(p.avatar || "")}" data-name="${esc(p.name)}"></div>
            <div class="slot-info">
                <div class="slot-name">
                    ${esc(p.name)}
                    ${p.source === me ? '<span class="you-tag">TÚ</span>' : ""}
                </div>
                <div class="slot-kd">${p.kills} K / ${p.deaths} D</div>
            </div>
            <span class="ready-badge ${p.ready ? "ready" : "not-ready"}">${p.ready ? "LISTO" : "NO LISTO"}</span>
        </div>`;
}

/* ------------------------------------------------------------
   CREAR MATCH — lobby embebido de la partida creada
   ------------------------------------------------------------ */
function renderCreatePanel() {
    const m = state.match;
    const showLobby = !!(m && m.status === "lobby" && m.createdBySource === m.me);
    $("#create-form").classList.toggle("hidden", showLobby);
    $("#create-lobby").classList.toggle("hidden", !showLobby);
    if (showLobby) renderCreateLobby(m);
}

function renderCreateLobby(m) {
    $("#cl-mode").textContent = m.modeLabel;
    $("#cl-map").textContent = m.mapLabel;
    $("#cl-weapon").textContent = m.weaponLabel;
    $("#cl-rounds").textContent = m.rounds;
    $("#cl-id").textContent = m.id;
    $("#cl-lock").classList.toggle("hidden", m.visibility !== "private");

    const my = m.players.find((p) => p.source === m.me);
    const teamsFull = countTeam(m, "A") >= m.maxPerTeam && countTeam(m, "B") >= m.maxPerTeam;

    const readyCount = m.players.filter((p) => p.ready).length;
    $("#cl-ready-count").textContent = readyCount;
    $("#cl-ready-total").textContent = m.players.length;
    $("#cl-ready-fill").style.width = `${m.players.length ? (readyCount / m.players.length) * 100 : 0}%`;

    $("#cl-status").textContent = teamsFull
        ? "¡EQUIPOS COMPLETOS — PULSA INICIAR MATCH!"
        : `ESPERANDO JUGADORES (${m.players.length}/${m.maxPlayers})`;

    $("#cl-btn-ready").textContent = my && my.ready ? "QUITAR READY" : "LISTO";

    const startBtn = $("#cl-btn-start");
    startBtn.disabled = !teamsFull;
    startBtn.textContent = teamsFull ? "INICIAR MATCH" : `ESPERANDO ${m.players.length}/${m.maxPlayers}`;

    $("#cl-team-a-count").textContent = `${countTeam(m, "A")}/${m.maxPerTeam}`;
    $("#cl-team-b-count").textContent = `${countTeam(m, "B")}/${m.maxPerTeam}`;

    ["A", "B"].forEach((team) => {
        const panel = $(`#cl-team-${team.toLowerCase()}`);
        const teamPlayers = m.players.filter((p) => p.team === team).sort((a, b) => a.source - b.source);

        let html = "";
        for (let i = 0; i < m.maxPerTeam; i++) {
            const p = teamPlayers[i];
            html += p ? teamSlotHTML(p, m.me) : `<div class="slot empty">VACÍO</div>`;
        }
        panel.innerHTML = html;

        // Cambio de equipo: solo si hay espacio
        const joinBtn = $(`#create-lobby button[data-team="${team}"]`);
        if (joinBtn) {
            const full = teamPlayers.length >= m.maxPerTeam;
            joinBtn.disabled = full;
            joinBtn.textContent = full ? "EQUIPO LLENO" : `UNIRME A TEAM ${team}`;
        }
    });

    $$("#create-lobby .slot .avatar").forEach((el) => renderAvatar(el, el.dataset.avatar, el.dataset.name));
}

/* ------------------------------------------------------------
   HUD
   ------------------------------------------------------------ */
function teamFirst(m, team) {
    return m.players.filter((p) => p.team === team).sort((a, b) => a.source - b.source)[0];
}

function renderScoreboard() {
    const m = state.match;
    if (!m) return;

    const a = teamFirst(m, "A");
    const b = teamFirst(m, "B");

    renderAvatar($("#hud-avatar-a"), a && a.avatar, a && a.name);
    $("#hud-name-a").textContent = (a && a.name) || "TEAM A";
    $("#hud-score-a").textContent = m.score.A;

    renderAvatar($("#hud-avatar-b"), b && b.avatar, b && b.name);
    $("#hud-name-b").textContent = (b && b.name) || "TEAM B";
    $("#hud-score-b").textContent = m.score.B;

    $("#hud-round").textContent = `RONDA ${m.round}`;
}

function showCountdown(n) {
    const el = $("#countdown");
    el.classList.remove("hidden");
    const isGo = n === "GO";
    el.innerHTML = `<div class="num ${isGo ? "go" : ""}">${isGo ? "¡YA!" : esc(n)}</div>`;
    clearTimeout(state.countdownTimer);
    state.countdownTimer = setTimeout(() => el.classList.add("hidden"), 1100);
}

function showRoundOverlay(title, sub) {
    $("#round-overlay-title").textContent = title;
    $("#round-overlay-sub").textContent = sub || "";
    $("#round-overlay").classList.remove("hidden");
}

function hideRoundOverlay() {
    $("#round-overlay").classList.add("hidden");
}

function addKill(k) {
    const feed = $("#killfeed");
    const el = document.createElement("div");
    el.className = "kill-item";
    el.innerHTML = `
        <span class="k">${esc(k.killer || "?")}</span>
        <span class="sep">MATÓ A</span>
        <span class="v">${esc(k.victim || "?")}</span>`;
    feed.appendChild(el);
    while (feed.children.length > 5) feed.removeChild(feed.firstChild);
    setTimeout(() => el.remove(), 4600);
}

/* ------------------------------------------------------------
   PANTALLA FINAL
   ------------------------------------------------------------ */
function renderEnd(data) {
    const victory = data.myTeam === data.winnerTeam;
    $("#end-result").textContent = victory ? "VICTORIA" : "DERROTA";
    $("#end-result").className = `end-result ${victory ? "victory" : "defeat"}`;
    $("#end-score-a").textContent = data.scoreA;
    $("#end-score-b").textContent = data.scoreB;

    const players = (data.players || []).slice().sort((a, b) => {
        if (a.team === b.team) return b.kills - a.kills;
        return a.team < b.team ? -1 : 1;
    });

    $("#end-body").innerHTML = players.map((p) => `
        <tr>
            <td>
                <div class="rank-player">
                    <div class="rank-avatar" data-avatar="${esc(p.avatar || "")}" data-name="${esc(p.name)}"></div>
                    <span class="rank-name">${esc(p.name)}</span>
                    ${state.match && state.match.me === p.source ? '<span class="you-tag">TÚ</span>' : ""}
                </div>
            </td>
            <td class="num" style="font-weight:700">${p.team}</td>
            <td class="num">${p.kills}</td>
            <td class="num">${p.deaths}</td>
            <td class="num">${fmtKD(p.kills, p.deaths)}</td>
        </tr>`).join("");

    $$("#end-body .rank-avatar").forEach((el) => renderAvatar(el, el.dataset.avatar, el.dataset.name));
    showView("end");
}

/* ------------------------------------------------------------
   Mensajes del cliente (Lua)
   ------------------------------------------------------------ */
window.addEventListener("message", (event) => {
    const { type, data } = event.data;
    if (!type) return;

    switch (type) {
        case "ui":
            if (data === "menu") {
                showView("menu");
                renderCreatePanel(); // formulario o lobby embebido de mi partida
            } else if (data === "lobby") {
                showView("lobby");
            } else if (data === "hud") {
                showView("hud");
            } else if (data === "hidden") {
                showView(null);
            }
            break;

        case "self":
            state.self = data || state.self;
            updateProfileChips();
            break;

        case "joined":
            // Sin cambio de pestaña: el creador ve su lobby dentro de CREAR
            // MATCH y quien se unió a la partida de otro recibe el lobby.
            break;

        case "lobby":
            state.lobby = data;
            if (data.self) {
                state.self = data.self;
                updateProfileChips();
            }
            populateFilters();
            renderCreateOptions();
            renderMatchList();
            break;

        case "match":
            state.match = data;
            if (data.status === "lobby") {
                // El creador se queda en el menú: CREAR MATCH muestra su lobby
                // embebido. Solo cambia de vista quien se unió a otra partida.
                if (!data._keepView) showView("lobby");
                renderLobby();
                renderCreatePanel();
            } else {
                showView("hud");
                renderScoreboard();
            }
            break;

        case "countdown":
            showCountdown(data);
            break;

        case "timer":
            if (state.view === "hud") {
                const el = $("#hud-timer");
                el.textContent = fmtTime(data);
                el.classList.toggle("low", data <= 30);
            }
            break;

        case "roundStart":
            hideRoundOverlay();
            if (state.match) {
                state.match.round = data.round;
                state.match.score.A = data.scoreA;
                state.match.score.B = data.scoreB;
                renderScoreboard();
            }
            break;

        case "roundEnd":
            if (state.match) {
                state.match.score.A = data.scoreA;
                state.match.score.B = data.scoreB;
                renderScoreboard();
            }
            if (data.winner === "A") {
                showRoundOverlay(`TEAM A GANA LA RONDA ${data.round}`, `SIGUIENTE RONDA EN ${data.nextIn}s`);
            } else if (data.winner === "B") {
                showRoundOverlay(`TEAM B GANA LA RONDA ${data.round}`, `SIGUIENTE RONDA EN ${data.nextIn}s`);
            } else {
                showRoundOverlay("RONDA EMPATADA", `SIGUIENTE RONDA EN ${data.nextIn}s`);
            }
            break;

        case "suddenDeath":
            $("#hud-sd").classList.remove("hidden");
            toast("MUERTE SÚBITA — la siguiente baja decide la ronda.", "warn");
            break;

        case "matchEnd":
            $("#hud-sd").classList.add("hidden");
            hideRoundOverlay();
            renderEnd(data);
            break;

        case "rematchUpdate":
            $("#rematch-progress").classList.remove("hidden");
            $("#rematch-progress").textContent = `REVANCHA ${data.votes}/${data.total}`;
            break;

        case "kill":
            addKill(data);
            break;

        case "notify":
            toast(data.msg, data.type);
            break;

        case "leftMatch":
            state.match = null;
            $("#rematch-progress").classList.add("hidden");
            $("#hud-sd").classList.add("hidden");
            hideRoundOverlay();
            if (data) toast(String(data), "info");
            if (state.view === "menu") {
                renderCreatePanel(); // vuelve a mostrar el formulario de creación
            } else {
                showView(null);
            }
            break;

        case "ranking":
            state.ranking.rows = data.rows || [];
            renderRanking();
            break;

        case "seasons":
            state.seasons = data || [];
            renderSeasons();
            break;

        case "spectateInfo":
            if (data && data.name) {
                $("#spectate-name").textContent = data.name;
                $("#spectate-bar").classList.remove("hidden");
            } else {
                $("#spectate-bar").classList.add("hidden");
            }
            break;
    }
});

/* ------------------------------------------------------------
   Interacción
   ------------------------------------------------------------ */
document.addEventListener("click", (e) => {
    const actionEl = e.target.closest("[data-action]");
    if (actionEl) {
        const action = actionEl.dataset.action;

        if (action === "joinMatch") {
            const id = actionEl.dataset.match;
            if (actionEl.dataset.locked) {
                // Revela el campo de contraseña
                const cell = actionEl.parentElement;
                cell.innerHTML = `
                    <div class="row-lockbox">
                        <input class="finput" type="password" placeholder="CONTRASEÑA" data-pw="${id}" maxlength="32" autocomplete="off">
                        <button class="row-btn" data-action="joinMatchConfirm" data-match="${id}">UNIRSE</button>
                    </div>`;
            } else {
                fetchNui("action", { action: "joinMatch", matchId: Number(id), password: "" });
            }
            return;
        }

        if (action === "joinMatchConfirm") {
            const id = actionEl.dataset.match;
            const input = document.querySelector(`.row-lockbox input[data-pw="${id}"]`);
            fetchNui("action", { action: "joinMatch", matchId: Number(id), password: input ? input.value : "" });
            return;
        }

        if (action === "createMatch") {
            fetchNui("action", {
                action,
                options: {
                    mode: create.mode,
                    map: $("#create-map").value,
                    weapon: $("#create-weapon").value,
                    rounds: create.rounds,
                    visibility: create.visibility,
                    password: create.visibility === "private" ? create.password : "",
                },
            });
            return;
        }

        if (action === "setTeam") {
            fetchNui("action", { action, team: actionEl.dataset.team });
            return;
        }

        // closeMenu, requestLobby, ready, leaveMatch, rematch
        fetchNui("action", { action });
        return;
    }

    const tabEl = e.target.closest("[data-tab]");
    if (tabEl) {
        setTab(tabEl.dataset.tab);
        return;
    }

    const rmodeEl = e.target.closest("[data-rmode]");
    if (rmodeEl) {
        state.ranking.mode = rmodeEl.dataset.rmode;
        $$("#ranking-mode .seg-btn").forEach((b) => b.classList.toggle("active", b === rmodeEl));
        fetchNui("action", { action: "requestRanking", mode: state.ranking.mode, seasonId: $("#ranking-season").value || null });
        return;
    }

    const modeEl = e.target.closest("[data-mode]");
    if (modeEl) {
        create.mode = modeEl.dataset.mode;
        $$(".mode-card").forEach((c) => c.classList.toggle("active", c === modeEl));
        return;
    }

    const roundEl = e.target.closest("[data-round]");
    if (roundEl) {
        create.rounds = Number(roundEl.dataset.round);
        $$(".round-card").forEach((c) => c.classList.toggle("active", c === roundEl));
        return;
    }

    const visEl = e.target.closest("[data-vis]");
    if (visEl) {
        create.visibility = visEl.dataset.vis;
        $$("#create-visibility .seg-btn").forEach((b) => b.classList.toggle("active", b === visEl));
        $("#create-password").classList.toggle("hidden", visEl.dataset.vis !== "private");
    }
});

document.addEventListener("input", (e) => {
    if (e.target && e.target.id === "create-password") {
        create.password = e.target.value;
    }
    if (e.target && e.target.id === "filter-search") {
        state.page = 1;
        renderMatchList();
    }
});

document.addEventListener("change", (e) => {
    if (e.target && (e.target.id === "filter-mode" || e.target.id === "filter-weapon" || e.target.id === "filter-map")) {
        state.page = 1;
        renderMatchList();
    }
    if (e.target && (e.target.id === "create-weapon" || e.target.id === "create-map")) {
        syncCreateSelects();
    }
    if (e.target && e.target.id === "ranking-season") {
        fetchNui("action", { action: "requestRanking", mode: state.ranking.mode, seasonId: e.target.value || null });
    }
});

document.getElementById("page-prev").addEventListener("click", () => {
    if (state.page > 1) { state.page--; renderMatchList(); }
});
document.getElementById("page-next").addEventListener("click", () => {
    state.page++;
    renderMatchList();
});

document.addEventListener("keydown", (e) => {
    if (e.key === "Escape") {
        if (state.view === "menu" || state.view === "lobby") {
            fetchNui("action", { action: "closeMenu" });
        }
    }
});

/* Actualiza el contador de la temporada cada minuto */
setInterval(renderSeasonFooter, 60000);

/* ------------------------------------------------------------
   Arranque
   ------------------------------------------------------------ */
/* El menú NO se abre solo: solo se pide el lobby cuando el jugador
   ejecuta /matches (el servidor envía 'lobby' en ese momento).
   Garantía extra: al cargar la página no se muestra ninguna vista
   hasta que el cliente Lua lo indique. */
window.addEventListener("load", () => {
    showView(null);
    const loading = $("#loading");
    setTimeout(() => loading.classList.add("hidden"), 600);
});
