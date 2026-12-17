# Prospection — mini-CRM fichier

Suivi de la prospection **sans CRM externe** : deux CSV par commune + des scripts Python stdlib qui génèrent les tableaux de bord et le rapport hebdomadaire.

## Fichiers

| Fichier | Rôle |
|---|---|
| `saint-medard-en-jalles/...` | Dossier pilote (50 établissements qualifiés, 33160). |
| `bordeaux-bacalan/...` | Dossier Bordeaux Bacalan / Bassins à flot (46 établissements qualifiés, 33300). |
| `bordeaux-ginko/...` | Dossier Bordeaux Ginko / Le Lac (53 établissements qualifiés, 33300). |
| `kit-pilotes-2027/...` | Kit COM-132 : contacts vérifiés des 24 prospects A (`contacts-24A.md`), messages J0 prêts (`messages-24A.md`) et offres pilotes chiffrées (`offres-5-pilotes.md`). |
| `eysines/...` | Dossier Eysines (44 établissements qualifiés, 33320 — extension COM-137). |
| `le-haillan/...` | Dossier Le Haillan (38 établissements qualifiés, 33185 — extension COM-137). |
| `saint-aubin-de-medoc/...` | Dossier Saint-Aubin-de-Médoc (23 établissements qualifiés, 33160 — extension COM-137). |
| `<commune>/restaurants-cibles.csv` | Référentiel des établissements qualifiés (sourcé, non modifié par le script). |
| `<commune>/suivi-prospects.csv` | **Suivi des prospects** : une ligne par établissement (même clé `nom`), statut, étape, interactions, prochaine action, email professionnel public. |
| `<commune>/pipeline.md` | Tableau de bord **généré** par `maj_pipeline.py` (ne pas éditer à la main). |
| `<commune>/kit-approche.md` | Script d'appel, email/WhatsApp, scénario de démo, objections, critères de qualification. |
| `<commune>/emails-collectes.md` | Trace des emails professionnels collectés sur les sites officiels (source URL par adresse). |
| `<commune>/re-scoring-AAAA-MM-JJ.md` | Journal d'un re-scoring A/B/C (`rescorer_prospects.py`). |
| `pipeline-global.md` | Vue consolidée des communes (**générée** par `maj_pipeline.py --global`). |
| `rapports/rapport-hebdo-AAAA-Www.md` | Rapport hebdomadaire **généré** par `cadence_hebdo.py` : tunnel, plan des 25 contacts, relances dues. |
| `bouche-a-oreille.md` | Leviers de bouche-à-oreille proposés au board (proposition soumise à accord écrit). |
| `PROTOCOLE_ENVOI_EMAILS.md` | **Protocole d'envoi des emails** : brouillon Hostinger + carte d'approbation Paperclip, jamais d'envoi direct. |
| `envois/AAAA-MM-JJ-plan-emails.json` | Archive des plans d'emails (le plan du 15/12 documente l'incident, jamais approuvé). |
| `envois/2026-12-28-plan-reprise.json` | Lot de reprise post-go/no-go (COM-31 du 28/12) : 31 A à appeler, 9 `en_pause` exclus, 0 email — `approbation.statut = en_attente`. |
| `lot-reprise-2026-12-28.md` | Version lisible du lot de reprise. |
| `envois/journal-AAAA-MM-JJ.csv` | Journal des envois réels de l'incident (adresses grand public masquées). |
| `envois/incident-2026-12-15-envois-sans-approbation.md` | Constat, mesures et décisions board après l'incident du 15/12. |
| `outbound-gel.json` | Gel outbound (`gele: true`) : bloque planification et envoi tant que le board ne l'a pas levé. |
| `rescoring/AAAA-MM-JJ.csv` | Décisions de re-scoring A/B/C appliquées par `rescorer_prospects.py`. |
| `scripts/crm_schema.py` | **Source unique** des statuts, étapes, canaux, colonnes et domaines grand public. |
| `scripts/gestion_brouillons_mail_hostinger.py` | **Seul chemin d'envoi** : brouillon Hostinger, carte Paperclip `human_only`, envoi après accord humain (`creer` / `notifier` / `envoyer` / `verifier` / `lister`). |
| `scripts/test_gestion_brouillons_mail_hostinger.py` | Tests locaux sans envoi réel (faux serveur HTTP). |
| `scripts/maj_pipeline.py` | Recalcule `pipeline.md` / `pipeline-global.md` et vérifie l'intégrité du suivi. |
| `scripts/test_maj_pipeline.py` | Tests unitaires de `maj_pipeline.py`. |
| `scripts/cadence_hebdo.py` | Sélectionne les 25 contacts de la semaine (gel actif → 0) et écrit le rapport hebdomadaire. |
| `scripts/test_cadence_hebdo.py` | Tests unitaires de `cadence_hebdo.py`. |
| `scripts/collecter_emails_sites.py` | Collecte les emails professionnels publics des sites (filtre adresses grand public et techniques). |
| `scripts/rescorer_prospects.py` | Applique des décisions de re-scoring A/B/C tracées (audit, application, idempotence). |
| `scripts/test_rescorer_prospects.py` | Tests unitaires de `rescorer_prospects.py`. |
| `scripts/test_hygiene_prospection.py` | Vérifie l'absence de script d'envoi direct et d'adresses grand public dans les fichiers. |
| `scripts/enrichir_depuis_osm.py` | Complète téléphone / site / Instagram vides depuis OpenStreetMap (Overpass). |
| `scripts/geler_contacts_incident.py` | Met en pause (`en_pause`) les contacts d'un journal d'envois non approuvé. |
| `scripts/effacer_actions_planifiees.py` | Efface les actions planifiées `a_appeler` pendant un gel. |
| `scripts/generer_lot_reprise.py` | Génère le lot de reprise 28/12 (aucun envoi). |

