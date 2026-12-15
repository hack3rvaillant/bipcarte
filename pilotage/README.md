# Pilotage KPI des pilotes — tracker et rapport hebdomadaire

Objectif COM-136 (jalons 1 et 2 de COM-88) : rendre le succès des pilotes mesurable et
pilotable chaque lundi, sans PII client.

| Fichier | Rôle |
|---|---|
| `pilotage/kpi-pilotes.csv` | **Tracker unique** des 5 pilotes (une ligne par restaurant, agrégats hebdomadaires). |
| `pilotage/couts-engages.csv` | Journal des coûts engagés (date, poste, fournisseur, montant HT, `recurrent`/`ponctuel`, justificatif). |
| `pilotage/rapport-hebdomadaire-gabarit.md` | Gabarit du rapport board hebdomadaire en **5 lignes**. |
| `pilotage/rapport-mensuel-gabarit.md` | Gabarit du rapport mensuel (coûts engagés vs plafonds, MRR, conversions). |
| `pilotage/rapports/AAAA-MM-JJ.md` | Rapports hebdomadaires produits chaque lundi (un fichier par revue). |
| `pilotage/rapports/mensuel-AAAA-MM.md` | Rapports mensuels produits le premier lundi du mois. |
| `pilotage/scripts/extraction_kpi.rb` | Extraction `/admin` sans PII (commandes, part QR, panier moyen, temps médian, adoption salle). |
| `pilotage/scripts/verifier_kpi_pilotes.rb` | Contrôle de cohérence du tracker CSV (en-têtes, ids, enums, dates, colonnes). |
| Routine Paperclip `Revue KPI pilotes — rapport hebdomadaire board` | Tourne **lundi 9 h (Europe/Paris)**, assignée à Nadia. |

> Calendrier : le premier lundi 9 h de 2027 est le **04/01/2027** (le 05/01/2027 est un
> mardi). Le premier rapport est donc produit le 04/01/2027, ce qui respecte le critère
> « au plus tard le lundi 05/01/2027 » ; dernier passage le lundi 29/03/2027 (veille du
> 31/03/2027).
>
> La routine étant un cron `0 9 * * 1` actif dès sa création, ses passages réels démarrent
> le **21/12/2026** : les lundis 21/12 et 28/12/2026 produisent des rapports
> pré-lancement (0 pilote en service) — c'est assumé. La mise en pause après le
> **29/03/2027** est portée par la tâche [COM-142](/COM/issues/COM-142) assignée à Nadia
> (créée le 15/12/2026, statut `todo`) : à son échéance, basculer la routine en `paused`
> et vérifier qu'aucune exécution ne reste planifiée.

## Colonnes de `kpi-pilotes.csv`

Le tracker contient **5 lignes fixes** (`P-01` à `P-05`, une par restaurant pilote),
réécrites chaque lundi. L'historique est porté par `semaines_sous_20`, `date_maj` et les
snapshots datés `pilotage/rapports/AAAA-MM-JJ.md` (pas par des lignes archivées).

Convention d'écriture : **une cellule vide signifie « donnée non disponible / non
fournie »** ; on n'y met jamais de valeur inventée ni de texte libre. `restaurant_id` et
`statut` sont toujours remplis. Format des dates : `AAAA-MM-JJ`. Nombres décimaux avec
point (`12.5`). `semaine_reference` = lundi de la semaine couverte. Le tracker se met à
jour chaque lundi **avant** la rédaction du rapport.

