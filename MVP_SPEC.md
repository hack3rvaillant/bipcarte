# Spec MVP — Bipcarte

**Bipcarte** — commande à table par QR code pour fast-foods indépendants (sans borne).

- **Version** : 1.2 — 14 décembre 2026
- **Statut** : nom retenu par le board (Bipcarte, rang 1 de la shortlist T-01) ; périmètre validé par le board (20 features CŒUR, F26 incluse — décision du 14/12/2026). Prêt à découper en tâches Paperclip.
- **Identité** : nom produit **Bipcarte** · domaine cible `bipcarte.fr` (+ `bipcarte.com`) · slug `/r/bipcarte` · application Rails `bipcarte` · mot d'ordre écran de confirmation « Commandez, on vous appelle. »
- **Reste humain (T-01)** : vérification INPI classes 9/42/43 et achat des domaines `bipcarte.fr` / `bipcarte.com`.
- **Décisions sources** : `decisions.json` (même dossier) — `to_decide` vide ; F26 acceptée le 14/12/2026 (motif : clients illectroniques, le staff prend la commande pour eux).
- **Concurrents de référence** : ChoiceQR, sunday, OKO, MenuDoro, Menuthere, UpMenu, Zenchef (relevé pages publiques, déc. 2026).

---

## 1. Mission

Un client entre dans un fast-food, s'assoit, scanne le QR code de sa table avec l'appareil photo de son téléphone : la carte s'ouvre dans le navigateur, il commande, la commande part en cuisine (écran + ticket), il est prévenu sur son téléphone quand c'est prêt, et il paie au comptoir. **Aucune borne, aucun matériel à acheter, aucune app à installer.**

Objectif à 90 jours : **3 restaurants pilotes** utilisant le service en service réel.

---

## 2. Périmètre MVP — 20 features CŒUR

