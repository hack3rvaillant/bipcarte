# Premières tâches Paperclip — ordre de lancement

Source de vérité du périmètre : `MVP_SPEC.md` + `decisions.json`. Chaque tâche = un ticket Paperclip (titre, description, critère d'acceptation). Les lots M0–M4 de la spec restent le plan ; ci-dessous le découpage initial.

---

## T-01 — Nom du produit + domaine

**Première tâche à créer (bloquante pour M0)** : le nom fixe le domaine, le slug `/r/{slug}`, le logo et la landing.

**Brief à donner au CEO / growth** :
- Produit : commande à table par QR code pour fast-foods indépendants — **sans borne, sans app, sans matériel**. Le client scanne, commande, voit son numéro, est alerté quand c'est prêt, paie au comptoir.
- Cible : gérants de kebab / pizza / burger / snack en France (non techniques, sensibles au coût).
- Liberté : nom français, ou anglais simple compris en France. La promesse (zéro file, zéro borne, direct en cuisine, le numéro) doit être lisible ou évoquée.

**Contraintes** :
- Prononçable et écrit sans hésitation au téléphone en français ; ≤ 3 syllabes.
- Disponible en `.fr` (et `.com` si possible) ; pas de collision avec les concurrents du marché : sunday, OKO, ChoiceQR, Malou, MenuDoro, Menuthere, UpMenu, Zenchef, Tabesto, Innovorder.
- Vérifier piste INPI (classes 9, 42, 43) avant de valider — **la vérification finale et l'achat du domaine restent humains**.
- Éviter les mots génériques (« menu », « qr », « table ») seuls : impossibles à défendre.

**Livrable** : 20 candidats → shortlist de 5, chaque finaliste avec 1 ligne de rationale, disponibilité domaine vérifiée, et le mot d'ordre affiché sur l'écran de confirmation (ex. « Commandez, on vous appelle. »).

**Critère d'acceptation** : nom choisi par l'humain, domaine `.fr` acheté, nom posé dans la spec et le slug.

**Quelques pistes de départ (à vérifier — ni trademarks ni domaines testés)** :
- Direction promesse : *SansFile*, *DirectTable*, *Prêt*, *Bip* (la sonnerie « commande prête »)
- Direction court/prononçable : *Tableo*, *Scanneo*, *Comandeo*, *Klak*

---

## M0 — Socle (décision du 14/12/2026 : Ruby on Rails uniquement — pas de Next.js ni React)

### T-02 — Dépôt + squelette applicatif Rails
- Dépôt déjà initialisé ; `.gitignore` : `vendor/bundle`, `.env`, `log/`, `tmp/`, `storage/`, `public/uploads/`.
- **Ruby on Rails 8** (`rails new bipcarte --database=postgresql --css=propshaft --javascript=importmap --skip-javascript-bundling` ou équivalent), Hotwire de série (Turbo + Stimulus), PWA manifest sans build, squelette de routes `/r/:slug/t/:token`, `/kitchen`, `/display`, `/admin/*`. Socle complété par Tailwind CSS v4 via `tailwindcss-rails` (COM-47, décision board du 14/12/2026) : CLI standalone sans Node, toujours aucun `package.json`.
- **Do** : `bin/dev` (ou `bin/rails server`) démarre, une page blanche par route, `bin/rails test` et `bin/rubocop` passent. Aucun `package.json`, aucun `node_modules`, aucun JSX.

### T-03 — Schéma de données + seed
- Implémenter les tables de la spec §7 en migrations ActiveRecord + modèles (Postgres).
- Seed (`db/seeds.rb`) : 1 resto fictif « Kebab du Coin », 10 tables, carte réaliste 25 plats (menus, sandwichs, sides, boissons, desserts) avec options, allergènes, postes cuisine/bar.
- **Do** : `db:migrate` appliqué, seed rejouable, tests de lecture des plats.

### T-04 — Staging (puis prod)
- VPS : `root@187.124.40.70` (Ubuntu 24.04, Docker installé, clé SSH autorisée). **Staging d'abord** : destination Kamal `staging` (`config/deploy.staging.yml`, service `bipcarte-staging`, base `bipcarte_staging`, host `staging.bipcarte.fr` (DNS Hostinger posé le 14/12, A → 187.124.40.70, CAA Let's Encrypt)), HTTP Basic + `noindex`, seed chargée. La prod (`config/deploy.yml`, `bipcarte.fr`) ne part qu'après validation du board du staging.
- **Do** : `https://staging.bipcarte.fr/up` → 200, `/` répond, `/admin` protégé, seed visible.

---

## M1 — Carte (extrait du plan spec)
- T-05 admin carte (F30) — CRUD catégories/plats/options/photos/allergènes/kcal/labels/poste/dispo.
- T-06 carte client (F02, F03, F04, F05, F15, F16) — mobile-first.
- T-07 tables + QR (F01, F32) — planche imprimable A4, re-scan = numéros des commandes en cours.

## M2 — Commande (extrait)
- T-08 panier + envoi (F06) avec confirmation plein écran numéro en grand.
- T-09 KDS `/kitchen` (F22) + tickets par poste (F23) + statuts (F27).
- T-10 suivi client (F18) + tours multiples (F07) + mention paiement comptoir (F10).
- T-15 prise de commande par le staff (F26) — décision board du 14/12/2026 : écran `/staff` protégé par la session du personnel (choix de la table, plats, options, notes, quantités, prix recalculés serveur), envoi via le **même pipeline** que la commande QR (statut `reçue`, n° de ticket journalier, visible dans `/kitchen`, tickets 80 mm par poste, tours F07, statuts F27) ; client illectronique sans page de suivi obligatoire (numéro annoncé, ticket papier, paiement comptoir F10) ; aucun PII. **Dépend de T-08 (COM-22, création de commande) et de T-09 (COM-23, KDS/tickets).**

## M3 — Service (extrait)
- T-11 alerte « prête » + `/display` (F19).
- T-12 ruptures instantanées (F28).

## M4 — Pilotage (extrait)
- T-13 import de carte photo/PDF → brouillon (F31).
- T-14 durcissement sécurité/perf + recette DoD 8 points.

---

## Hors Paperclip (humain)
Recruter le resto pilote, démo, signer, achat domaine + INPI, installation des QR, Kbis si besoin.
