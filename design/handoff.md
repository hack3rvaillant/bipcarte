# Handoff implémentation — design system & maquettes Bipcarte

> Auteur : Mila (designer senior) · ticket COM-46 · 15 décembre 2026.
> Objet : ce qui est prêt à intégrer, ce qui manque côté Rails, les composants CSS réutilisables, le comportement Stimulus attendu et les priorités (M2 / M3 / M4).
> **Périmètre : aucune refonte fonctionnelle.** Les maquettes décrivent le rendu attendu des 20 features CŒUR ; le comportement métier reste celui de `MVP_SPEC.md` et des tickets existants.

---

## 1. État actuel du dépôt (constats)

Vérifié sur `main` (commit `a0a7aa8`) :

| Zone | Fichier existant | Constat |
|---|---|---|
| Layout public | `app/views/layouts/application.html.erb` | Pas de `<html lang="fr">` sur le layout principal (admin l'a). `stylesheet_link_tag "tailwind"` (feuille compilée du design system) + `stylesheet_link_tag :app` sont inclus dans le layout (mise à jour COM-47). |
| Carte client | `app/views/customer/menus/show.html.erb` + `application.css` (545 l.) | Fonctionnel (F03/F04/F05/F15/F16) mais styles locaux hétérogènes : `--bipcarte-*` (6 variables) vs nouveaux `--bip-*`, boutons `.button-primary`, pas de distinction visuelle des statuts d'occupation. `tables.css` gère la planche QR. |
| Confirmation | — | Pas de vue dédiée : la confirmation fait partie du flux F06/T-08 (à créer côté Nora). |
| Suivi client | `app/views/customer/orders/show.html.erb` | Coquille vide (`<h1>Suivi de commande</h1>` + data attributs) — maquette 03 prête. |
| `/kitchen` | `app/views/kitchen/index.html.erb` | Coquille vide — maquette 04 prête (statuts, tickets, sonnerie côté Stimulus/Turbo Stream à brancher par T-09). |
| `/display` | `app/views/display/index.html.erb` | Coquille vide — maquette 05 prête. |
| `/staff` (F26) | — | Aucune vue (ticket COM-34 en cours). Maquette 06 prête. |
| Admin | `app/views/admin/**`, `app/views/layouts/admin.html.erb` | Vues existantes (login, menu, tables, import, CRUD) avec styles minimaux ; pas de classes de composants partagées. Maquettes 07–11 = cible visuelle. |
| Landing | `app/views/home/index.html.erb` | Placeholder — maquette 12 prête (copy Camille/Brief COM-33, intégration COM-43). |
| Tokens | `app/assets/tailwind/application.css` | **Migré en COM-47** : tokens `--bip-*` dans `@layer base` + alias Tailwind `@theme inline`, composants/partials dans `app/views/shared/ui/`, style guide sur `/styleguide` (cf. `design/style-guide.md`). |

---

## 2. Ce qui est prêt (cette branche, PR à relire Inès puis Théo)

- `design/logo/*.svg` — 5 SVG (clair, sombre, symbole, favicon 32, icône PWA 512 maskable).
- `design/brand.md` — charte (palette, typo, grille, ton de voix, accessibilité).
- `design/maquettes/*.html` + `maquettes.css` — 13 écrans + sommaire, autonomes (zéro appel externe).
- `design/handoff.md` — ce document.
- `app/assets/tailwind/application.css` — tokens `--bip-*` + thème Tailwind v4 (remplace `design_tokens.css`, supprimé pour éviter le doublon).
- `app/views/shared/ui/_*.html.erb` — 23 partials du design system (boutons, badges, formulaires, dialogues, impression…).
- `/styleguide` — style guide vivant (dev/staging ; 404 en production sauf gérant connecté) + `design/style-guide.md`.
- Les layouts `application` et `admin` sont modifiés (ajout de `stylesheet_link_tag "tailwind"`), le layout `styleguide` et la vue `styleguide/index` sont ajoutés ; aucune vue métier existante n'est refactorée → **aucun changement fonctionnel**.

---

## 3. Écarts à implémenter côté Rails

### 3.1 Composants CSS à extraire (préfixe `.bip-*`, à créer dans `app/assets/stylesheets/`)

Les classes ci-dessous existent déjà dans `design/maquettes/maquettes.css` et sont prêtes à être copiées dans des feuilles dédiées (une par domaine, pour rester lisible sous Propshaft) :

| Feuille cible | Classes | Remplace / complète | Priorité |
|---|---|---|---|
| `components/buttons.css` | `.bip-btn`, `--primary`, `--secondary`, `--ghost`, `--dark`, `--success`, `--danger`, `--lg`, `--sm`, `--block`, `.bip-btn-row` | `.add-button`, `.button-primary`, `.button-secondary`, `.order-link` | **P0** |
| `components/forms.css` | `.bip-field-label`, `.bip-input`, `.bip-textarea`, `.bip-select`, `.bip-counter`, `.bip-error-text`, `.bip-switch` (F28) | styles inline des formulaires admin, `.note-input` | **P0** |
| `components/pills.css` | `.bip-table-pill`, `.bip-status-pill--received/preparing/ready`, `.bip-tag*`, `.bip-out-badge`, `.bip-round-tag`, `.bip-catpill`, `.bip-catnav` | `.table-badge`, `.category-link`, `.item-label`, `.option-group-required` | **P1** |
| `components/menu.css` | `.bip-dish*`, `.bip-menu`, `.bip-cat-title`, `.bip-hero-photo`, `.bip-tags`, `.bip-price`, `.bip-kcal` | `.menu-item`, `.item-summary`, `.item-detail`, `.item-price`… | **P1** |
| `components/sheet.css` | `.bip-sheet*`, `.bip-optgroup*`, `.bip-opt*` | `.item-sheet*`, `.option-group*`, `.option*` | **P1** |
| `components/cart.css` | `.bip-cartline*`, `.bip-qty*`, `.bip-cartbar*`, `.bip-total-row`, `.bip-mention` | `.cart-line*`, `.cart-toggle`, `.cart-drawer*` | **P1** |
| `components/order.css` | `.bip-confirm*`, `.bip-order-number`, `.bip-pay-note`, `.bip-tracking-head`, `.bip-steps*`, `.bip-ready-banner`, `.bip-recap*` | à créer avec les vues confirmation/suivi | **P1** |
| `components/kds.css` | `.kds*` (mode sombre, colonnes, tickets, chips, actions) | à créer avec T-09 | **P2** |
| `components/display.css` | `.display*` | à créer avec F19 | **P2** |
| `components/admin.css` | `.admin*`, `.login-*`, `.draft-row`, `.dropzone`, `.qr-*`, `.a4-*` | styles épars de `admin/**`, `tables.css` | **P2** |
| `components/states.css` | `.bip-empty*`, `.bip-skeleton*`, `.bip-banner--*`, `.bip-errorstate` | à créer | **P2** |

> Convention : garder les variables historiques `--bipcarte-*` de `application.css` en alias des nouveaux tokens (`--bipcarte-accent: var(--bip-color-primary)`, etc.) **le temps de la migration**, puis les supprimer. Ne pas casser `tables.css` (planche QR) : l'adapter aux tokens sans changer la structure.

### 3.2 Écarts vue par vue

| Écran | Vue Rails | Écart principal | Ticket / priorité |
|---|---|---|---|
| Carte client (01) | `customer/menus/show.html.erb` | Remplacer les styles locaux par les composants `.bip-*` ; barre panier flottante persistante (remplace le bouton « Panier (n) ») ; état « Épuisé » explicite (F28) ; états squelette/vide/404 à brancher. | **P1** — à ordonnancer en M2 (Nora via Théo) |
| Confirmation (02) | à créer (flux F06/T-08) | Vue plein écran : `.bip-confirm` + `.bip-order-number` + `.bip-pay-note`. Un seul bouton primaire « Suivre ma commande ». `aria-live` sur le numéro. | **P1** (dépend de T-08) |
| Suivi (03) | `customer/orders/show.html.erb` | En-tête collant `.bip-tracking-head`, 3 étapes `.bip-steps`, bannière `.bip-ready-banner` (F19), bouton « Ajouter » (F07), mention comptoir (F10). | **P1** (avec T-08/F19) |
| `/kitchen` (04) | `kitchen/index.html.erb` | Board 3 colonnes `.kds-board`, cartes `.kds-ticket` avec bord gauche de statut, allergènes/notes en évidence, boutons 48 px, bandeau reconnexion, état vide. | **P2** — T-09 (COM-23) |
| `/display` (05) | `display/index.html.erb` | Écran sombre plein viewport, `.display-num` clamp 80–176 px, tri récent → ancien, état vide, pas d'interaction. | **P2** — F19 |
| `/staff` (06) | à créer | 3 étapes : table → carte → panier ; bandeau « Mode personnel » ; réutiliser le composant panier en mode personnel ; garde d'accès staff. | **P2** — COM-34 (en cours) |
| `/admin/login` (07) | `admin/sessions/new.html.erb` | Carte centrée `.login-card`, messages d'erreur français, bouton « Afficher le mot de passe », état rate-limit (vue `rate_limited` existante à harmoniser). | **P2** |
| `/admin/menu` (08) | `admin/menus/show.html.erb`, `admin/menu_items/*`, `admin/categories/*`, `admin/option_groups/*`, `admin/options/*` | Interrupteur `.bip-switch` « Épuisé » sur chaque ligne (F28), pastille « Allergènes à vérifier » (F15), en-tête « Aperçu client / Importer », états vides et validation. | **P2** |
| `/admin/tables` + QR (09) | `admin/tables/index.html.erb`, `print.html.erb`, `tables.css` | Liste avec URL stable + statut actif, bouton « Imprimer les QR (A4) », planche `.a4-sheet` 3×4 avec `.qr-label` ; règles d'impression §4 ci-dessous. | **P2** |
| Import F31 (10) | `admin/menu_imports/new.html.erb`, `show.html.erb`, `_import_state.html.erb` | 4 états visibles (dépôt, extraction, échec → saisie manuelle, brouillon), lignes à vérifier en ambre, publication explicite avec confirmation. | **P2** |
| `/admin/orders` (11) | à créer (lecture seule) | 4 chiffres du jour + liste chronologique + détail par tour ; filtre Aujourd'hui/Hier. | **P2** |
| Landing (12) | `home/index.html.erb` | Structure + hiérarchie de la maquette ; copy = Camille (COM-33), intégration = COM-43 (Nora). | **P2** — COM-43 |
| Tickets 80 mm (13) | `/kitchen/tickets/:order_round_id?station=…` (à créer) | Vue ERB dédiée + `@media print` 80 mm ; un ticket par poste. | **P2** — T-09 |

### 3.3 Comportement Stimulus attendu (rappel, sans nouvelle logique métier)

| Contrôleur | Actions / cibles | Événement déclencheur | Note design |
|---|---|---|---|
| `cart` (existant) | `openSheet`, `closeSheet`, `groupChanged`, `addToCart`, `updateNoteCounter`, `openDrawer`, `submitOrder` | clic « Ajouter », changement d'option, saisie note | Ajouter l'état visuel « groupe obligatoire manquant » (`.bip-error-text` sous le groupe + bouton `disabled`), la surbrillance `.bip-opt--checked`, et le compteur panier dans `.bip-cartbar-count`. |
| `cart` (mode staff, F26) | idem + sélection table | `staff#selectTable` | Réutiliser le même contrôleur avec `data-cart-mode="staff"` ; ne pas dupliquer la logique de panier. |
| `status_poll` (existant) | rafraîchit le suivi (frame / fetch) | polling 3 s ou Turbo Stream | Au passage `Prête` : afficher `.bip-ready-banner`, jouer le son local (après premier geste), `navigator.vibrate([200,100,200])` si autorisé. Respecter `prefers-reduced-motion`. |
| `kitchen` (à créer avec T-09) | actions statut `En préparation` / `Prête` / `Servie` ; sonnerie | Turbo Stream nouvelle commande / changement statut | Mettre en évidence la nouvelle carte (flash 2 s) ; sonnerie locale (fichier court embarqué, pas d'URL externe) ; un seul tap par transition. |
| `menu_import` (existant) | upload, états extraction/échec, édition brouillon | changement de fichier, submit | Afficher les 4 états de la maquette 10 ; ne jamais publier sans clic « Publier la carte » + confirmation. |
| `menu_editor` (à créer) | `toggleAvailability` (F28) | changement de l'interrupteur | Mettre à jour la ligne (opacité, badge « Épuisé ») sans rechargement ; toast « Enregistré ✓ ». |
| `display` (à créer/SSE) | mise à jour de la grille des numéros | Turbo Stream / polling | Bordure jaune 1,5 s sur le numéro nouveau, pas de clignotement. |

> Aucun appel externe, aucune police ou image distante, aucun tracker dans ces comportements.

---

## 4. Spécifications d'impression

### 4.1 Tickets cuisine 80 mm (F23) — maquette 13

- `@page { size: 80mm auto; margin: 2mm }` ; largeur utile 72 mm ; police système 12,5–15 px (numéro 34 px), noir sur blanc.
- Contenu : poste (20 px, majuscules), nom du resto, `#numéro` + table (ou « À emporter »), Tour, heure ; lignes `qté × nom` + options ; note encadrée ; allergènes en majuscules ; pied « Bon de préparation — TVA à la caisse · Bipcarte ».
- **Un ticket par poste** ne contenant que ses lignes ; aucun prix ; aucun bitmap lourd.
- Vue ERB dédiée `print.html.erb`, impression navigateur, pas de pilote thermo.

### 4.2 Planche QR A4 (F32) — maquette 09

- `@page { size: A4 portrait; margin: 10mm }` ; grille 3 colonnes × 4 lignes = 12 étiquettes max (8 par défaut), `break-inside: avoid`.
- Étiquette : QR ≥ 30 mm (noir `#14181f` sur blanc, quiet zone 4 modules, généré serveur via `rqrcode`), nom du resto (10 px), « Table N » (16 px gras), « Scannez pour commander » (10 px).
- En-tête de planche : nom du resto + « Bipcarte — planche QR · N tables · A4 » ; pied : « Commandez, on vous appelle. · bipcarte.fr ». Plus de 12 tables = plusieurs pages.
- Le QR ne doit pas dépendre de la couleur braise (lisible en N&B).

### 4.3 États génériques à harmoniser partout

| État | Rendu | Classe |
|---|---|---|
| Chargement | squelette (pas de spinner plein écran) | `.bip-skeleton`, `.bip-skeleton--line`, `.bip-skeleton--photo` |
| Vide | icône + titre + phrase + action | `.bip-empty`, `.bip-empty--dark` |
| Erreur réseau | bannière rouge + « Réessayer », données conservées | `.bip-banner--error` |
| Reconnexion | bannière ambre discrète, dernière valeur affichée | `.bip-banner--warn` |
| Succès discret | toast bas « Enregistré ✓ » | à ajouter (`components.states.css`) |

---

## 5. Priorités & ordonnancement (proposition à Théo)

1. **Maintenant (M2, P1)** — appliquer les tokens + composants de base aux vues client existantes et aux nouvelles vues de commande :
   - `buttons.css`, `forms.css`, `pills.css`, `menu.css`, `sheet.css`, `cart.css` ; carte client (01) ; confirmation (02) ; suivi (03).
   - Ticket à créer pour **Nora** (voir §6). Objectif : aucune vue cliente ne garde ses styles ad hoc `--bipcarte-*` hors alias.
2. **M2/M3 (P1)** — `order.css` + `status_poll` (bannière prête F19) ; `states.css` ; `/kitchen` (04) + tickets (13) dans le ticket T-09 déjà ouvert (COM-23) ; `/display` (05) F19.
3. **M3/M4 (P2)** — `admin.css` + `/admin/*` (07–11) ; `/staff` (06) dans COM-34 ; landing (12) dans COM-43 ; icônes PWA/favicon définitifs.

**Contrainte qualité** : à chaque PR touchant `app/assets`, relancer `bin/rails test`, `bin/rubocop` et `bin/brakeman` (aucun fichier Ruby modifié par le design ; si un partial/layout est modifié, la CI doit rester verte). Respecter `QUALITE.md` (pas de `--no-verify`).

---

## 6. Ticket d'implémentation à créer pour Nora (ordonnancé par Théo)

**Titre proposé** : `Design — Appliquer le design system Bipcarte aux vues existantes (tokens CSS + composants .bip-*, maquettes COM-46)`

**Contenu proposé (à copier dans le ticket)** :
- Lire `design/brand.md` et `design/handoff.md` (section 3).
- Ajouter les feuilles `app/assets/stylesheets/components/{buttons,forms,pills,menu,sheet,cart,order,states}.css` en reprenant les classes `.bip-*` de `design/maquettes/maquettes.css` (ne pas réimplémenter les valeurs : elles viennent de `app/assets/tailwind/application.css`). Depuis COM-47, préférer les partials `app/views/shared/ui/` (Tailwind) plutôt que ces feuilles.
- Alias temporaires dans `application.css` : `--bipcarte-ink: var(--bip-color-ink)` etc., puis migrer les vues une par une.
- Vues cibles : `customer/menus/show` (émettre `bip-status`/épuisé), `customer/orders/show`, `admin/sessions/new`, `admin/menus/show`, `admin/menu_items/*`.
- Respecter les maquettes `design/maquettes/01`, `03`, `07`, `08` ; **aucune modification fonctionnelle** (routes, params, logique métier inchangés).
- Tests : suite existante verte + tests système inchangés ; rubocop/brakeman verts ; pas de nouvelle dépendance.
- PR séparée, branche `feat/COM-<n>-design-system-application`, revue Inès puis merge Théo.

**Demande à Théo** : créer ce ticket, l'assigner à Nora et l'ordonnancer en M2 (P1). Ce ticket ne dépend pas de COM-46 pour être créé (les fichiers sont sur la branche `design/COM-46-…`, à merger avant que Nora ne commence).

---

## 7. Points à arbitrer (Camille / board)

1. **Conformité de la palette** : la braise `#c2410c` remplace le rouge historique `#b91c1c` d'`application.css` — accord pour convergence (le rouge passé n'était pas validé comme couleur de marque).
2. **Champ `bip-station` par défaut** : un plat sans poste renseigné part-il au poste « Cuisine » (proposition) ou est-il bloqué à la publication ?
3. **Import F31** : durée d'extraction avant repli saisie manuelle (proposition 60 s) ; suppression de l'image importée après validation (proposition : oui).
4. **Landing** : champs du formulaire de démo et mention RGPD (hors design, à trancher avec Camille/Hélène en COM-43).
5. **Icônes PWA/favicon** : remplacer `/icon.png` et `/icon.svg` par les SVG `design/logo/` (gain de netteté, même poids) — à faire côté Théo/Nora.
6. **Sonnerie / son « prête »** : fichiers audio locaux libres de droits à fournir (proposition : un « bip » court ≤ 10 Ko, à intégrer dans `app/assets/audios/` — pas de licence payante).

---

## 8. Mise à jour COM-47 — design system Tailwind v4 (partials + style guide)

- **Setup** : gem `tailwindcss-rails ~> 4.7` (Tailwind v4 CSS-first, aucun Node), entrée `app/assets/tailwind/application.css` (tokens `--bip-*` + `@theme inline`), sortie `app/assets/builds/tailwind.css` (ignorée par git), chargée par `stylesheet_link_tag "tailwind"` dans les layouts `application`, `admin` et `styleguide`.
- **Partials prêts à l'emploi** dans `app/views/shared/ui/` : `_button`, `_badge`, `_status_pill`, `_card`, `_alert`, `_flash`, `_empty_state`, `_spinner`, `_input`, `_textarea`, `_select`, `_checkbox`, `_switch`, `_quantity_stepper`, `_bottom_sheet`, `_modal`, `_tabs`, `_topbar`, `_price`, `_order_number`, `_table`, `_print_ticket_80mm`, `_print_qr_sheet_a4`. Exemples et états : `design/style-guide.md` et `/styleguide`.
- **Style guide vivant** : `GET /styleguide` (dev/staging ; 404 en prod sauf gérant connecté).
- **Intégration progressive (Nora, ordonnancement Théo)** : convertir écran par écran en remplaçant les classes legacy par les partials, puis supprimer les règles legacy correspondantes. Attention : `application.css`/`tables.css` sont non-layerées et priment sur les utilitaires Tailwind tant qu'elles existent. Priorités : (1) nouveaux écrans F26 `/staff`, import F31, landing COM-43 → partials obligatoires ; (2) carte client + suivi + confirmation ; (3) `/kitchen` + `/display` (mode sombre `bg-night`, `_order_number dark: true`) ; (4) admin.
- **Docs** : `design/brand.md` et `design/maquettes/` pointent désormais vers `app/assets/tailwind/application.css` (`design_tokens.css` supprimé). Reste à Théo : `MVP_SPEC.md` §8 + `decisions.json`.

---

## 9. Mise à jour COM-110 — landing funnel pilote (CTA démo autonome + formulaire « Devenir pilote »)

> Auteure : Mila · 15 décembre 2026. **Statut : copy + maquette prêtes ; implémentation Rails à faire par Nora après fusion de COM-108 (URL démo) et COM-109 (formulaire).**
> Sources : copy `docs/landing/copy-funnel-pilote.md`, maquette `design/maquettes/12b-landing-funnel-pilote.html` (états nominal / erreur / succès, mobile 360 px minimum — captures à 390 px — et desktop).

### 9.1 Ce qui change dans la landing (vue `app/views/home/index.html.erb`)

| Zone | Avant (`#demo`) | Après (COM-110) |
|---|---|---|
| Header (collant mobile) | CTA « Je veux une démo » → `#demo` | CTA « Voir la démo — Kebab du Coin » → `[URL_DEMO]` ; nav « Devenir pilote » → `#devenir-pilote` |
| Hero | 2 CTA : « Je veux une démo » (`#demo`) + « Voir comment ça marche » | CTA principal « Voir la démo — Kebab du Coin » (`[URL_DEMO]`), micro-texte « Démo ouverte, sans compte ni rendez-vous. Restaurant fictif. », lien secondaire « Devenir pilote » (`#devenir-pilote`) ; 3 puces de réassurance mises à jour (copy §B) |
| Nouvelle section `#demo-autonome` | — | Bloc sombre « Kebab du Coin — démo » (3 puces ✓, CTA démo, mention « restaurant fictif ») |
| Nouvelle section `#devenir-pilote` | — | 3 étapes (Vous testez la démo / Vous demandez à devenir pilote / On vous installe sous 7 jours) + ligne de réassurance + bouton « Devenir pilote » → `#devenir-pilote-form` |
| Nouveau bloc `#ce-que-comprend-le-pilote` | Section « offre pilote » existante conservée | Liste courte des features CŒUR + encadré ambre « Ce que Bipcarte ne fait pas aujourd'hui » (8 négations, copy §E) |
| Formulaire (`#devenir-pilote-form`, alias `#demo`) | « Je veux une démo » : 4 champs + message | « Devenir pilote » : + champ fichier facultatif `menu_file` (photo/PDF), libellés et consentement (copy §F), succès avec lien démo (copy §F) |
| FAQ | 10 questions | + Q11 et Q12 (copy §G) |

- **Ancres** : conserver `id="demo"` sur le formulaire (alias de `#devenir-pilote-form`) pour ne casser aucun lien existant (emails, kit Léon, `DemoRequestsController#create` redirige déjà vers `root_path(anchor: "demo")`). Un seul `id` par élément : porter `id="devenir-pilote-form"` sur la `<section>` du formulaire et ajouter juste avant son `<h2>` un `<span id="demo" aria-hidden="true"></span>` (ou l'inverse : la section garde `id="devenir-pilote-form"`, l'ancre `#demo` est l'ancre vide), pour que `/#demo` et `/#devenir-pilote-form` mènent au même bloc.
- **CTA démo** : une seule source de vérité pour l'URL. Proposition à Théo : `LandingHelper#demo_demo_url` ou ENV validé par COM-108 ; tant que la valeur n'est pas fournie, **ne pas merger de CTA mort**.
- **ViewComponents (règle `bin/lint-views` / Bipcarte/NoViewPartials)** : les briques réutilisables du funnel (bloc démo sombre, encadré « ne fait pas », étape 1-2-3, champ fichier) doivent être des `render Ui::…Component.new(...)`, pas des partials. Les fragments propres à la seule landing peuvent rester dans `home/index.html.erb`.
- **i18n** : sortir les nouveaux textes dans `config/locales/fr-FR.yml` (convention COM-100/101), clés sous `bipcarte.home.funnel.*` ; pas de texte en dur dans la vue.
- **CSS** : les styles `.fn-*` de la maquette 12b sont à porter en utilitaires Tailwind v4 (se réferer aux tokens `--bip-*`) ; aucun fichier CSS legacy à modifier. Si `landing.css` local doit porter des règles : `.fn-not` (ambre `#9a5b00` sur `#fff4d6`), `.fn-demo-box` (blanc sur `#14181f`), impression `break-inside: avoid`.
- **Stimulus** : rien de neuf attendu. Le formulaire reste un `form_with` Turbo natif ; le champ fichier exige `multipart: true` (potentiellement `data: { turbo: false }` si COM-109 ne gère pas l'upload en fetch — à voir avec Théo).
- **Accessibilité (à coder dans la vue)** : relier l'aide du champ fichier en état nominal par `aria-describedby` (`<p id="menu-file-help">…</p>` + `aria-describedby="menu-file-help"` sur l'input, comme dans la maquette 12b) ; en erreur, lier le message de champ en `aria-describedby` et `aria-invalid="true"` ; déplacer le focus sur le résumé d'erreur (`role="alert"`) après un 422 ; un seul `h1` par page (le hero), la maquette 12b empile des écrans et ne doit pas être reproduite telle quelle sur ce point.

### 9.2 Tests de la landing à mettre à jour (côté Nora, avec COM-109)

- `test/integration/landing_page_test.rb` : nouveaux libellés du hero (CTA démo + CTA pilote), présence de `#demo-autonome`, `#devenir-pilote`, `#ce-que-comprend-le-pilote`, `#devenir-pilote-form` ; 2 nouvelles questions FAQ ; `href` du CTA démo = URL fournie par un helper/méthode stubée (jamais une chaîne inventée dans le test).
- `test/integration/demo_requests_test.rb` : libellés du formulaire « Devenir pilote », champ fichier, message de succès avec lien démo ; honeypot et rate-limit inchangés.
- `test/system/landing_demo_flow_test.rb` : parcours mobile — clic CTA démo (si URL locale disponible) → retour → remplir le formulaire pilote → succès.
- Garde-fous de contenu (spec §5.5) : les négations du bloc « Ce que Bipcarte ne fait pas » contiennent des mots comme « paiement en ligne » ou « application » → **ne pas** étendre un grep global de mots interdits ; tester les motifs non ambigus (€, /mois, abonnement, App Store, Play Store, Stripe, outil de stats).

### 9.3 Ordre d'implémentation conseillé (via Théo)

1. **COM-108** (Théo) : URL démo publique + `LandingHelper` ou ENV.
2. **COM-109** (Théo) : `DemoRequest` enrichi (fichier carte, accusé de réception, notification board).
3. **COM-110 intégration** (Nora) : vue + i18n + tests, sur la base des deux précédents. Designer : Mila disponible pour valider les captures avant/après.