| ID | Feature | Critère d'acceptation (testable) |
|---|---|---|
| F01 | QR unique par table | Chaque table a une URL stable `/r/{slug}/t/{token}` ; le scan ouvre la carte avec le numéro de table affiché ; aucun champ « table » à saisir. Si la table a une commande en cours, le scan affiche son/ses **numéro(s) de commande** et permet de reprendre le ticket (tour suivant). |
| F02 | Navigateur sans app ni compte | La carte s'ouvre dans Safari iOS / Chrome Android sans installation, sans login, en < 2 s en 4G. |
| F03 | Carte digitale | Affiche catégories, plats (nom, photo, description, prix TTC) ; les modifications sont visibles côté client sans réimpression. |
| F04 | Options et suppléments | Un plat peut avoir des groupes d'options (min/max, obligatoire ou non, +prix par option) ; le total du panier et le ticket reflètent les options choisies. |
| F05 | Note libre par plat | Champ texte ≤ 140 caractères par ligne de commande ; la note apparaît sur le suivi, le KDS et le ticket. |
| F06 | Panier et envoi | Panier persistant (survit au rechargement), quantités ±, total affiché, bouton « Commander » ; crée la commande au statut `reçue` et affiche immédiatement un écran de confirmation avec le **numéro de commande en très grand** (lisible à bout de bras), puis mène à l'écran de suivi. |
| F07 | Commander en plusieurs fois | Bouton « Ajouter » depuis le suivi : la nouvelle sélection est rattachée au même ticket de table avec un numéro de tour incrémenté (Tour 1, Tour 2…), visible sur le KDS et le ticket. |
| F10 | Paiement à la caisse | Aucun paiement dans l'application ; le suivi et le ticket indiquent « à régler au comptoir ». Aucun compte Stripe requis. |
| F15 | Allergènes (14) par plat | Chaque plat porte 0..n allergènes parmi les 14 de l'INCO ; affichés sur la fiche plat, le récapitulatif, le KDS et le ticket ; l'admin signale les plats sans allergène renseigné. |
| F16 | Calories et mentions | Champ kcal optionnel + labels (vegan, végétarien, sans gluten, halal) par plat ; affichés sur la fiche plat. |
| F18 | Suivi de statut client | La page de suivi affiche en en-tête le **numéro de commande en grand** (persistant pendant tout le suivi, y compris après rechargement) et le statut `Reçue / En préparation / Prête`, se rafraîchit seule (≤ 5 s), et survit au rechargement. Le numéro reste consultable en re-scannant le QR de la table tant que la commande est active. |
| F19 | Alerte « commande prête » | Quand le staff passe la commande en `Prête`, la page de suivi affiche une bannière plein écran + son + vibration (si le téléphone autorise) ; un écran d'appel (`/display`, TV ou tablette) affiche les numéros prêts en grand. |
| F22 | Écran cuisine dans un navigateur | `/kitchen` fonctionne sur tablette, TV ou PC ; commandes du jour listées, la plus récente en tête, sonnerie sur nouvelle commande (après premier geste utilisateur) ; chaque carte montre table (ou n° de ticket), tour, lignes, options, notes, allergènes en évidence. |
| F26 | Prise de commande par le staff | Depuis l'écran staff `/staff` (session du personnel, mobile-first, boutons ≥ 44 px), le personnel choisit une table, sélectionne des plats avec options, notes et quantités ; les prix sont recalculés côté serveur ; l'envoi crée la commande via le **même pipeline** que la commande QR : statut `reçue`, numéro de ticket journalier, visible dans `/kitchen`, imprimable en 80 mm par poste, tours multiples (F07) et statuts (F27) possibles ; aucun PII client ; achat/paiement au comptoir (F10). |
| F23 | Tickets imprimés par poste | Chaque plat est assigné à un poste (cuisine, bar…) ; impression 80 mm depuis le navigateur avec : nom du resto, n° de ticket, table ou « à emporter », tour, poste, lignes, options, notes, allergènes ; un ticket par poste ne contenant que ses lignes. |
| F27 | Statuts côté resto | Cycle `reçue → en préparation → prête` (puis `servie`/`retirée` côté staff) ; chaque transition est horodatée et synchronisée KDS ↔ suivi client. |
| F28 | Rupture instantanée | Un interrupteur « épuisé » dans l'admin retire le plat de la carte client (≤ 5 s) et bloque sa commande ; les commandes déjà passées ne sont pas modifiées. |
| F30 | Éditeur de carte | CRUD catégories, plats, options, photos, prix, allergènes, kcal, labels, poste, disponibilité ; réordonnancement ; aperçu client. Utilisable par un gérant non technique. |
| F31 | Import initial de la carte | Le gérant importe sa carte (photo de carte papier ou PDF) → brouillon structuré (catégories, plats, prix) par extraction assistée par IA → écran de relecture/correction → rien n'est publié sans validation explicite. |
| F32 | QR codes imprimables | Génération d'une planche A4 par établissement (étiquettes « Table N — Scannez pour commander ») avec nom et logo du resto ; URL stable, regénération sans casser les QR déjà imprimés. |

**Règle de périmètre** : toute idée qui n'est pas dans ce tableau va dans la section 3, pas dans le code.

---

## 3. Hors périmètre du MVP

- **Plus tard (22)** : F08 plusieurs téléphones/table, F09 paiement en ligne Stripe, F11 split, F12 pourboire, F13 appeler le serveur, F14 traduction, F17 TVA par plat, F20 table non ouverte, F24 sonnerie app gérant, F25 validation staff avant cuisine, F33 multi-établissements, F34 caisse/POS, F35 site + click & collect, F36 réservation, F37 fidélité/CRM, F38 avis Google, F39 statistiques, F40 WhatsApp, F41 app client, F42 marketplaces, F43 IA côté client, F44 Stripe Connect.
- **Rejeté (2)** : F21 buffet à volonté par tours, F29 plan de salle.
- **Sans objet — tranché** : F26 prise de commande par le staff — **acceptée le 14/12/2026** dans le périmètre CŒUR (voir §2 ; clients illectroniques, le staff prend la commande pour eux).

---

## 4. Rôles

