# Prospection — mini-CRM fichier

Suivi de la prospection **sans CRM externe** : deux CSV + un script Python stdlib qui génère un tableau de bord lisible.

## Fichiers

| Fichier | Rôle |
|---|---|
| `saint-medard-en-jalles/...` | Dossier pilote (50 établissements qualifiés, 33160). |
| `bordeaux-bacalan/...` | Dossier Bordeaux Bacalan / Bassins à flot (46 établissements qualifiés, 33300). |
| `bordeaux-ginko/...` | Dossier Bordeaux Ginko / Le Lac (53 établissements qualifiés, 33300). |
| `kit-pilotes-2027/...` | Kit COM-132 : contacts vérifiés des 24 prospects A (`contacts-24A.md`), messages J0 prêts (`messages-24A.md`) et offres pilotes chiffrées (`offres-5-pilotes.md`). |
| `saint-medard-en-jalles/restaurants-cibles.csv` | Référentiel des 50 établissements qualifiés (sourcé, non modifié par le script). |
| `saint-medard-en-jalles/suivi-prospects.csv` | **Suivi des prospects** : une ligne par établissement (même clé `nom`), statut, étape, interactions, prochaine action. |
| `saint-medard-en-jalles/pipeline.md` | Tableau de bord **généré** (ne pas éditer à la main) : compteurs, conversions, actions du jour/en retard, top 10 à appeler, journal. |
| `saint-medard-en-jalles/kit-approche.md` | Script d'appel, email/WhatsApp, scénario de démo staging, objections, critères de qualification. |
| `PROTOCOLE_ENVOI_EMAILS.md` | **Protocole d'envoi des emails** : brouillon Hostinger + carte d'approbation Paperclip, jamais d'envoi direct. |
| `scripts/gestion_brouillons_mail_hostinger.py` | Crée le brouillon Hostinger, notifie Paperclip, envoie seulement après approbation humaine (`creer` / `notifier` / `envoyer` / `verifier` / `lister`). |
| `scripts/test_gestion_brouillons_mail_hostinger.py` | Tests locaux sans envoi réel (faux serveur HTTP). |
| `scripts/maj_pipeline.py` | Recalcule `pipeline.md` et vérifie l'intégrité du suivi. |

## Envoi d'emails de prospection

Aucun email ne part directement. Voir `PROTOCOLE_ENVOI_EMAILS.md` : brouillon dans `demo@bipcarte.fr` via l'API
Hostinger Mail, carte `request_confirmation` (human_only) dans Paperclip, puis envoi uniquement après accord
humain sur ce brouillon précis. Les brouillons sont suivis dans `prospection/<commune>/brouillons/<id>.json`
(statuts : `brouillon` → `en_attente_approbation` → `approuve` → `envoye`, ou `refuse` / `expire`).

## Commandes

Toujours depuis la racine du dépôt :

```bash
# Recalcule pipeline.md et contrôle l'intégrité
python3 prospection/scripts/maj_pipeline.py

# Même chose avec une date de référence (utile pour tester les actions en retard)
python3 prospection/scripts/maj_pipeline.py --today 2026-12-14

# Autre commune (dossier sous prospection/)
python3 prospection/scripts/maj_pipeline.py --commune <slug-commune>

# Si de nouveaux établissements sont ajoutés à restaurants-cibles.csv :
# crée les lignes manquantes dans suivi-prospects.csv (statut a_appeler, ou pas_cible si score C)
python3 prospection/scripts/maj_pipeline.py --init
```

Le script sort en **code 1 sans modifier `pipeline.md`** si un contrôle échoue.

## Colonnes de `suivi-prospects.csv`

`nom, telephone, score_priorite, statut, etape, date_dernier_contact, canal, prochaine_action, date_prochaine_action, levier, objections, notes, source_url`

