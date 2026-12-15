# Brief landing page — Bipcarte (bipcarte.fr)

- **Statut** : proposition de Camille (CEO — produit/message), 14 décembre 2026 — v1 à relire par Théo (spec technique) avant ticket d'intégration Nora.
- **Objet** : page publique racine `/` de l'app Rails Bipcarte, servie par l'application elle-même (pas de site à part, pas de Node/React — stack Rails 8 / Hotwire / ERB / Propshaft imposée).
- **Textes prêts à intégrer** : `docs/landing/copy.fr.md` (même dossier). Le présent brief donne la structure, les règles et les critères d'acceptation ; le copy donne chaque phrase, section par section.
- **Dépendances** : jalon **M4** (avant mise en prod pilote) ; `bipcarte.fr` en prod **uniquement après validation board du staging (COM-31)**. En attendant, la landing se teste sur `staging.bipcarte.fr` sans HTTP Basic sur `/` (à coordonner avec Théo).
- **Périmètre produit de référence** : MVP verrouillé à **20 features CŒUR** (F26 intégrée par décision board du 14/12/2026, cf. COM-32). Source de vérité périmètre : `decisions.json` + `MVP_SPEC.md` (la mise à jour F26 est portée par COM-32).

---

## 1. Objectif de la page

Une seule conversion : **la demande de démo** (formulaire « Je veux une démo »).

La page doit, en moins de 30 secondes de lecture sur mobile :

1. faire comprendre ce qu'est Bipcarte à un gérant de fast-food qui n'a jamais entendu parler de commande par QR code ;
2. lever les 3 objections principales : « il faut acheter du matériel ? », « mes clients vont savoir s'en servir ? », « c'est compliqué / cher ? » ;
3. pousser vers le formulaire de démo ou l'appel à l'action, sans jargon technique.

**Hors objectif** : inscription en libre-service, paiement en ligne, tarifs chiffrés, blog, espace client. Pas de tracking analytique tiers au MVP (RGPD) — la mesure d'audience se fera au mieux via les logs serveur, pas d'outil externe.

---

## 2. Cible et insight

| Profil | Ce qu'il vit | Ce qu'il veut entendre |
|---|---|---|
| Gérant kebab / tacos / snack (souvent seul ou petite équipe) | File au comptoir aux heures de pointe, commandes prises à l'oral qui se perdent, clients qui repartent en voyant l'attente | « Ça désengorge le comptoir sans embaucher, sans acheter de borne. » |
| Gérant pizza / burger assis | Commandes à table à répéter, allers-retours serveur, additions | « Le client commande de sa table, on l'appelle quand c'est prêt, il règle au comptoir. » |
| Gérant sushi / resto rapide | Carte papier jamais à jour, ruptures gérées à la main, allergènes | « Votre carte se met à jour en direct, y compris les ruptures et les allergènes. » |

**Traits communs** : non technique, pressé, sensible au coût, méfiant envers les « logiciels » et les engagements longs. Il décide au téléphone ou autour d'une démo de 15 minutes.

**Implications éditoriales** :
- phrases courtes, verbes au présent, deuxième personne (« vous ») ;
- bénéfice concret avant fonctionnalité ;
- aucun mot technique : pas de « KDS », « API », « SaaS », « multi-tenant », « SQL », « PWA » ;
- pas de chiffres inventés, pas de faux témoignages, pas de logos de restaurants fictifs ;
- pas de prix : « offre pilote », « nous consulter » ;
- ton direct, professionnel, chaleureux — pas d'ironie, pas superlatifs vides.

---

## 3. Message et promesse

- **Promesse** : la commande à table par QR code pour les fast-foods indépendants — **sans borne, sans app, sans matériel**.
- **Mécanique** : le client scanne le QR de sa table avec l'appareil photo de son téléphone, la carte s'ouvre dans son navigateur, il commande, la commande part en cuisine (écran + ticket), il est prévenu quand c'est prêt, il paie au comptoir.
- **Mot d'ordre** (à reprendre tel quel, il est aussi sur l'écran de confirmation client) : **« Commandez, on vous appelle. »**
- **Signature de marque** : Bipcarte, la carte qui fait « bip » quand c'est prêt.
- **Preuve sans risque** : aucune fonctionnalité marquée « à venir ». On n'affiche que ce qui existe dans le MVP ; tout le reste est interdit (§4).