## Envoi d'emails de prospection — un seul chemin

**Aucun email ne part directement.** Voir `PROTOCOLE_ENVOI_EMAILS.md` : brouillon dans `demo@bipcarte.fr` via l'API
Hostinger Mail, carte `request_confirmation` (`human_only`) dans Paperclip, puis envoi uniquement après accord
humain sur ce brouillon précis, via `scripts/gestion_brouillons_mail_hostinger.py`. Les brouillons sont suivis dans
`prospection/<commune>/brouillons/<id>.json` (statuts : `brouillon` → `en_attente_approbation` → `approuve` →
`envoye`, ou `refuse` / `expire`). Aucun autre script d'envoi (direct ou plan JSON) n'est autorisé.

### Gel et verrou global

- **Gel outbound** : `prospection/outbound-gel.json` (`"gele": true`, incident du 15/12/2026). `cadence_hebdo.py` ne
  planifie plus aucun contact et le rapport hebdo affiche « CADENCE GELÉE » ; `gestion_brouillons_mail_hostinger.py envoyer`
  refuse tout envoi (verrou COM-145 : `outbound-gel.json` levé **et** `autorisation-envoi.json` avec `envoyer: true`,
  décideur et référence de décision board ; refus par défaut).
- **Porte d'approbation** : chaque message exige sa propre carte Paperclip acceptée par un humain + le sha256 du
  contenu inchangé (voir `PROTOCOLE_ENVOI_EMAILS.md`).
- **Décisions board du 15/12/2026** : ne rien renvoyer aux 9 établissements contactés le 15/12 (statut `en_pause`),
  gel maintenu. Reprise conditionnée au go/no-go **COM-31 du 28/12** et à l'approbation du lot
  `envois/2026-12-28-plan-reprise.json`.
- **Incident du 15/12/2026** (9 emails partis sans approbation, lien staging interdit aux prospects) :
  `envois/incident-2026-12-15-envois-sans-approbation.md`.

## Commandes

Toujours depuis la racine du dépôt :

