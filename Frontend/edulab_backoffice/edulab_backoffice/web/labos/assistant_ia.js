// Assistant IA de la séance : conseils d'après la progression réelle, discussion, quiz sur la séance.
// La page ne contient aucune clé et n'appelle jamais l'IA elle-même : elle envoie une demande à
// l'application élève (postMessage), qui la transmet au serveur EduLab avec la session de l'élève.
// Sans réponse de l'application (page ouverte seule, hors connexion), la page garde les conseils
// de base de la simulation et le quiz standard.
(function () {
  'use strict';
  var SOURCE = 'edulab-laboratoire', REPONSE = 'edulab-application';
  var DELAI_MS = 70000;              // le serveur gratuit peut mettre une minute à se réveiller
  var etat = { lab: null, g: null, pret: false, attente: {}, historique: [], niveau: 1, derniereEtape: -1, auto: {}, timerAuto: null, occupe: false };
  var ui = null;

  function el(t, a, k) {
    var n = document.createElement(t);
    Object.keys(a || {}).forEach(function (x) { if (x === 'texte') n.textContent = a[x]; else n.setAttribute(x, a[x]); });
    (k || []).forEach(function (c) { n.appendChild(c); });
    return n;
  }
  function $(s) { return document.querySelector(s); }
  function vide(n) { while (n.firstChild) n.removeChild(n.firstChild); return n; }

  // ---------------------------------------------------------------- pont avec l'application
  function autonome() { return window.parent === window; }
  function envoyer(type, charge, rappel) {
    if (autonome()) { rappel(null, 'autonome'); return; }
    var id = 'r' + Date.now().toString(36) + Math.random().toString(36).slice(2, 7);
    var t = setTimeout(function () { delete etat.attente[id]; rappel(null, 'delai'); }, DELAI_MS);
    etat.attente[id] = { rappel: rappel, t: t };
    try {
      window.parent.postMessage(JSON.stringify(Object.assign({ source: SOURCE, type: type, requete_id: id, experience_id: etat.lab }, charge || {})), window.location.origin);
    } catch (_) { clearTimeout(t); delete etat.attente[id]; rappel(null, 'erreur'); }
  }
  window.addEventListener('message', function (e) {
    if (e.origin !== window.location.origin) return;
    var d; try { d = typeof e.data === 'string' ? JSON.parse(e.data) : e.data; } catch (_) { return; }
    if (!d || d.source !== REPONSE) return;
    if (d.type === 'assistant_pret') { etat.pret = true; majPuce(); return; }
    var a = etat.attente[d.requete_id]; if (!a) return;
    clearTimeout(a.t); delete etat.attente[d.requete_id];
    if (d.erreur) a.rappel(null, d.erreur); else a.rappel(d, null);
  });

  // ---------------------------------------------------------------- progression envoyée à l'assistant
  function progression() {
    var g = etat.g || {}, j = (g.journal && g.journal()) || [], v = g.vue && g.vue(), et = window.Seance && Seance.etape();
    var recents = j.slice(-15).map(function (e) { var o = { action: e.action }; if (e.valeurs) o.valeurs = e.valeurs; return o; });
    var mesures = j.filter(function (e) { return e.action === 'mesurer'; }).slice(-8).map(function (e) { return e.valeurs; });
    var err = (v && v.erreurs && v.erreurs.slice(0, 6)) || (g.erreurs && g.erreurs()) || [];
    var p = { etape_numero: et ? et.index : null, etape_total: et ? et.total : null, etape_titre: et ? et.titre : null, etapes_faites: et ? et.faites : [], nb_actions: j.length, erreurs_signalees: err, mesures_notees: mesures, actions_recentes: recents };
    var txt = JSON.stringify(p);
    while (txt.length > 1800 && p.actions_recentes.length) { p.actions_recentes.shift(); txt = JSON.stringify(p); }
    return p;
  }

  // ---------------------------------------------------------------- interface
  function majPuce() {
    if (!ui) return;
    var ok = etat.pret;
    ui.puce.textContent = ok ? 'Connecté' : 'Non connecté'; ui.puce.className = 'puce ' + (ok ? 'ok' : '');
    ui.hors.hidden = ok;
  }
  function conseilLocal() { var c = $('#conseil'); return c ? c.textContent : ''; }
  function afficherConseil(texte, source) {
    vide(ui.conseil); ui.conseil.appendChild(el('p', { texte: texte }));
    ui.conseil.appendChild(el('p', { 'class': 'petit', texte: source === 'ia' ? 'Conseil de l\'assistant IA, d\'après ta progression.' : 'Conseil de base de la simulation.' }));
  }
  function ajouter(role, texte) {
    ui.fil.appendChild(el('div', { 'class': 'bulle ' + role }, [el('div', { texte: texte })]));
    ui.fil.scrollTop = ui.fil.scrollHeight;
  }
  function erreurTexte(code) {
    return code === 'delai' ? 'L\'assistant met trop de temps à répondre. Réessaie dans un instant.'
      : code === 'limite_depassee' ? 'Trop de questions en peu de temps. Attends une minute.'
      : code === 'session_expiree' ? 'Ta session a expiré. Reconnecte-toi pour utiliser l\'assistant.'
      : 'L\'assistant n\'est pas disponible pour le moment.' + (code ? ' (code : ' + String(code).slice(0, 40) + ')' : '');
  }

  function demander(message, mode, fin) {
    if (etat.occupe) return; etat.occupe = true; ui.zone.classList.add('occupe');
    var et = window.Seance && Seance.etape();
    envoyer('assistant_demande', { message: message, mode: mode, niveau_indice: etat.niveau, historique: etat.historique.slice(-6), etat_experience: progression(), etape: et ? et.index : null }, function (rep, err) {
      etat.occupe = false; ui.zone.classList.remove('occupe');
      if (err || !rep || !rep.reponse) { fin(null, err || 'erreur'); return; }
      fin(String(rep.reponse), rep.origine || rep.source || 'ia');
    });
  }

  function conseiller(precis) {
    if (!etat.pret) { afficherConseil(conseilLocal(), 'regles'); return; }
    vide(ui.conseil); ui.conseil.appendChild(el('p', { 'class': 'petit', texte: 'L\'assistant regarde ta progression...' }));
    var msg = precis ? 'Je suis encore bloqué à cette étape. Donne-moi un indice plus précis, sans me donner le résultat.' : 'Regarde ce que j\'ai fait jusqu\'ici et dis-moi ce que je dois faire ensuite, sans me donner les résultats.';
    demander(msg, 'conseil', function (t, src) {
      if (t === null) { afficherConseil(conseilLocal(), 'regles'); ui.conseil.appendChild(el('p', { 'class': 'petit', texte: erreurTexte(src) })); return; }
      afficherConseil(t, src);
    });
  }

  function discuter() {
    var m = ui.saisie.value.trim(); if (!m || etat.occupe) return;
    if (!etat.pret) { ajouter('assistant', 'L\'assistant IA n\'est pas connecté. Ouvre la simulation depuis l\'application EduLab pour discuter.'); return; }
    ui.saisie.value = ''; ajouter('eleve', m);
    var attendre = el('div', { 'class': 'bulle assistant petit', texte: 'L\'assistant réfléchit...' }); ui.fil.appendChild(attendre);
    demander(m, 'discussion', function (t, src) {
      ui.fil.removeChild(attendre);
      if (t === null) { ajouter('assistant', erreurTexte(src)); return; }
      etat.historique.push({ role: 'eleve', contenu: m }, { role: 'assistant', contenu: t }); ajouter('assistant', t);
    });
  }

  function monter() {
    if (ui && ui.racine.parentNode) ui.racine.parentNode.removeChild(ui.racine);
    var puce = el('span', { 'class': 'puce', texte: 'Non connecté' });
    var conseil = el('div', { 'class': 'ia-conseil' });
    var hors = el('p', { 'class': 'petit', texte: 'Ouverte seule, cette page ne peut pas joindre l\'assistant IA : tu gardes les conseils de base et le quiz standard.' });
    var btnA = el('button', { type: 'button', 'class': 'btn', texte: 'Analyser ma progression' });
    var btnP = el('button', { type: 'button', 'class': 'btn', texte: 'Un indice plus précis' });
    var fil = el('div', { 'class': 'fil' });
    var saisie = el('input', { type: 'text', maxlength: '400', placeholder: 'Pose une question à l\'assistant', 'aria-label': 'Question à l\'assistant' });
    var envoi = el('button', { type: 'button', 'class': 'prim', texte: 'Envoyer' });
    var pConseils = el('div', {}, [conseil, el('div', { 'class': 'rangee' }, [btnA, btnP])]);
    var pChat = el('div', {}, [fil, el('div', { 'class': 'saisie' }, [saisie, envoi])]); pChat.hidden = true;
    var segC = el('button', { type: 'button', 'class': 'on', texte: 'Conseils' }), segD = el('button', { type: 'button', texte: 'Discuter' });
    var seg = el('div', { 'class': 'seg' }, [segC, segD]);
    segC.addEventListener('click', function () { segC.className = 'on'; segD.className = ''; pConseils.hidden = false; pChat.hidden = true; });
    segD.addEventListener('click', function () { segD.className = 'on'; segC.className = ''; pConseils.hidden = true; pChat.hidden = false; });
    var zone = el('div', { 'class': 'ia-zone' }, [seg, hors, pConseils, pChat]);
    var racine = el('article', { 'class': 'carte ia', id: 'ia' }, [el('div', { 'class': 'carte-tete' }, [el('h2', { texte: 'Assistant IA' }), puce]), zone]);
    var ancre = $('#appareils'); ancre.parentNode.insertBefore(racine, ancre);
    ui = { racine: racine, puce: puce, conseil: conseil, hors: hors, fil: fil, saisie: saisie, zone: zone };
    btnA.addEventListener('click', function () { etat.niveau = 1; conseiller(false); });
    btnP.addEventListener('click', function () { etat.niveau = Math.min(3, etat.niveau + 1); conseiller(true); });
    envoi.addEventListener('click', discuter);
    saisie.addEventListener('keydown', function (e) { if (e.key === 'Enter') { e.preventDefault(); discuter(); } });
    afficherConseil(conseilLocal() || 'Commence la manipulation : l\'assistant suit ta progression.', 'regles');
    ajouter('assistant', 'Bonjour. Pose-moi une question sur ce que tu fais. Je ne te donnerai pas les résultats, mais je t\'aiderai à les trouver.');
    majPuce();
  }

  // ---------------------------------------------------------------- cycle de vie
  function demarrer(lab, g) {
    arreter(); etat.lab = lab; etat.g = g; etat.historique = []; etat.niveau = 1; etat.auto = {}; etat.derniereEtape = -1; etat.pret = false;
    monter();
    envoyer('assistant_ping', {}, function (rep) { if (rep) { etat.pret = true; majPuce(); } });
    // l'assistant intervient quand l'élève change d'étape (une seule fois par étape)
    if (window.Seance) Seance.surChangement(auto);
  }
  function auto(c) {
    if (!c || !etat.pret || !ui || etat.auto[c.index] || c.index === etat.derniereEtape) return;
    etat.derniereEtape = c.index; etat.niveau = 1;
    clearTimeout(etat.timerAuto);
    etat.timerAuto = setTimeout(function () { if (etat.pret && !etat.occupe && !etat.auto[c.index]) { etat.auto[c.index] = true; conseiller(false); } }, 4000);
  }
  function arreter() {
    clearTimeout(etat.timerAuto);
    Object.keys(etat.attente).forEach(function (k) { clearTimeout(etat.attente[k].t); }); etat.attente = {};
    etat.occupe = false; etat.lab = null;
    if (ui && ui.racine.parentNode) ui.racine.parentNode.removeChild(ui.racine); ui = null;
  }

  // ---------------------------------------------------------------- quiz généré d'après la séance
  function valider(qs) {
    if (!Array.isArray(qs) || qs.length < 3 || qs.length > 8) return null;
    var res = [];
    for (var i = 0; i < qs.length; i++) {
      var q = qs[i];
      if (!q || typeof q.q !== 'string' || !Array.isArray(q.o) || q.o.length < 2 || q.o.length > 4 || typeof q.e !== 'string') return null;
      if (typeof q.c !== 'number' || q.c < 0 || q.c >= q.o.length || q.c !== Math.floor(q.c)) return null;
      for (var k = 0; k < q.o.length; k++) if (typeof q.o[k] !== 'string') return null;
      res.push({ q: q.q.slice(0, 400), o: q.o.map(function (x) { return x.slice(0, 200); }), c: q.c, e: q.e.slice(0, 600) });
    }
    return res;
  }
  function genererQuiz(fin) {
    if (!etat.pret) { fin(null, 'indisponible'); return; }
    envoyer('quiz_demande', { nombre: 5, progression: progression() }, function (rep, err) {
      if (err || !rep) { fin(null, err || 'erreur'); return; }
      var qs = valider(rep.questions); if (!qs) { fin(null, 'invalide'); return; } fin(qs, null);
    });
  }

  window.AssistantIA = { demarrer: demarrer, arreter: arreter, genererQuiz: genererQuiz, pret: function () { return etat.pret; }, progression: progression, valider: valider };
}());