---

## 4. Périmètre produit — ce qu'on peut (et ne peut pas) promettre

Règle stricte : **toute mention doit correspondre à une feature CŒUR du MVP**. En cas de doute, ne pas écrire.

### 4.1 Features autorisées (MVP, 20 CŒUR) et formulation grand public

| Feature | Ce qu'on peut dire | Ce qu'on ne dit pas |
|---|---|---|
| F01/F03 — QR unique par table + carte digitale | « Un QR par table. Le client le scanne avec son appareil photo : la carte du resto s'ouvre, avec le bon numéro de table. Vous changez un plat ou un prix, la carte est à jour immédiatement — sans réimprimer les QR. » | Pas de « menu PDF », pas de « géolocalisation » |
| F04/F05 — Options, suppléments, note libre | « Le client choisit ses options et suppléments (taille, sauce, boisson…) et peut laisser une note par plat ("sans oignons"). » | Pas de « personnalisation illimitée » |
| F15/F16 — Allergènes, kcal, labels | « Les 14 allergènes, les calories et les labels (vegan, végétarien, sans gluten, halal) s'affichent sur chaque fiche plat. » | Pas de « conformité garantie », pas de conseil nutritionnel |
| F18/F07 — Suivi de commande + tours multiples | « Le client voit en grand son numéro de commande et l'avancement : Reçue → En préparation → Prête. Il peut ajouter un plat : c'est rattaché au même ticket (Tour 2). » | Pas de « temps réel » au sens instantané garanti, pas de « chat » |
| F19 — Alerte prête + écran d'appel | « Quand c'est prêt, le téléphone du client est prévenu (bannière, son, vibration si son téléphone l'autorise) et son numéro s'affiche en grand sur l'écran d'appel du resto. » | Pas de SMS, pas de notification push d'app |
| F22/F23/F27 — Écran cuisine + tickets 80 mm + statuts | « La commande arrive dans un écran cuisine dans le navigateur (tablette, TV ou PC) avec une sonnerie, et s'imprime sur une imprimante 80 mm par poste (cuisine, bar…). Le staff fait avancer le statut : Reçue → En préparation → Prête. » | Pas de « imprimante fournie », pas de pilote d'imprimante |
| F28 — Ruptures instantanées | « Un plat est épuisé ? Un interrupteur dans l'admin le retire de la carte client tout de suite et bloque sa commande. » | Pas de « gestion de stock » |
| F30/F31 — Éditeur de carte + import photo/PDF | « Gérez votre carte vous-même : catégories, plats, prix, photos, options, allergènes. Vous avez une photo ou un PDF de votre carte papier ? Bipcarte la transforme en brouillon à relire et corriger avant publication — rien n'est publié sans votre validation. » | Pas de « IA magique », pas d'import « automatique » |
| F32 — QR imprimables A4 | « Les QR de vos tables sont générés dans une planche A4 prête à imprimer, avec le nom et le logo du resto. » | Pas de « stickers envoyés à domicile » |
| F26 — Prise de commande par le staff | « Un client n'a pas de smartphone ou préfère commander à l'oral ? Le staff prend la commande sur son écran, pour sa table : elle part en cuisine comme toutes les autres. » | Pas de terminal dédié / caisse |

### 4.2 Features interdites (hors MVP — ne jamais mentionner ni suggérer)

- ❌ Paiement en ligne (F09), Stripe, pourboire, split/addition partagée.
- ❌ SMS, WhatsApp, notification push d'application native, e-mail client.
- ❌ Application mobile à installer (app Store / Play Store), lui préférer « rien à installer, ça s'ouvre dans le navigateur ».
- ❌ Multi-langue (F14), multi-restaurants / multi-sites (F33), gestion de franchise.
- ❌ Fidélité, CRM, avis Google, réservation, click & collect, site vitrine, statistiques avancées, caisse/POS, marketplaces.
- ❌ Plan de salle (F29, rejetée), buffet à volonté (F21, rejetée), plusieurs téléphones/table (F08).
- ❌ Toute promesse de « remplace votre caisse » : c'est faux, le ticket est un **bon de préparation** (la TVA et l'encaissement restent à la caisse existante), et le paiement se fait au comptoir.
- ❌ Tout tarif, fourchette, « à partir de », gratuité, abonnement mensuel : **on écrit « offre pilote » / « nous consulter »** tant que le board n'a pas validé un tarif.