```bash
# Recalcule pipeline.md et contrôle l'intégrité
python3 prospection/scripts/maj_pipeline.py

# Même chose avec une date de référence (utile pour tester les actions en retard)
python3 prospection/scripts/maj_pipeline.py --today 2026-12-14

# Autre commune (dossier sous prospection/)
python3 prospection/scripts/maj_pipeline.py --commune <slug-commune>

# Vue consolidée des communes → prospection/pipeline-global.md
python3 prospection/scripts/maj_pipeline.py --global

# Si de nouveaux établissements sont ajoutés à restaurants-cibles.csv :
# crée les lignes manquantes dans suivi-prospects.csv (statut a_appeler, ou pas_cible si score C)
python3 prospection/scripts/maj_pipeline.py --init

# Rapport hebdomadaire + plan des 25 contacts de la semaine (--apply inscrit la prochaine action dans le suivi)
python3 prospection/scripts/cadence_hebdo.py --today 2026-12-15 --apply

# Emails professionnels publics des sites officiels (filtre les adresses grand public)
python3 prospection/scripts/collecter_emails_sites.py --toutes

# Lot de reprise post-go/no-go (brouillon, aucun envoi)
python3 prospection/scripts/generer_lot_reprise.py --date 2026-12-28

# Re-scoring tracé A/B/C (audit puis application, idempotent)
python3 prospection/scripts/rescorer_prospects.py --decisions prospection/rescoring/2026-12-15.csv --audit
python3 prospection/scripts/rescorer_prospects.py --decisions prospection/rescoring/2026-12-15.csv

# Enrichissement OSM (audit puis application)
python3 prospection/scripts/enrichir_depuis_osm.py --commune bordeaux-ginko --audit

# Tests des scripts de prospection (stdlib, aucun réseau)
python3 -m unittest prospection/scripts/test_maj_pipeline.py prospection/scripts/test_cadence_hebdo.py prospection/scripts/test_rescorer_prospects.py prospection/scripts/test_hygiene_prospection.py prospection/scripts/test_gestion_brouillons_mail_hostinger.py
```

Le script sort en **code 1 sans modifier `pipeline.md`** si un contrôle échoue.

## Colonnes de `suivi-prospects.csv`

`nom, telephone, score_priorite, statut, etape, date_dernier_contact, canal, prochaine_action, date_prochaine_action, levier, objections, notes, source_url, email`

- **`email`** : email **professionnel public** collecté sur le site officiel de l'établissement (`emails-collectes.md`),
  ou vide. Jamais inventé, jamais déduit ; doit rester identique au CSV source. Les adresses grand public (gmail,
  outlook, etc.) sont refusées par le protocole et ne sont pas stockées dans le dépôt.
- **`statut`** (normalisé, obligatoire) : `a_appeler` → `appele` → `rdv` → `demo` → `signe`, plus la séquence outbound
  écrit `contacte_email` → `relance_1` (J+3) → `relance_2` (J+7) → `relance_3` (J+14) → `injoignable`, ainsi que
  `refuse`, `pas_cible`, et `en_pause` (contact gelé après incident, hors tunnel et sans relance).
- **`etape`** : macro-étape du tunnel — `prospection`, `contact`, `rdv`, `demo`, `signe`, `clos`, `hors_cible`.
  Correspondance conseillée : `a_appeler`/`en_pause`→`prospection`, `appele`/`contacte_email`/`relance_1..3`/`injoignable`→`contact`, `rdv`→`rdv`, `demo`→`demo`, `signe`→`signe`, `refuse`→`clos`, `pas_cible`→`hors_cible`.