| Colonne | Définition | Source / formule |
|---|---|---|
| `restaurant_id` | Identifiant interne stable (`P-01` à `P-05`). | Attribution à l'installation. |
| `restaurant`, `ville` | Nom de l'établissement et commune (données professionnelles, pas de personne). | Contrat pilote / Onboarding & Support. |
| `statut` | `a_installer` (créneau réservé), `pilote`, `payant`, `arrete`. | Suivi contrat / Camille. |
| `date_installation` | Date de mise en service (J0, format `AAAA-MM-JJ`). | Checklist Onboarding & Support. |
| `date_fin_pilote` | Fin prévue du pilote = `date_installation` + 60 jours (J+60). | Calcul (ou contrat pilote). |
| `date_passage_payant` | Date de passage au statut `payant` (1re facturation). | Suivi contrat / Camille. |
| `date_maj` | Date de dernière mise à jour de la ligne. | Rédacteur du lundi. |
| `semaine_reference` | Lundi de la semaine mesurée (`AAAA-MM-JJ`). | Rédacteur du lundi. |
| `commandes_semaine` | Nombre total de commandes sur 7 jours (tous canaux). | `/admin` (table `orders`, `created_at` sur 7 jours). |
| `commandes_jour_moyen` | `commandes_semaine` / nombre de jours d'ouverture (ou / 7 si non connu). | Calcul. |
| `commandes_qr` | Commandes passées par le client via QR (acteur `client`). | `/admin` : `orders` sans `order_events` `actor='staff'` à la création. |
| `commandes_staff` | Commandes saisies par le personnel sur `/staff` (acteur `staff`). | `/admin` : `order_events` `actor='staff' AND from_status IS NULL`. |
| `part_qr_pct`, `part_staff_pct` | Répartition en % (`commandes_qr` ou `commandes_staff` / `commandes_semaine` × 100). | Calcul (arrondi 1 décimale). |
| `panier_moyen_eur` | Somme des lignes (`order_items.unit_price_cents * qty`) / nombre de commandes, en euros. | `/admin`. |
| `temps_preparation_median_min` | Médiane du délai `orders.created_at` → premier `order_events` `to_status='ready'`, en minutes. | `/admin`. |
| `incidents_total_semaine` | Nombre d'incidents signalés dans la semaine (bug, ticket perdu, panne imprimante…). | Onboarding & Support + canal pilote. |
| `incidents_bloquants_ouverts` | Nombre d'incidents bloquants **non résolus** à la date de revue (définition ci-dessous). | Onboarding & Support / Théo. |
| `adoption_salle_pct` | Tables actives ayant reçu au moins 1 commande QR sur 7 jours / tables actives (`tables.active = true`) × 100. | `/admin` (jointure `orders`/`tables`). |
| `nps` | Satisfaction gérant, note 0–10 (question unique « recommanderiez-vous Bipcarte ? »). | Appel/échange Onboarding & Support. |
| `semaines_sous_20` | Nombre de semaines **consécutives** à moins de 20 commandes/semaine (0 si ≥ 20 ou remet à 0 dès retour au-dessus). | Calcul à partir de l'historique. |
| `seuil_alerte` | `oui` si l'une des 3 conditions d'alerte est vraie, sinon `non` (vide tant que `statut = a_installer`). | Voir § Seuils d'alerte. |
| `alerte_camille_envoyee_le` | Date (`AAAA-MM-JJ`) d'envoi de l'alerte à Camille, vide sinon. | Routine du lundi. |
| `critere_conversion` | `oui` si le pilote remplit les 3 critères de conversion vers le payant (≥ 20 commandes/semaine 2 semaines de suite **et** NPS ≥ 8 **et** aucun incident bloquant non résolu), sinon `non` (vide tant que `a_installer`). | Calcul / revue du lundi. |
| `tarif` | `early_adopter_29` (29 € HT/mois la 1re année, pilotes/early adopters) ou `standard_39` (39 € HT/mois) ; vide pour un pilote non payant. | Grille tarifaire validée le 15/12/2026. |
| `mrr_eur_ht_mois` | MRR de l'établissement : 0 pour un pilote, 29 ou 39 une fois `payant` (selon `tarif`). | Calcul. |
| `source` | Traçabilité courte : `/admin`, `Onboarding & Support`, `gérant`. | Rédacteur. |

**RGPD** : uniquement des agrégats par établissement et la note du gérant (professionnel).
Aucune donnée consommateur (nom, téléphone, avis nominatif) dans le tracker ni les rapports.

## Extraction `/admin` (sans PII)

Le tableau de bord `/admin` est encore un squelette ; en attendant des écrans dédiés, les
agrégats se calculent en lecture seule sur les tables `orders`, `order_events`,
`order_items`, `order_rounds`, `tables`.

### Commande complète exécutable

```bash
# Semaine du lundi 28/12/2026 (00:00 heure de Paris), restaurant d'id 1
bin/rails runner pilotage/scripts/extraction_kpi.rb 1 2026-12-28
```

Le script affiche un JSON : `commandes_semaine`, `commandes_qr`, `commandes_staff`,
`panier_moyen_eur`, `temps_preparation_median_min`, `adoption_salle_pct`. Il utilise les
mêmes requêtes que ci-dessous, sans PII.

### Requêtes SQL (exécutables telles quelles)