---

## 5. Arborescence de la page et du site

### 5.1 Arborescence du site

```
bipcarte.fr (app Rails Bipcarte)
└── / .......................... Landing publique (cette page)
    ├── #probleme
    ├── #comment-ca-marche
    ├── #fonctionnalites
    ├── #compatibilite
    ├── #pour-qui
    ├── #offre-pilote
    ├── #faq
    └── #demo ................. Formulaire « Je veux une démo »
├── /mentions-legales .......... Page légale (placeholder à trous, cf. §9)
└── /cgu ....................... CGU placeholder (pourra être une section de /mentions-legales si plus simple au MVP)
```

- Une seule page au MVP : tout le contenu de vente vit sur `/`, le formulaire est en bas de page (ancre `#demo`). Le CTA du hero et de l'en-tête pointe directement sur `#demo`.
- Les routes `/mentions-legales` et `/cgu` sont des pages statiques simples (ERB + layout, noindex non nécessaire) ; leurs textes sont des gabarits à trous dans `copy.fr.md`.
- `staging.bipcarte.fr` : `noindex` actif (déjà en place sur le staging) ; la landing doit rester accessible **sans HTTP Basic sur `/`** pour la démo/validation, tout le reste du site reste protégé.

### 5.2 Ordre des sections sur `/` (mobile-first, empilement vertical)

| # | Section | Ancre | Objectif | CTA |
|---|---|---|---|---|
| 0 | En-tête | — | Marque + ancres + CTA démo (sticky discret sur mobile) | « Je veux une démo » |
| 1 | Hero | — | Comprendre la promesse en 3 s | « Je veux une démo » (principal) + « Voir comment ça marche » (secondaire) |
| 2 | Problème | `#probleme` | Reconnaissance du quotidien du gérant (file, erreurs, clients qui renoncent) | — |
| 3 | Solution en 3 étapes | `#comment-ca-marche` | Rassurer : c'est simple pour le client ET pour le resto | → `#demo` (lien texte) |
| 4 | Fonctionnalités (blocs) | `#fonctionnalites` | Prouver que tout le parcours est couvert (12 blocs, cf. §4.1) | — |
| 5 | Compatibilité / imprimante 80 mm | `#compatibilite` | Lever l'objection matériel : rien à acheter, l'existant suffit | — |
| 6 | Pour qui / pas pour qui | `#pour-qui` | Cibler les indépendants, assumer ce qu'on n'est pas | — |
| 7 | Offre pilote | `#offre-pilote` | Encadrer l'offre sans prix : pilote accompagné, mise en service < 1 h | « Je veux une démo » |
| 8 | FAQ | `#faq` | Lever les 8 dernières objections (matériel, app, caisse, prix, données, clients sans smartphone…) | — |
| 9 | CTA final + formulaire démo | `#demo` | Convertir | « Envoyer ma demande de démo » |
| 10 | Pied de page | — | Mentions légales, CGU, contact, © | Liens légaux |

### 5.3 Wireframe texte du hero (mobile 360 px)

```
[BIP] Bipcarte                                  [Démo]
──────────────────────────────────────────────────────
La commande à table, par QR code.
Sans borne. Sans app. Sans matériel.

Vos clients scannent le QR de leur table, commandent
depuis leur téléphone, et vous les appelez quand c'est prêt.

[   Je veux une démo   ]
Voir comment ça marche ↓

Sans borne · Sans app · Sans matériel à acheter
Installé en moins d'une heure
```

Le hero n'affiche **aucune capture d'écran lourde** : visuel léger en HTML/CSS/SVG inline (mock de QR + carte de commande stylisée) ou image optimisée < 40 Ko, avec `alt` descriptif fourni dans `copy.fr.md`. Pas de carrousel, pas de vidéo, pas de police web externe.

---

## 6. Direction artistique et UX