| Rôle | Accès | Ce qu'il fait |
|---|---|---|
| Client | `/r/{slug}/t/{token}`, `/r/{slug}/o/{orderId}` | Scanne, commande, ajoute un tour, suit, voit « prête ». Aucune donnée personnelle demandée. |
| Staff / cuisine | `/kitchen`, `/display`, `/staff` | Voit les commandes, fait avancer les statuts, imprime les tickets par poste ; prend la commande au comptoir pour un client illectronique (F26). |
| Gérant | `/admin` | Édite la carte, gère les ruptures, imprime les QR, consulte les commandes du jour. |

MVP mono-établissement : un restaurant = un compte admin (email + mot de passe). Pas de rôles fins, pas de multi-utilisateur.

---

## 5. Parcours principaux

### 5.1 Client (assis à la table)
1. Scan du QR → carte chargée, entête « Table 7 » + nom du resto.
2. Parcours des catégories, ajout au panier (options via bottom sheet, note par plat).
3. Panier → « Commander » → **écran de confirmation : « Commandez, on vous appelle. » + numéro de commande en très grand** (ex. `#042`), puis écran de suivi où le numéro reste affiché en en-tête, statut `Reçue`, mention « à régler au comptoir ». Le client peut revenir voir son numéro à tout moment en rouvrant la page ou en re-scannant le QR de sa table.
4. La page passe en `En préparation` puis `Prête` ; à `Prête` : bannière + son + vibration.
5. Optionnel : « Ajouter » → nouvelle sélection → Tour 2 sur le même ticket.

**Variante client illectronique (F26)** : le client n'a pas de smartphone ou ne veut pas scanner. Le personnel prend la commande sur `/staff` (choix de la table, plats, options, notes, quantités) ; la commande suit **exactement** le même parcours (statut `reçue`, numéro de ticket journalier, `/kitchen`, tickets 80 mm par poste, tours, statuts). Le client n'a pas de page de suivi obligatoire : le numéro lui est annoncé/affiché et le ticket papier fait foi ; il paie au comptoir (F10). Aucune donnée personnelle n'est saisie.

### 5.2 Cuisine / comptoir
1. Nouvelle commande → sonnerie dans `/kitchen` + ticket(s) imprimé(s) par poste.
2. « En préparation » → « Prête » (met à jour le suivi client et `/display`).
3. « Servie / retirée » → sort la commande de la file active.

### 5.3 Gérant (installation)
1. Crée le resto (nom, slug, logo), importe sa carte (photo/PDF) → brouillon → corrige → publie.
2. Crée ses tables, imprime les QR (F32).
3. En cas de plat épuisé, bascule l'interrupteur (F28).

---

## 6. Écrans et routes

| Route | Écran | Notes |
|---|---|---|
| `/r/[slug]/t/[token]` | Carte client + panier (PWA mobile-first) | Token de table opaque, ≥ 128 bits. |
| `/r/[slug]/o/[orderId]` | Suivi de commande client | Polling 3 s ou SSE ; état dans `sessionStorage` + URL. |
| `/kitchen` | KDS (écran cuisine) | Mode plein écran, colonnes `Nouvelles / En préparation / Prêtes`. |
| `/display` | Écran d'appel des numéros prêts | Texte très grand. |
| `/staff` | Prise de commande par le personnel (F26) | Protégé par la session du personnel (même protection que `/kitchen`) ; choix de la table, sélection des plats (options, notes, quantités), envoi → `POST /staff/orders` crée la commande via le pipeline QR. Mobile-first, boutons ≥ 44 px. |
| `/admin/login` | Connexion gérant | |
| `/admin/menu` | Éditeur de carte | + import (F31) dans un sous-écran |
| `/admin/tables` | Tables + QR imprimables | |
| `/admin/orders` | Commandes du jour (lecture) | |
| `/admin/settings` | Nom, logo, slug, mot de passe | |

---

## 7. Modèle de données (PostgreSQL)