- **`canal`** : `appel`, `email`, `instagram_dm` ou `visite` (vide tant qu'aucun contact). Les statuts `contacte_email`/`relance_1..3` exigent `email` ou `instagram_dm`.
- **`date_dernier_contact`**, **`date_prochaine_action`** : format `AAAA-MM-JJ` (ou vide).
- **`levier`** : ce qui a été dit / ce qui a accroché le gérant.
- **`objections`** : objections entendues et réponse / état.
- **`notes`** : contexte libre ; **obligatoire si le téléphone diffère du CSV source**.
- **`source_url`** : origine de la donnée de contact (reprise de `restaurants-cibles.csv`).

## Mettre à jour le suivi

1. Ouvrir `prospection/<commune>/suivi-prospects.csv` et éditer la ligne du prospect :
   - changer `statut` (et `etape`),
   - renseigner `date_dernier_contact`, `canal`, `levier`, `objections`,
   - fixer `prochaine_action` + `date_prochaine_action` (AAAA-MM-JJ).
2. Relancer `python3 prospection/scripts/maj_pipeline.py --commune <commune>` puis `--global`.
3. Si le script signale une erreur : corriger la ligne indiquée (noms, statut, dates, téléphone modifié sans note, email) puis relancer.
4. Commiter `suivi-prospects.csv` + `pipeline.md` ensemble dans la PR de suivi ; ou demander à Léon de le faire.

## Contrôles d'intégrité effectués

- chaque `nom` de `restaurants-cibles.csv` a exactement une ligne dans `suivi-prospects.csv` (aucune ligne perdue, aucun doublon, aucune orpheline) ;
- `statut` ∈ liste normalisée, `etape` ∈ liste, `canal` vide ou ∈ liste ;
- statuts de la séquence écrite (`contacte_email`, `relance_1`..`relance_3`) : `canal` obligatoirement `email` ou `instagram_dm` et `date_dernier_contact` renseignée ;
- `date_prochaine_action` jamais antérieure à `date_dernier_contact` ;
- `score_priorite` identique au CSV source ;
- `telephone` identique au CSV source, **sauf** si `notes` est renseignée (toute correction de numéro doit être tracée) ;
- `email` non vide identique au CSV source ;
- dates au format `AAAA-MM-JJ`.

## Outbound écrit (protocole Hostinger + approbation Paperclip)

Le kit outbound 1-à-1 (e-mail J0, relances J+3/J+7/J+14, variante DM Instagram, script téléphone board) est dans `saint-medard-en-jalles/kit-approche.md`. **Aucun envoi direct** : chaque message suit `PROTOCOLE_ENVOI_EMAILS.md` (brouillon Hostinger Mail dans `demo@bipcarte.fr` + carte d'approbation Paperclip humaine par message) et le verrou global COM-145 (`outbound-gel.json` levé + `autorisation-envoi.json` requis, refus par défaut). Chaque envoi met à jour le statut correspondant (`contacte_email`, puis `relance_1`, `relance_2`, `relance_3`, ou `injoignable`/`refuse`) avec `canal` = `email` ou `instagram_dm`, `date_dernier_contact` et `date_prochaine_action` ; `pipeline.md` affiche alors une section « Outbound écrit en cours ». Envoi uniquement après COM-113 (boîte/DNS/SMTP), COM-108 (URL démo vérifiée), COM-110 (landing/formulaire), verrou COM-145 levé et autorisation écrite du board. `staging.bipcarte.fr` est un environnement de test interne : jamais communiqué à un prospect.

## RGPD — emails et données de prospection

- **Finalité** : prospection commerciale B2B 1-à-1 d'établissements (restaurants indépendants), uniquement via leurs
  coordonnées professionnelles publiques ; aucun emailing de masse, aucune donnée de consommateur.
- **Volume** : 15 adresses professionnelles publiques sur 254 établissements (colonne `email` des 6 communes), chacune
  avec sa `source_url` dans `emails-collectes.md` ; les adresses grand public rencontrées sur les sites sont refusées
  et ne sont pas conservées (elles ont été retirées des CSV, journaux et plans du dépôt).
- **Durée de conservation** : 12 mois après le dernier contact, ou suppression immédiate sur demande de
  désinscription (« STOP » → statut `refuse`) ou d'effacement ; la trace de l'anonymisation est conservée.
- Ne jamais saisir de données de consommateurs (avis nominatifs, coordonnées clients) ni de données personnelles
  hors cadre professionnel. Toute donnée sensible garde sa `source_url` et sa date de vérification ; une donnée non
  vérifiée s'écrit `non vérifié`, jamais inventée.
