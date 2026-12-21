/* =====================================================================
   Jaay · petits utilitaires communs aux 4 pages
   Règle : les données de l'API sont TOUJOURS affichées avec textContent.
   ===================================================================== */
(function () {
  "use strict";

  // ---------- Créer un élément sans risque d'injection HTML ----------
  function el(balise, texte, classe) {
    const e = document.createElement(balise);
    if (texte !== undefined && texte !== null) e.textContent = texte;
    if (classe) e.className = classe;
    return e;
  }

  // ---------- Icônes SVG (dessins fixes écrits ici, jamais des données) ----------
  const DESSINS = {
    boutique: '<path d="M4 10v9h16v-9M3 10l1.6-5h14.8L21 10M3 10h18M3 10a3 3 0 0 0 6 0 3 3 0 0 0 6 0 3 3 0 0 0 6 0"/>',
    bulle: '<path d="M20 12a8 8 0 0 1-11.6 7.1L4 20l1-4.4A8 8 0 1 1 20 12Z"/>',
    plus: '<path d="M12 5v14M5 12h14"/>',
    fiches: '<rect x="4" y="3" width="16" height="18" rx="2"/><path d="M8 8h8M8 12h8M8 16h5"/>',
    loupe: '<circle cx="11" cy="11" r="7"/><path d="m20 20-3.5-3.5"/>',
    envoyer: '<path d="M12 19V5M5 12l7-7 7 7"/>',
    micro: '<rect x="9" y="3" width="6" height="11" rx="3"/><path d="M5 11a7 7 0 0 0 14 0M12 18v3"/>',
    stop: '<rect x="7" y="7" width="10" height="10" rx="2" fill="currentColor"/>',
    photo: '<path d="M4 8h3l2-3h6l2 3h3v11H4z"/><circle cx="12" cy="13" r="3.5"/>',
    coche: '<path d="m5 12.5 4.5 4.5L19 7.5"/>',
    sortie: '<path d="M14 4h5v16h-5M10 8l-4 4 4 4M6 12h10"/>',
    cadenas: '<rect x="5" y="11" width="14" height="9" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>',
    crayon: '<path d="M4 20h4L19 9l-4-4L4 16v4ZM13.5 6.5l4 4"/>',
    etincelle: '<path d="M12 3v4M12 17v4M3 12h4M17 12h4M6.3 6.3l2.5 2.5M15.2 15.2l2.5 2.5M6.3 17.7l2.5-2.5M15.2 8.8l2.5-2.5"/>',
    actualiser: '<path d="M20 11a8 8 0 1 0-2.3 5.7M20 4v7h-7"/>',
    alerte: '<path d="M12 4 2.5 20h19L12 4ZM12 10v4M12 17v.5"/>',
    telephone: '<path d="M5 4h4l2 5-2.5 1.5a11 11 0 0 0 5 5L15 13l5 2v4a2 2 0 0 1-2 2A16 16 0 0 1 3 6a2 2 0 0 1 2-2Z"/>',
    corbeille: '<path d="M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13M10 11v6M14 11v6"/>',
    ranger: '<path d="M4 14v6h16v-6M12 4v11M8 11l4 4 4-4"/>',
    // Rayons
    fruit: '<path d="M12 7c-4.5-1.5-8 1.5-8 6s3 8 6 8c1 0 1.5-.5 2-.5s1 .5 2 .5c3 0 6-3.5 6-8s-3.5-7.5-8-6Z"/><path d="M12 7c0-2 1-3.5 3-4"/>',
    piment: '<path d="M16 6c2 1 3 3 2 6-1.5 4.5-7 8-12 8-1 0-1.5-1-.5-1.5C10 17 12 13 12 9c0-2 2-4 4-3Z"/><path d="M16 6c0-2 1-3 2.5-3.5"/>',
    bobine: '<path d="M6 4h12M6 20h12M8 4v16M16 4v16"/><path d="M8 8l8 2M8 12l8 2M8 16l8 2"/>',
    panier: '<path d="M3 10h18l-2 10H5L3 10ZM8 10l3-6M16 10l-3-6M9 14v3M12 14v3M15 14v3"/>',
    flacon: '<path d="M10 3h4v3h-4zM9 6h6l1 3v11H8V9l1-3Z"/><path d="M8 13h8"/>',
    sac: '<path d="M5 8h14l-1 12H6L5 8Z"/><path d="M9 8V6a3 3 0 0 1 6 0v2"/>'
  };
  function icone(nom, classe) {
    const s = document.createElementNS("http://www.w3.org/2000/svg", "svg");
    s.setAttribute("viewBox", "0 0 24 24");
    s.setAttribute("fill", "none");
    s.setAttribute("stroke", "currentColor");
    s.setAttribute("stroke-width", "1.8");
    s.setAttribute("stroke-linecap", "round");
    s.setAttribute("stroke-linejoin", "round");
    s.setAttribute("aria-hidden", "true");
    s.setAttribute("class", "ico" + (classe ? " " + classe : ""));
    s.innerHTML = DESSINS[nom] || "";          // dessin fixe défini plus haut
    return s;
  }
  // Remplit tous les <span data-icone="..."> écrits dans le HTML
  function poserIcones(racine) {
    (racine || document).querySelectorAll("[data-icone]").forEach(z => {
      z.replaceWith(icone(z.dataset.icone, z.dataset.classe));
    });
  }

  // ---------- Rayons : couleur de fond, couleur du dessin, icône ----------
  const RAYONS = {
    "fruits et légumes": { fond: "#f1dcb4", texte: "#7a5410", icone: "fruit" },
    "épices":            { fond: "#efc9b6", texte: "#8a3a18", icone: "piment" },
    "tissus":            { fond: "#cdd4ea", texte: "#1d2a5c", icone: "bobine" },
    "artisanat":         { fond: "#d5e2c6", texte: "#2d5f3a", icone: "panier" },
    "cosmétiques":       { fond: "#e9c6cf", texte: "#8a2a45", icone: "flacon" }
  };
  const AUTRE = { fond: "#ece4d6", texte: "#7c6f62", icone: "sac" };
  const rayon = r => RAYONS[(r || "").toLowerCase()] || AUTRE;

  // Tuile : la photo si elle charge, sinon la couleur et l'icône du rayon
  function tuile(nomRayon, srcPhoto, alt) {
    const r = rayon(nomRayon);
    const t = el("div", undefined, "tuile");
    t.style.background = r.fond;
    t.style.color = r.texte;
    t.append(icone(r.icone));
    if (srcPhoto) {
      const img = el("img");
      img.alt = alt || "";
      img.loading = "lazy";
      img.decoding = "async";
      img.onerror = () => img.remove();        // photo absente : on garde la tuile colorée
      img.src = srcPhoto;
      t.append(img);
    }
    return t;
  }

  const prix = n => Number(n).toLocaleString("fr-FR") + " F";
  const majuscule = t => (t ? t.charAt(0).toUpperCase() + t.slice(1) : t);

  // L'unité avec le bon petit mot devant : « le kilo », « la paire », « l'unité », « les 6 yards ».
  // Si la vendeuse a déjà écrit l'article (« la paire », « Le mètre »), on le garde, en minuscule.
  const FEMININS = ["paire", "pièce", "piece", "botte", "boîte", "boite", "bouteille", "douzaine", "tasse",
    "barquette", "bassine", "calebasse", "planche", "plaquette", "portion", "poignée", "part", "tranche", "unité", "livre"];
  function unite(u) {
    u = String(u || "").trim();
    if (!u) return "";
    const minuscule = t => t.charAt(0).toLowerCase() + t.slice(1);          // « Kilo » -> « kilo »
    const article = u.match(/^(l['’]\s*|(le|la|les|un|une|par|au|à la|a la)\s+)/i);
    if (article) {                                                          // article déjà écrit : on le garde
      const mot = article[1].trim().toLowerCase().replace("’", "'");
      return mot + (mot === "l'" ? "" : " ") + minuscule(u.slice(article[0].length));
    }
    u = minuscule(u);
    if (/^\d/.test(u)) return "les " + u;                                   // « 6 yards »
    if (/^[aeiouyéèêàâîôûh]/i.test(u)) return "l'" + u;                      // « l'unité »
    return (FEMININS.includes(u.split(/\s+/)[0]) ? "la " : "le ") + u;
  }


  // ---------- Toast (message bref en bas de l'écran) ----------
  let zoneToast = null, minuteur = null;
  function toast(texte, duree) {
    if (!zoneToast) {
      zoneToast = el("div", undefined, "toast");
      zoneToast.setAttribute("role", "status");
      zoneToast.setAttribute("aria-live", "polite");
      document.body.append(zoneToast);
    }
    zoneToast.replaceChildren(icone("coche"), el("span", texte));
    requestAnimationFrame(() => zoneToast.classList.add("visible"));
    clearTimeout(minuteur);
    minuteur = setTimeout(() => zoneToast.classList.remove("visible"), duree || 2400);
  }

  // ---------- Fenêtre de confirmation (remplace confirm()) ----------
  function confirmer(titre, texte, libelleOui, danger) {   // danger : bouton rouge (action sans retour)
    return new Promise(resoudre => {
      const avant = document.activeElement;
      const voile = el("div", undefined, "voile");
      const f = el("div", undefined, "fenetre");
      f.setAttribute("role", "alertdialog");
      f.setAttribute("aria-modal", "true");
      const h = el("h2", titre); h.id = "titre-confirmer";
      const p = el("p", texte); p.id = "texte-confirmer";
      f.setAttribute("aria-labelledby", h.id);
      f.setAttribute("aria-describedby", p.id);
      const actions = el("div", undefined, "actions");
      const non = el("button", "Annuler", "btn"); non.type = "button";
      const oui = el("button", libelleOui || "Confirmer", danger ? "btn btn-danger" : "btn btn-principal"); oui.type = "button";
      actions.append(non, oui);
      f.append(h, p, actions);
      voile.append(f);
      document.body.append(voile);
      oui.focus();
      const fin = rep => { voile.remove(); document.removeEventListener("keydown", touche); if (avant) avant.focus(); resoudre(rep); };
      const touche = e => {
        if (e.key === "Escape") fin(false);
        if (e.key === "Tab") { e.preventDefault(); (document.activeElement === oui ? non : oui).focus(); }
      };
      non.onclick = () => fin(false);
      oui.onclick = () => fin(true);
      voile.onclick = e => { if (e.target === voile) fin(false); };
      document.addEventListener("keydown", touche);
    });
  }

  // ---------- Code vendeuse : gardé pour la durée de l'onglet seulement ----------
  const CLE = "jaay-code-vendeuse";
  const CLE_MOI = "jaay-vendeuse";                // qui est connecté : {nom, cooperative}, donné par le serveur
  const code = {
    lire: () => sessionStorage.getItem(CLE) || "",
    ecrire: v => sessionStorage.setItem(CLE, v),
    effacer: () => { sessionStorage.removeItem(CLE); sessionStorage.removeItem(CLE_MOI); }
  };
  const moi = {
    lire: () => { try { return JSON.parse(sessionStorage.getItem(CLE_MOI)); } catch (e) { return null; } },
    ecrire: v => sessionStorage.setItem(CLE_MOI, JSON.stringify(v))
  };
  // Le nom dans le bandeau : « Espace de Awa » (ou « Coopérative » pour le code commun)
  function afficherNom() {
    const m = moi.lire();
    document.querySelectorAll(".bandeau .espace").forEach(e => {
      e.textContent = !m ? "Espace vendeuse" : m.cooperative ? "Coopérative" : "Espace de " + m.nom;
    });
  }

  // Écran d'entrée de l'espace vendeuse : demande le code une seule fois par onglet.
  // suite(code) est appelée quand un code est connu. messageErreur : affiché si le code a été refusé.
  // verifier(code) : facultatif, renvoie une promesse false (refusé), true, ou {nom, cooperative} (accepté).
  function entreeVendeuse(zone, suiteDemandee, messageErreur, verifier) {
    // Les onglets Ajouter / Mes fiches n'apparaissent qu'une fois le code accepté (classe « connecte »)
    document.body.classList.remove("connecte");
    const suite = v => { document.body.classList.add("connecte"); afficherNom(); suiteDemandee(v); };
    const deja = code.lire();
    // Déjà connectée dans cet onglet (et son nom est connu) : on entre directement
    if (deja && !messageErreur && (!verifier || moi.lire())) { suite(deja); return; }
    afficherNom();
    const bloc = el("section", undefined, "acces colonne ecran");
    const carte = el("div", undefined, "carte");
    const cad = el("div", undefined, "cadenas"); cad.append(icone("cadenas"));
    const titre = el("h1", "Espace vendeuse");
    const aide = el("p", "Entrez votre code personnel. Il ouvre vos fiches, à votre nom ; il est oublié quand vous quittez l'espace.");
    const form = el("form");
    const lab = el("label", "Code vendeuse", "etiquette"); lab.htmlFor = "code-vendeuse";
    const champ = el("input", undefined, "champ");
    champ.id = "code-vendeuse"; champ.type = "password"; champ.autocomplete = "current-password"; champ.required = true;
    const msg = el("p", messageErreur || "", "message" + (messageErreur ? " erreur" : ""));
    msg.setAttribute("aria-live", "polite");
    const ok = el("button", "Entrer", "btn btn-principal btn-bloc"); ok.type = "submit";
    const lien = el("div", undefined, "");
    form.append(lab, champ, ok, msg);
    carte.append(cad, titre, aide, form);
    bloc.append(carte, lien);
    zone.replaceChildren(bloc);
    champ.focus();
    form.onsubmit = async e => {
      e.preventDefault();
      const v = champ.value.trim();
      if (!v) { msg.className = "message erreur"; msg.textContent = "Entrez le code."; return; }
      let bon = true;
      if (verifier) {                               // on demande au serveur si le code est bon AVANT d'ouvrir l'espace
        ok.disabled = true;
        ok.replaceChildren(el("span", undefined, "roue"), el("span", "Vérification…"));
        msg.className = "message"; msg.textContent = "";
        bon = false; let panne = null;
        try { bon = await verifier(v); } catch (err) { panne = err; }
        ok.disabled = false;
        ok.replaceChildren(el("span", "Entrer"));
        if (panne) { msg.className = "message erreur"; msg.textContent = "Vérification impossible (" + panne.message + "). Réessayez."; return; }
        if (!bon) { msg.className = "message erreur"; msg.textContent = "Code incorrect."; champ.select(); return; }
      }
      code.ecrire(v);
      if (verifier && typeof bon === "object") {   // le serveur a dit qui c'est : on le garde et on salue
        moi.ecrire(bon);
        toast(bon.cooperative ? "Bienvenue, coopérative" : "Bonjour " + bon.nom + " !");
      }
      suite(v);
    };
  }

  // Bouton « Quitter » : efface le code puis retour à la vitrine
  function brancherQuitter() {
    document.querySelectorAll("[data-quitter]").forEach(b => {
      b.addEventListener("click", async e => {
        e.preventDefault();
        // Une fois dans l'espace (code accepté), on demande confirmation : il faudra retaper le code
        if (document.body.classList.contains("connecte")) {
          const ok = await confirmer("Quitter l'espace vendeuse ?",
            "Votre code sera oublié sur cet appareil. Il faudra le retaper pour revenir.", "Quitter");
          if (!ok) return;
        }
        code.effacer(); location.href = "index.html";
      });
    });
  }


  // ---------- Petite pluie de confettis (fête à la publication et au dépôt) ----------
  function confettis(depuis) {
    if (matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    const r = (depuis || document.body).getBoundingClientRect();
    const x = r.left + r.width / 2, y = r.top + r.height / 2;
    const couleurs = ["#e8692e", "#f6b73c", "#2b3a8c", "#d6336c", "#2d9a5b", "#ffffff"];
    for (let i = 0; i < 34; i++) {
      const c = el("i", undefined, "confetti");
      const angle = Math.random() * Math.PI * 2, force = 70 + Math.random() * 130;
      c.style.left = x + "px"; c.style.top = y + "px";
      c.style.background = couleurs[i % couleurs.length];
      c.style.setProperty("--dx", Math.cos(angle) * force + "px");
      c.style.setProperty("--dy", Math.sin(angle) * force - 60 + "px");
      c.style.setProperty("--rot", (Math.random() * 720 - 360) + "deg");
      c.style.animationDelay = Math.random() * 80 + "ms";
      document.body.append(c);
      setTimeout(() => c.remove(), 1300);
    }
  }

  window.Jaay = { confettis, el, icone, poserIcones, rayon, tuile, prix, majuscule, unite, toast, confirmer, code, moi, entreeVendeuse, brancherQuitter };
  document.addEventListener("DOMContentLoaded", () => { poserIcones(); brancherQuitter(); });
})();