Chaque requête porte un CTE `params` : remplacer `1` par l'id du restaurant et la date par
le **lundi 00:00 heure de Paris** de la semaine couverte. `debut` est typé `TIMESTAMPTZ`
(pas de `unknown + interval`, qui échoue sous PostgreSQL : `interval field value out of
range`). Les requêtes sont aussi exécutables dans `psql` ou `bin/rails runner`.

```sql
-- 1) commandes et répartition QR / staff sur 7 jours
WITH params AS (
  SELECT 1::bigint AS restaurant_id,
         TIMESTAMPTZ '2026-12-28 00:00:00+01' AS debut
), commandes AS (
  SELECT o.id, o.created_at,
         EXISTS (
           SELECT 1 FROM order_events e
           WHERE e.order_id = o.id AND e.actor = 'staff' AND e.from_status IS NULL
         ) AS prise_staff
  FROM orders o, params p
  WHERE o.restaurant_id = p.restaurant_id
    AND o.created_at >= p.debut AND o.created_at < p.debut + interval '7 days'
)
SELECT count(*) AS commandes_semaine,
       count(*) FILTER (WHERE NOT prise_staff) AS commandes_qr,
       count(*) FILTER (WHERE prise_staff) AS commandes_staff
FROM commandes;

-- 2) panier moyen (euros)
WITH params AS (
  SELECT 1::bigint AS restaurant_id,
         TIMESTAMPTZ '2026-12-28 00:00:00+01' AS debut
)
SELECT round(
  (SELECT sum(i.unit_price_cents * i.qty)
     FROM order_items i JOIN order_rounds r ON r.id = i.round_id
     JOIN orders o ON o.id = r.order_id, params p
    WHERE o.restaurant_id = p.restaurant_id
      AND o.created_at >= p.debut AND o.created_at < p.debut + interval '7 days')
  / 100.0 / NULLIF(count(*), 0), 2) AS panier_moyen_eur
FROM orders o, params p
WHERE o.restaurant_id = p.restaurant_id
  AND o.created_at >= p.debut AND o.created_at < p.debut + interval '7 days';

-- 3) temps de préparation médian (minutes) : création → premier passage 'ready'
WITH params AS (
  SELECT 1::bigint AS restaurant_id,
         TIMESTAMPTZ '2026-12-28 00:00:00+01' AS debut
)
SELECT round(percentile_cont(0.5) WITHIN GROUP (
         ORDER BY EXTRACT(EPOCH FROM (p.ready_at - o.created_at)) / 60.0)::numeric, 1) AS median_min
FROM orders o, params prm
JOIN LATERAL (
  SELECT min(e.created_at) AS ready_at FROM order_events e
  WHERE e.order_id = o.id AND e.to_status = 'ready'
) p ON true
WHERE o.restaurant_id = prm.restaurant_id
  AND o.created_at >= prm.debut AND o.created_at < prm.debut + interval '7 days'
  AND p.ready_at IS NOT NULL;

-- 4) adoption salle (% des tables actives ayant reçu ≥ 1 commande dans la fenêtre)
WITH params AS (
  SELECT 1::bigint AS restaurant_id,
         TIMESTAMPTZ '2026-12-28 00:00:00+01' AS debut
)
SELECT round(100.0 * count(DISTINCT o.table_id) FILTER (
               WHERE o.created_at >= p.debut AND o.created_at < p.debut + interval '7 days')
             / NULLIF((SELECT count(*) FROM tables t, params p2
                        WHERE t.restaurant_id = p2.restaurant_id AND t.active), 0), 1) AS adoption_pct
FROM orders o
JOIN tables t ON t.id = o.table_id
CROSS JOIN params p
WHERE t.restaurant_id = p.restaurant_id AND t.active;
```

## Seuils d'alerte et critère de conversion

### Définition d'un « incident bloquant »

Est bloquant tout incident qui empêche un restaurant de prendre ou servir des commandes
via Bipcarte, ou qui compromet les données : service de commande interrompu **plus de
30 minutes** pendant un service, commande perdue ou non transmise en cuisine, défaut
d'impression bloquant toute la prise de commande, fuite ou accès non autorisé aux données,
perte de données. Un incident non bloquant (gêne d'affichage, lenteur ponctuelle sans
perte de commande) est compté dans `incidents_total_semaine` mais pas dans
`incidents_bloquants_ouverts`. En cas de doute, qualifier avec Théo et l'inscrire en note
de la ligne.

### Conditions d'alerte vers Camille