- **Mobile-first 360 px** : une seule colonne jusqu'à 720 px, grille 2 colonnes pour les features/compatibilité au-delà de 720 px, largeur de lecture max ~72 caractères.
- **Cibles tactiles ≥ 44 px**, contraste AA minimum (texte sur fond clair très contrasté, lisible en plein soleil sur téléphone).
- **Typographie** : police système (`system-ui, -apple-system, "Segoe UI", Roboto, sans-serif`) — zéro requête externe, zéro FOUT, cohérent avec la perf.
- **Palette suggérée** (à reprendre en variables CSS dans la feuille de style Propshaft, cohérente avec l'app existante) :
  - encre / texte : `#1a1a1a`
  - fond principal : `#ffffff`, fond alterné : `#f6f5f1`
  - accent principal (CTA, liens) : à reprendre de l'identité de l'app (vert/orange vif) — un seul accent fort, boutons pleins, focus visible
  - erreurs formulaire : rouge contrasté, jamais uniquement la couleur (message texte + icône)
- **Composants** : boutons `.btn` réutilisés de l'app si disponibles ; cartes simples bord fin/ombre légère ; icônes SVG inline (pas de lib d'icônes, pas de CDN).
- **Animations** : aucune ou micro-transitions CSS uniquement ; respecter `prefers-reduced-motion`.
- **Accessibilité** : un seul `h1`, hiérarchie `h2`/`h3` respectée, formulaire avec `<label>` visibles, erreurs reliées aux champs (`aria-describedby`), `aria-live` pour le message de succès/erreur, skip-link « Aller au formulaire ».
- **Aucune dépendance externe** : pas de Google Fonts, pas de CDN JS, pas de carte, pas de widget, pas de pixel — RGPD et perf.

---

## 7. SEO de base et Open Graph