- **`statut`** (normalisé, obligatoire) : `a_appeler` → `appele` → `rdv` → `demo` → `signe`, plus la séquence outbound écrit `contacte_email` → `relance_1` (J+3) → `relance_2` (J+7) → `relance_3` (J+14) → `injoignable`, ainsi que `refuse`, `pas_cible`.
- **`etape`** : macro-étape du tunnel — `prospection`, `contact`, `rdv`, `demo`, `signe`, `clos`, `hors_cible`.
  Correspondance conseillée : `a_appeler`→`prospection`, `appele`/`contacte_email`/`relance_1..3`/`injoignable`→`contact`, `rdv`→`rdv`, `demo`→`demo`, `signe`→`signe`, `refuse`→`clos`, `pas_cible`→`hors_cible`.
- **`canal`** : `appel`, `email`, `instagram_dm` ou `visite` (vide tant qu'aucun contact). Les statuts `contacte_email`/`relance_1..3` exigent `email` ou `instagram_dm`.
- **`date_dernier_contact`**, **`date_prochaine_action`** : format `AAAA-MM-JJ` (ou vide).
- **`levier`** : ce qui a été dit / ce qui a accroché le gérant.
- **`objections`** : objections entendues et réponse / état.
- **`notes`** : contexte libre ; **obligatoire si le téléphone diffère du CSV source**.
- **`source_url`** : origine de la donnée de contact (reprise de `restaurants-cibles.csv`).

## Mettre à jour le suivi

1. Ouvrir `prospection/saint-medard-en-jalles/suivi-prospects.csv` et éditer la ligne du prospect :
   - changer `statut` (et `etape`),
   - renseigner `date_dernier_contact`, `canal`, `levier`, `objections`,
   - fixer `prochaine_action` + `date_prochaine_action` (AAAA-MM-JJ).
2. Relancer `python3 prospection/scripts/maj_pipeline.py`.
3. Si le script signale une erreur : corriger la ligne indiquée (noms, statut, dates, téléphone modifié sans note) puis relancer.
4. Commiter `suivi-prospects.csv` + `pipeline.md` ensemble dans la PR de suivi ; ou demander à Léon de le faire.

## Contrôles d'intégrité effectués

- chaque `nom` de `restaurants-cibles.csv` a exactement une ligne dans `suivi-prospects.csv` (aucune ligne perdue, aucun doublon, aucune orpheline) ;
- `statut` ∈ liste normalisée, `etape` ∈ liste, `canal` vide ou ∈ liste ;
- statuts de la séquence écrite (`contacte_email`, `relance_1`..`relance_3`) : `canal` obligatoirement `email` ou `instagram_dm` et `date_dernier_contact` renseignée ;
- `date_prochaine_action` jamais antérieure à `date_dernier_contact` ;
- `score_priorite` identique au CSV source ;
- `telephone` identique au CSV source, **sauf** si `notes` est renseignée (toute correction de numéro doit être tracée) ;
- dates au format `AAAA-MM-JJ`.

## Outbound écrit (protocole Hostinger + approbation Paperclip)

Le kit outbound 1-à-1 (e-mail J0, relances J+3/J+7/J+14, variante DM Instagram, script téléphone board) est dans `saint-medard-en-jalles/kit-approche.md`. **Aucun envoi direct** : chaque message suit `PROTOCOLE_ENVOI_EMAILS.md` (brouillon Hostinger Mail dans `demo@bipcarte.fr` + carte d'approbation Paperclip humaine par message) et le verrou global COM-145 (`outbound-gel.json` gelé + `autorisation-envoi.json` requis, refus par défaut). Chaque envoi met à jour le statut correspondant (`contacte_email`, puis `relance_1`, `relance_2`, `relance_3`, ou `injoignable`/`refuse`) avec `canal` = `email` ou `instagram_dm`, `date_dernier_contact` et `date_prochaine_action` ; `pipeline.md` affiche alors une section « Outbound écrit en cours ». Envoi uniquement après COM-113 (boîte/DNS/SMTP), COM-108 (URL démo vérifiée), COM-110 (landing/formulaire), verrou COM-145 levé et autorisation écrite du board.

## RGPD

Données professionnelles uniquement (établissement, téléphone pro, site/réseaux du restaurant). Ne jamais saisir de données de consommateurs (avis nominatifs, coordonnées clients) ni de données personnelles hors cadre professionnel. Toute donnée sensible garde sa `source_url` et sa date de vérification ; une donnée non vérifiée s'écrit `non vérifié`, jamais inventée.