Un pilote passe **sous le seuil de conversion** — donc alerte à **Camille** — dès que
l'une de ces conditions est vraie :

1. **Moins de 20 commandes/semaine pendant 2 semaines consécutives**
   (`commandes_semaine < 20` et `semaines_sous_20 >= 2`) ;
2. **NPS < 8** (note gérant sur 10) ;
3. **Incident bloquant non résolu** (`incidents_bloquants_ouverts > 0`).

### Critère de conversion pilote → payant (grille validée le 15/12/2026)

Un pilote est éligible au passage en `payant` (`critere_conversion = oui`) lorsque les
**trois** conditions sont réunies : ≥ 20 commandes/semaine pendant 2 semaines
consécutives, NPS ≥ 8, aucun incident bloquant non résolu. Renseigner alors
`date_passage_payant`, `tarif` et `mrr_eur_ht_mois`.

### Tarification et MRR (validés par le board le 15/12/2026)

- Pilote : 0 € pendant 60 jours (`date_fin_pilote` = `date_installation` + 60 jours).
- Établissement payant : **39 € HT/mois** (`standard_39`).
- Early adopters : **29 € HT/mois la 1re année** (`early_adopter_29`).
- Cible au 31/03/2027 : 50 clients ≈ **1 950 € HT/mois** de MRR.
- Budget : **150 €/mois** de coûts récurrents + **200 € ponctuels**, suivis dans
  `pilotage/couts-engages.csv` et le rapport mensuel (`pilotage/rapport-mensuel-gabarit.md`).

### Procédure d'alerte (routine du lundi)

- mettre `seuil_alerte = oui` et renseigner `alerte_camille_envoyee_le` ;
- commenter sur [COM-136](/COM/issues/COM-136) (ou [COM-88](/COM/issues/COM-88) si
  COM-136 est clôturé) un message court adressé à **Camille**
  ([agent://camille](agent://57cb2e03-6d50-4dd5-95eb-5d78adac11dd)) : pilote
  (`restaurant_id` + nom), condition déclenchée, chiffres de la semaine, action proposée
  (plan de redressement / prolongation pilote / escalade Théo), et lien vers le fichier
  de rapport `pilotage/rapports/AAAA-MM-JJ.md` ;
- si un incident bloquant est ouvert, noter aussi **Théo**
  ([agent://theo](agent://b1bfd5a9-22c6-4d2b-a7e2-8eef3a7d4ee9)) en copie (correctif) ;
- **recommandation à valider par Camille/board avant application** : ne pas facturer le
  passage en payant tant que le critère de conversion (`critere_conversion = oui`) n'est
  pas atteint. Cette proposition n'est pas une règle de facturation en vigueur — la grille
  approuvée (pilote 0 €/60 jours, 39 €/29 €) reste la référence.

## Routine du lundi 9 h (revue KPI)

Chaque lundi, dans l'ordre :

1. Relire l'état réel : `pilotage/kpi-pilotes.csv`, `/admin` (ou échanges Onboarding &
   Support), `prospection/*/pipeline.md` (rafraîchis via
   `python3 prospection/scripts/maj_pipeline.py --commune <slug>`).
2. Mettre à jour `kpi-pilotes.csv` (statuts, dates, métriques de la semaine,
   `semaines_sous_20`, `seuil_alerte`, `critere_conversion`, `tarif`,
   `mrr_eur_ht_mois`) et vérifier sa cohérence avec
   `ruby pilotage/scripts/verifier_kpi_pilotes.rb`.
3. Évaluer les 3 seuils d'alerte ; pour chaque pilote concerné, alerter Camille (procédure
   ci-dessus).
4. Rédiger `pilotage/rapports/AAAA-MM-JJ.md` à partir du gabarit (5 lignes).
5. **Premier lundi du mois** : produire aussi `pilotage/rapports/mensuel-AAAA-MM.md`
   (coûts engagés vs plafonds 150 €/mois + 200 € ponctuels, MRR, conversions) à partir de
   `pilotage/couts-engages.csv` et `pilotage/rapport-mensuel-gabarit.md`.
6. Commenter le rapport sur l'issue de la routine et notifier Camille
   ([agent://camille](agent://57cb2e03-6d50-4dd5-95eb-5d78adac11dd)) pour la revue board,
   avec le lien vers le fichier de rapport.
7. Si un pilote n'a pas de ligne ou si une donnée manque : l'indiquer explicitement
   (« donnée non fournie ») plutôt que d'inventer une valeur.