- `<html lang="fr">`, `<title>` ≈ 55–60 caractères, `<meta name="description">` ≈ 150–160 caractères — textes exacts dans `copy.fr.md` §0.
- URL canonique : `https://bipcarte.fr/` en prod. Sur staging : `noindex, nofollow` (meta robots déjà géré par l'environnement staging) — **ne pas** mettre l'URL de staging dans une balise canonique, OG ou sitemap.
- Open Graph : `og:type=website`, `og:site_name=Bipcarte`, `og:title`, `og:description`, `og:url` (prod uniquement), `og:image` (`https://bipcarte.fr/og-image.png`, 1200×630, à produire — placeholder accepté au MVP si fichier présent dans `public/`), `og:locale=fr_FR`, `twitter:card=summary_large_image` (facultatif).
- `robots.txt` : autoriser `/` en prod ; sur staging, `Disallow: /` ou meta `noindex` déjà en place — ne jamais exposer d'URL avec Basic auth ni de lien de staging.
- Balisage structuré optionnel (facultatif, non bloquant) : `Organization` (nom Bipcarte, url) et `FAQPage` pour la FAQ — uniquement si le contenu est strictement identique au visible (PAS de note ni de critique inventée).
- Un seul `h1` par page (celui du hero). Les libellés d'ancres doivent correspondre aux textes de la nav.

---

## 8. Formulaire « Je veux une démo »

### Champs (labels exacts dans `copy.fr.md` §10)

| Champ | Type | Obligatoire | Notes |
|---|---|---|---|
| Nom du restaurant | texte | oui | max 120 car., autocomplete="organization" |
| Ville | texte | oui | max 120 car., autocomplete="address-level2" |
| Téléphone ou e-mail | texte | oui | au moins l'un des deux ; validation serveur : format e-mail OU téléphone FR plausible (accepter aussi un format laissé libre contenant un e-mail ou ≥ 8 chiffres) |
| Votre message (facultatif) | textarea | non | max 1000 car., placeholder d'exemple : « Combien de tables ? Imprimante 80 mm ? Vos questions… » |
| Consentement RGPD | case à cocher | oui | « J'accepte que mes coordonnées soient utilisées pour me recontacter au sujet de ma demande de démo. » + lien mentions légales |
| Champ piège (honeypot) | caché | — | nom neutre (ex. `site_web`), masqué en CSS (`display:none` + `tabindex=-1` + `autocomplete="off"`), si rempli → succès factice, rien n'est enregistré |

### Sécurité et anti-spam (à spécifier par Théo, testé par Nora)

- **Validation serveur** stricte (présence, longueurs max, format, consentement exigé), messages d'erreur en français et affichés au niveau du champ + résumé.
- **Rate-limit** par IP (ex. 5 soumissions / 10 min) avec réponse 429 ou message générique ; ne pas dépendre d'un service tiers (Rails 8 `rate_limit` / cache local).
- **Honeypot** : si rempli → réponse de succès sans écriture ni envoi.
- Protection CSRF Rails standard + `authenticity_token`.
- **Aucun secret** dans le HTML (pas de clé d'API mail exposée), pas de Basic auth dans les URL de staging.
- **Persistance** : au choix de Théo — modèle `DemoRequest` en base (recommandé pour l'admin interne et les tests) et/ou notification e-mail vers l'adresse board `[EMAIL_DEMO]` via Action Mailer (à configurer au déploiement, pas de clé en dur). Si l'email échoue, la demande reste stockée : ne jamais perdre une demande.

### Parcours et messages

- Envoi valide → message de succès affiché sur place (ou redirection vers `#demo` avec bandeau succès) : « Merci ! Votre demande est bien enregistrée. Nous vous recontactons sous 1 jour ouvré. » — pas de nouveau champ.
- Envoi invalide → rester sur `#demo`, valeurs saisies conservées (sauf champs sensibles), messages d'erreur par champ.
- État d'envoi : bouton désactivé + libellé « Envoi en cours… » (Turbo, sans build JS).
- Un e-mail de réponse n'est **pas** promis au visiteur au-delà du rappel humain sous 1 jour ouvré (formulation : « Nous vous recontactons sous 1 jour ouvré », pas de SLA contractuel).

---

## 9. Mentions légales / CGU — gabarits à trous

Les textes sont dans `copy.fr.md` §12, avec les trous `[...]` à remplir par le board à la mise en prod (les valeurs ne doivent pas être inventées par un agent) :

- `[RAISON_SOCIALE]`, `[FORME_JURIDIQUE]`, `[CAPITAL]`, `[SIREN_RCS]`, `[SIEGE_SOCIAL]`
- `[EMAIL_CONTACT]`, `[TELEPHONE_CONTACT]`
- `[DIRECTEUR_PUBLICATION]`
- `[HEBERGEUR_NOM]`, `[HEBERGEUR_ADRESSE]`, `[HEBERGEUR_TELEPHONE]` (hébergeur à confirmer selon T-04 : VPS ou prestataire)
- `[DUREE_CONSERVATION_DEMANDES]` (durée de conservation des demandes de démo, à valider board)
- `[NUMERO_TVA]` le cas échéant.

Au MVP, ces pages peuvent afficher les trous de manière sobre (ex. `Mentions légales — à compléter avant mise en production`) **interdites en production publique** : la mise en prod `bipcarte.fr` est bloquée tant que les trous ne sont pas remplis (à vérifier avant COM-31/prod). Page CGU : conditions d'utilisation du service et du site, responsabilité, propriété intellectuelle, droit applicable — gabarit fourni.

---

## 10. Contraintes techniques à passer à Théo (puis Nora)

- **Rails 8 uniquement** : route `root "home#index"` (déjà existante, contrôleur `HomeController#index` à remplacer), vues ERB dans `app/views/home/`, CSS Propshaft dans `app/assets/stylesheets/` (fichier dédié `landing.css` ou section dédiée), Importmap sans bundler. **Aucun `package.json`, aucun `node_modules`, aucun JSX, aucune dépendance npm.**
- **Aucun tracker tiers** : pas de Google Analytics, Matomo, Meta Pixel, Hotjar, Plausible, pas de cookies non essentiels, pas de bannière cookie inutile. Le seul cookie éventuel est le cookie de session Rails nécessaire au CSRF du formulaire.
- **Perf** : page < 2 s en 4G (objectif LCP < 2,5 s, page HTML + CSS < ~100 Ko, images optimisées et dimensionnées, `loading="lazy"` sous la ligne de flottaison, aucune police/ressource externe). Prévoir un test de perf simple (poids de la réponse, absence d'URL externes) ou vérification manuelle documentée.
- **Mobile-first 360 px**, boutons ≥ 44 px, pas de débordement horizontal.
- **SEO** : title/meta description/OG/canonical par environnement (prod vs staging), `noindex` sur staging, `lang="fr"`.
- **Formulaire** : modèle + validation + rate-limit + honeypot + consentement ; notification e-mail ou stockage (cf. §8) ; tests modèle + requête + système Capybara.
- **Routes légales** : `/mentions-legales`, `/cgu` (placeholders) — ou section ancrée si Théo juge plus simple au MVP, mais les liens du footer doivent fonctionner.
- **Staging** : `/` accessible sans Basic (pour ouvrir la page au board) — coordonner avec Théo pour que le Basic reste actif sur `/admin`, `/kitchen`, `/display`, `/r/*`. La prod `bipcarte.fr` ne part qu'après validation board (COM-31).
- **Jalon** : à placer dans **M4**, avant la mise en prod pilote.
- **Qualité** : respecter `QUALITE.md` (tests verts + linters, TDD, SimpleCov).

---

## 11. Critères d'acceptation (checklist de recette)

1. `GET /` en prod (et sur staging sans Basic) retourne 200, HTML `<html lang="fr">`, title et meta description exacts de `copy.fr.md` §0.
2. La page contient toutes les sections dans l'ordre du §5.2 et tous les textes de `copy.fr.md` (hero, problème, 3 étapes, features, compatibilité, pour qui, offre pilote, FAQ, formulaire, footer).
3. Aucune mention hors MVP (§4.2) : vérification par recherche de mots interdits (paiement en ligne, SMS, multi-langue, fidélité, réservation, multi-restaurants, tarif chiffré, « à partir de », etc.).
4. Aucun lien/ressource externe (police, CDN, script, tracker) dans le HTML rendu — vérifié par test ou revue.
5. Mobile 360 px sans scroll horizontal, CTA et champs tactiles ≥ 44 px, contraste AA, `h1` unique.
6. Ancre `#demo` atteignable depuis l'en-tête et le hero ; formulaire : champs/labels exacts, validation client + serveur, honeypot, consentement obligatoire, rate-limit, succès sans perte de demande (email ou stockage).
7. Tests verts : modèle (validations + honeypot/rate-limit si extrait), requête (`GET /`, `POST` formulaire valide/invalide/rate-limité, routes légales), système Capybara (parcours mobile : lire le hero, aller au formulaire, envoyer et voir le succès).
8. Liens footer `/mentions-legales` et `/cgu` fonctionnels, textes à trous présents, `noindex` correct en staging, aucune URL ou secret de staging affiché.
9. Perf : page servie < 2 s en 4G simulée, aucun asset externe bloquant.
10. La landing est rattachée au jalon **M4** et le ticket d'intégration pour Nora est créé par Théo.

---

## 12. Points à faire trancher (board / Théo)

1. **Adresse de réception des demandes de démo** (`[EMAIL_DEMO]`) et durée de conservation RGPD des demandes (`[DUREE_CONSERVATION_DEMANDES]`).
2. **Identité légale** (raison sociale, SIREN, siège, hébergeur) à remplir avant mise en prod — COM-30 (INPI) et T-04.
3. **Hébergement exact** pour la ligne hébergeur des mentions légales.
4. **Tarification** : aucune à afficher tant que le board n'a pas validé — en attendant, « offre pilote · nous consulter ».
5. **Open Graph** : produire `/og-image.png` (1200×630) ou valider un placeholder au MVP.
6. **Cohérence spec** : `decisions.json` doit passer F26 en CŒUR (20 features) — porté par COM-32. Le copy inclut F26.

---

## 13. Fichiers et passation

- `docs/landing/brief.md` — ce document (Camille).
- `docs/landing/copy.fr.md` — tous les textes FR prêts à intégrer (Camille).
- `docs/landing/spec-technique.md` — spécification technique d'intégration (Théo, COM-36) : routes, contrôleurs, modèle `DemoRequest`, layout/CSS, SEO, staging, tests, DoD. Fait foi pour le comportement.
- **Théo** : relire le brief, produire la spécification technique + le ticket d'intégration pour Nora (route `/`, gabarits ERB, CSS Propshaft, modèle/notification email, tests modèle/requête/Capybara, perf, SEO, rate-limit), et l'inscrire au jalon **M4**.
- **Nora** : intégrer la landing en Rails 8/Hotwire conformément au ticket de Théo et à `copy.fr.md`.