Tout est scopé par `restaurant_id` (multi-tenant dès le départ, même si l'UI est mono-établissement).

```
restaurants(id, name, slug UNIQUE, logo_url, created_at)
tables(id, restaurant_id, label, token UNIQUE, active)
categories(id, restaurant_id, name, position)
menu_items(id, restaurant_id, category_id, name, description, price_cents,
           photo_url, available BOOL DEFAULT true, kcal INT,
           labels JSONB, allergens JSONB, station TEXT, position)
option_groups(id, menu_item_id, name, required BOOL, min_sel INT, max_sel INT, position)
options(id, group_id, name, price_delta_cents, position)

orders(id, restaurant_id, table_id, ticket_number INT, ... status TEXT ..., created_at, updated_at)
  -- ticket_number : séquence journalière par restaurant (réinitialisée à minuit)
order_rounds(id, order_id, round_number INT, created_at)
order_items(id, round_id, menu_item_id, name_snapshot, unit_price_cents, qty,
            note, station, options_snapshot JSONB)   -- snapshots pour l'historique
order_events(id, order_id, from_status, to_status, created_at, actor)

-- status orders : received | preparing | ready | served
-- ticket_number unique (restaurant_id, date, ticket_number)
```

- `allergens` : codes parmi `gluten, crustaces, oeufs, poissons, arachides, soja, lait, fruits_a_coque, celeri, moutarde, sesame, sulfites, lupin, mollusques`.
- Pas de table client ni de PII : aucun nom, téléphone, email, carte bancaire.
- Index : `orders(restaurant_id, created_at DESC)`, `menu_items(restaurant_id, available)`.

---

## 8. Architecture technique — décision du 14/12/2026 : Ruby on Rails

**Contrainte non négociable du board : toute l'application est une application web Ruby on Rails. Pas de Next.js, pas de React, pas de SPA, pas de build JavaScript/Node.**

- **App** : **Ruby on Rails 8** (monolithe unique, rendu serveur), Ruby 3.4.2 via rbenv, gem `rails` 8.1.2 déjà installée sur la machine. Nom de l'app : `bipcarte`.
- **Front** : **Hotwire** — Turbo Drive, Turbo Frames, Turbo Streams + **Stimulus** pour les rares interactions (panier, bottom sheet options). Vues ERB, CSS servi par **Propshaft**, JS via **Importmap** (aucun bundler). Léger manifeste PWA + `mobile-web-app-capable` si besoin, sans build.
- **CSS** : **Tailwind CSS v4** via la gem `tailwindcss-rails ~> 4.7` (CLI standalone embarqué, **sans chaîne Node/npm, aucun `package.json`**) — **autorisé par décision du board du 14/12/2026**, qui remplace la décision antérieure « Tailwind interdit ». Entrée `app/assets/tailwind/application.css` (CSS-first, `@theme`), sortie `app/assets/builds/tailwind.css` compilée par `bin/rails tailwindcss:build`, **ignorée par git** (ne pas commiter le CSS compilé ; seul `app/assets/builds/.keep` est suivi). Le build est enchaîné par la gem à `assets:precompile` et à `test:prepare` (donc `bin/rails test` et `bin/rails test:system` ; `db:test:prepare` seul ne déclenche pas le build). **Toujours pas de React, Next.js ni build Node** ; Propshaft, Importmap et Hotwire restent inchangés.
- **Composants de vue (décision board du 14/12/2026, COM-68)** : les partials réutilisables (design system `app/components/ui/`, composants métier réutilisables) deviennent des **ViewComponents** (`gem "view_component", "~> 4.25"`, LTS) — classes Ruby à arguments nommés + template ERB sidecar, testés unitairement via `render_inline`/Capybara. Convention et inventaire : `docs/architecture/vues-viewcomponents.md`. Un partial ne subsiste que pour un fragment de mise en page propre à un seul écran, sans logique.
- **Base** : PostgreSQL via `pg` + migrations ActiveRecord. En dev : Postgres local (Homebrew `postgresql@14`) et `.env` (`DATABASE_URL` / `TEST_DATABASE_URL`).
- **Temps réel** : **Turbo Streams** sur Action Cable (Solid Cable, sans Redis obligatoire) pour `/kitchen`, le suivi client et `/display` ; repli polling 3 s (`turbo_frame_tag` + meta refresh) si WebSocket indisponible.
- **Jobs** : **Solid Queue** (Rails 8 par défaut) — numérotation, timbres, notifications ; **Solid Cache**.
- **QR (F32)** : gem `rqrcode` côté serveur ; planche A4 en vue ERB imprimable (`@media print`), pas de PDF lourd.
- **Tickets (F23)** : vue ERB `/kitchen/tickets/:order_round_id?station=...` en CSS `@media print` (80 mm), impression navigateur ; pas de pilote d'imprimante thermo au MVP.
- **Import de carte (F31)** : upload photo/PDF via ActiveStorage → appel API de vision (modèle multimodal) → JSON brouillon → écran de relecture Stimulus. Échec = saisie manuelle (F30 couvre le CRUD).
- **Auth admin** : générateur d'auth Rails 8 (`bin/rails generate authentication`) : cookie de session HttpOnly + `has_secure_password` ; un seul compte par resto.
- **Hébergement pilote** : VPS Linux 1 vCPU / 2 Go (Kamal 2 + Docker, fournis avec Rails 8) ou équivalent — à trancher avant le pilote. **Plus de Vercel ni de Neon.**
- **Stockage photos** : ActiveStorage sur disque local au MVP (S3-compatible plus tard).
- **Environnement machine agents** : `~/.rbenv/shims` en tête de `PATH` (Ruby 3.4.2, rails 8.1.2, bundler 2.6), Postgres 14 et Redis via Homebrew ; `libpq` présent pour la gem `pg`.

---

## 9. Exigences non fonctionnelles

- **Mobile-first** : cible 360 px, boutons ≥ 44 px, contraste lisible en plein soleil.
- **Perf** : carte < 2 s en 4G ; page de suivi < 500 ms.
- **Fiabilité** : une commande ne peut pas être perdue ; en cas de double tap, idempotence (clé d'envoi côté client, `INSERT` unique).
- **Sécurité** : tokens de table aléatoires (≥ 128 bits) ; rate-limit 1 commande / 5 s / table ; `/admin`, `/kitchen` et `/staff` protégés ; validation serveur des prix (jamais faire confiance au panier client : recalcul du total côté serveur). Pour la prise de commande staff (F26) : idempotence anti-double-tap obligatoire ; le rate-limit applique un plafond global de **30 commandes / minute / restaurant** (décision board du 15/12/2026, qui remplace la formulation « par session/table » ; seuil dans `RateLimit::Policies`, doc `docs/architecture/rate-limiting.md`), bloquant un script sans gêner un enchaînement légitime de commandes par le personnel.
- **RGPD** : aucune donnée personnelle au MVP ; logs de commandes conservés 30 jours ; pas de tracker tiers.
- **Identité de commande = numéro généré, rien d'autre** (principe « numéro McDo ») : le système attribue à chaque commande un numéro séquentiel journalier (`#001`, `#002`…) remis à zéro chaque nuit, sans nom, téléphone, e-mail ni compte. Le **client doit toujours pouvoir voir son numéro** : (a) plein écran au moment de la confirmation, (b) en en-tête de la page de suivi tant que la commande est active, (c) en re-scannant le QR de sa table (qui liste les commandes en cours de la table), (d) en grand sur `/display` quand elle est prête. C'est ce numéro qui figure aussi sur le ticket. Le numéro est lié au ticket de table mais ne contient aucune donnée personnelle.
- **Langue** : FR uniquement (F14 hors MVP).
- **Calcul des prix** : tous les montants en centimes, prix TTC affichés. La TVA par plat (F17) étant hors MVP, le ticket est un **bon de préparation** (pas un justificatif fiscal) : la TVA est calculée par la caisse existante.

---

## 10. Definition of Done (recette)

Un MVP est livré quand, sur un vrai restaurant (ou jeu de données réaliste) :
1. Un iPhone et un Android scannent le QR d'une table → carte affichée avec le bon numéro de table, sans app.
2. Une commande avec options, suppléments, notes et allergènes arrive dans `/kitchen` en < 3 s, avec sonnerie.
3. Les deux tickets (cuisine et bar) s'impriment sur une imprimante 80 mm avec n° de ticket, table et tour.
4. Le passage `Prête` déclenche la bannière + son sur le téléphone client et le numéro apparaît sur `/display`.
5. « Ajouter » depuis le suivi crée le Tour 2 sur le même ticket, visible en cuisine.
6. Un plat passé en « épuisé » disparaît de la carte client et n'est plus commandable.
7. Le gérant importe une photo de carte papier, corrige le brouillon, publie, imprime les QR de 10 tables — sans aide.
8. Aucun parcours ne demande de compte, de téléphone, d'email ni de paiement : le seul identifiant affiché au client est son **numéro de commande généré** (ex. `#042`), comme chez McDo.
9. **Recette F26** : le staff prend une commande complète pour un client sans smartphone depuis `/staff` (table choisie, plats avec options/notes/quantités) → elle apparaît dans `/kitchen` et s'imprime en 80 mm par poste comme les autres commandes, avec son numéro de ticket journalier.

---

## 11. Plan de construction (jalons)

| Jalon | Contenu | Sortie |
|---|---|---|
| M0 | Repo, schéma DB, seed d'un resto fictif (carte kebab/burger ~25 plats) | Environnement local + déploiement de préprod |
| M1 | Carte client (F02, F03, F04, F15, F16) + admin carte (F30) + tables/QR (F01, F32) | Un client peut parcourir la carte d'une table |
| M2 | Commande (F06, F07), **prise de commande par le staff (F26)**, KDS (F22), tickets (F23), statuts (F27), suivi client (F18) | Parcours complet testable (QR + staff) |
| M3 | Alerte prête + écran d'appel (F19), ruptures (F28), paiement caisse mention (F10) | DoD 1–6 vérifiés |
| M4 | Import de carte (F31), **landing publique `bipcarte.fr`** (brief `docs/landing/brief.md`, spec technique `docs/landing/spec-technique.md`), durcissement sécurité/perf, pilote chez 1 restaurateur | DoD 7–8 vérifiés, mise en production pilote |

---

## 12. Questions ouvertes (à trancher avant M4)

1. **F26** — prise de commande par le staff sur téléphone/tablette : **TRANCHÉ le 2026-12-14 — OUI, dans le périmètre CŒUR** (clients illectroniques : le staff prend la commande pour eux ; voir §2 et §6 `/staff`, décision tracée dans `decisions.json`).
2. **Nom du produit et domaine** — TRANCHÉ le 2026-12-14 : **Bipcarte** (slug `/r/bipcarte`, domaines `bipcarte.fr` / `bipcarte.com`). Restent humains : vérification INPI (classes 9, 42, 43) et achat du domaine.
3. **Hébergement** : VPS Linux 1 vCPU / 2 Go (~5 €/mois, Kamal 2 + Docker) — ou instance équivalente.
4. **Photos de carte** : le restaurateur fournit-il ses photos, ou on prévoit une séance photo / banque d'images ?
5. **Alerte prête** : suffisant avec la page ouverte + écran d'appel, ou faut-il un SMS (coût par envoi, donc hors MVP) ?
6. **Pilote** : quel restaurant en premier, sur quelle durée, quels indicateurs (commandes/jour, erreurs, temps gagné) ?

---

## 13. Ce que les agents Paperclip pourront faire (rappel de périmètre)

- **Oui** : construire les M0–M4, écrire les tests, rédiger LA spec technique détaillée, les maquettes, le guide d'installation resto, la checklist de mise en service, la landing page.
- **Non (humain)** : recruter les restaurants pilotes, faire la démo, installer physiquement les QR, signer, encaisser, détenir le Kbis/Stripe et les données légales.
