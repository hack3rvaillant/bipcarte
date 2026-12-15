# Pilotage KPI des pilotes — tracker et rapport hebdomadaire

Objectif COM-136 (jalons 1 et 2 de COM-88) : rendre le succès des pilotes mesurable et
pilotable chaque lundi, sans PII client.

| Fichier | Rôle |
|---|---|
| `pilotage/kpi-pilotes.csv` | **Tracker unique** des 5 pilotes (une ligne par restaurant, agrégats hebdomadaires). |
| `pilotage/rapport-hebdomadaire-gabarit.md` | Gabarit du rapport board en **5 lignes**. |
| `pilotage/rapports/AAAA-MM-JJ.md` | Rapports produits chaque lundi (un fichier par revue). |
| Routine Paperclip `Revue KPI pilotes — rapport hebdomadaire board` | Tourne **lundi 9 h (Europe/Paris)**, assignée à Nadia, du 04/01/2027 au 29/03/2027 inclus. |

> Calendrier : le premier lundi 9 h de 2027 est le **04/01/2027** (le 05/01/2027 est un
> mardi). Le premier rapport est donc produit le 04/01/2027, ce qui respecte le critère
> « au plus tard le lundi 05/01/2027 » ; dernier passage le lundi 29/03/2027 (veille du
> 31/03/2027). La routine est à mettre en pause/désactiver après le 29/03/2027.

## Colonnes de `kpi-pilotes.csv`

Une ligne = un restaurant pilote, une semaine (`semaine_reference` = lundi de la semaine
couverte, format `AAAA-MM-JJ`). Le tracker se met à jour chaque lundi **avant** la rédaction
du rapport.

| Colonne | Définition | Source / formule |
|---|---|---|
| `restaurant_id` | Identifiant interne stable (`P-01` à `P-05`). | Attribution à l'installation. |
| `restaurant`, `ville` | Nom de l'établissement et commune (données professionnelles, pas de personne). | Contrat pilote / Onboarding & Support. |
| `statut` | `a_installer` (créneau réservé), `pilote`, `payant`, `arrete`. | Suivi contrat / Camille. |
| `date_installation` | Date de mise en service (J0, format `AAAA-MM-JJ`). | Checklist Onboarding & Support. |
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
| `incidents_bloquants_ouverts` | Nombre d'incidents bloquants **non résolus** à la date de revue. | Onboarding & Support / Théo. |
| `adoption_salle_pct` | Tables ayant reçu au moins 1 commande QR sur 7 jours / tables actives (`tables.active = true`) × 100. | `/admin` (jointure `orders`/`tables`). |
| `nps` | Satisfaction gérant, note 0–10 (question unique « recommanderiez-vous Bipcarte ? »). | Appel/échange Onboarding & Support. |
| `semaines_sous_20` | Nombre de semaines **consécutives** à moins de 20 commandes/semaine (0 si ≥ 20 ou remet à 0 dès retour au-dessus). | Calcul à partir de l'historique. |
| `seuil_alerte` | `oui` si l'une des 3 conditions d'alerte est vraie, sinon `non`. | Voir § Seuils d'alerte. |
| `alerte_camille_envoyee_le` | Date (`AAAA-MM-JJ`) d'envoi de l'alerte à Camille, vide sinon. | Routine du lundi. |
| `source` | Traçabilité courte : `/admin`, `Onboarding & Support`, `gérant`. | Rédacteur. |

**RGPD** : uniquement des agrégats par établissement et la note du gérant (professionnel).
Aucune donnée consommateur (nom, téléphone, avis nominatif) dans le tracker ni les rapports.

## Extraction `/admin` (sans PII)

Le tableau de bord `/admin` est encore un squelette ; en attendant des écrans dédiés,
les agrégats se calculent en lecture seule (console/`rails runner`) sur les tables
`orders`, `order_events`, `order_items`, `order_rounds`, `tables` :

```sql
-- commandes et répartition QR / staff sur 7 jours (remplacer :restaurant_id et :debut)
WITH commandes AS (
  SELECT o.id, o.created_at,
         EXISTS (
           SELECT 1 FROM order_events e
           WHERE e.order_id = o.id AND e.actor = 'staff' AND e.from_status IS NULL
         ) AS prise_staff
  FROM orders o
  WHERE o.restaurant_id = :restaurant_id
    AND o.created_at >= :debut AND o.created_at < :debut + interval '7 days'
)
SELECT count(*) AS commandes_semaine,
       count(*) FILTER (WHERE NOT prise_staff) AS commandes_qr,
       count(*) FILTER (WHERE prise_staff) AS commandes_staff
FROM commandes;

-- panier moyen (euros)
SELECT round(
  (SELECT sum(i.unit_price_cents * i.qty)
     FROM order_items i JOIN order_rounds r ON r.id = i.round_id
     JOIN orders o ON o.id = r.order_id
    WHERE o.restaurant_id = :restaurant_id AND o.created_at >= :debut AND o.created_at < :debut + interval '7 days')
  / 100.0 / NULLIF(count(*), 0), 2) AS panier_moyen_eur
FROM orders o
WHERE o.restaurant_id = :restaurant_id
  AND o.created_at >= :debut AND o.created_at < :debut + interval '7 days';

-- temps de préparation médian (minutes) : création → premier passage 'ready'
SELECT round(percentile_cont(0.5) WITHIN GROUP (
         ORDER BY EXTRACT(EPOCH FROM (p.ready_at - o.created_at)) / 60.0)::numeric, 1) AS median_min
FROM orders o
JOIN LATERAL (
  SELECT min(e.created_at) AS ready_at FROM order_events e
  WHERE e.order_id = o.id AND e.to_status = 'ready'
) p ON true
WHERE o.restaurant_id = :restaurant_id
  AND o.created_at >= :debut AND o.created_at < :debut + interval '7 days'
  AND p.ready_at IS NOT NULL;

-- adoption salle (%)
SELECT round(100.0 * count(DISTINCT o.table_id) FILTER (WHERE o.created_at >= :debut AND o.created_at < :debut + interval '7 days')
             / NULLIF((SELECT count(*) FROM tables t WHERE t.restaurant_id = :restaurant_id AND t.active), 0), 1) AS adoption_pct
FROM orders o JOIN tables t ON t.id = o.table_id
WHERE t.restaurant_id = :restaurant_id;
```

(`:debut` = lundi 00:00 de la semaine couverte, heure de Paris.)

## Seuils d'alerte (déclenchement vers Camille)

Un pilote passe **sous le seuil de conversion** — donc alerte à **Camille** — dès que
l'une de ces conditions est vraie :

1. **Moins de 20 commandes/semaine pendant 2 semaines consécutives**
   (`commandes_semaine < 20` et `semaines_sous_20 >= 2`) ;
2. **NPS < 8** (note gérant sur 10) ;
3. **Incident bloquant non résolu** (`incidents_bloquants_ouverts > 0`).

Procédure d'alerte (dans la routine du lundi) :

- mettre `seuil_alerte = oui` et renseigner `alerte_camille_envoyee_le` ;
- commenter sur **COM-136** (ou COM-88 si COM-136 est clôturé) un message court adressé à
  **Camille** : pilote (`restaurant_id` + nom), condition déclenchée, chiffres de la
  semaine, action proposée (plan de redressement / prolongation pilote / escalade Théo) ;
- ne pas facturer le passage en payant tant que le seuil n'est pas tenu (critère de
  conversion : ≥ 20 commandes/semaine sur 2 semaines consécutives **et** NPS ≥ 8 **et**
  aucun incident bloquant non résolu) ;
- si un incident bloquant est ouvert, noter aussi Théo en copie du commentaire (correctif).

## Routine du lundi 9 h (revue KPI)

Chaque lundi, dans l'ordre :

1. Relire l'état réel : `pilotage/kpi-pilotes.csv`, `/admin` (ou échanges Onboarding &
   Support), `prospection/*/pipeline.md` (rafraîchis via
   `python3 prospection/scripts/maj_pipeline.py --commune <slug>`).
2. Mettre à jour `kpi-pilotes.csv` (statuts, métriques de la semaine, `semaines_sous_20`,
   `seuil_alerte`).
3. Évaluer les 3 seuils d'alerte ; pour chaque pilote concerné, alerter Camille (procédure
   ci-dessus).
4. Rédiger `pilotage/rapports/AAAA-MM-JJ.md` à partir du gabarit (5 lignes).
5. Commenter le rapport sur l'issue de la routine et notifier Camille pour la revue board.
6. Si un pilote n'a pas de ligne ou si une donnée manque : l'indiquer explicitement
   (« donnée non fournie ») plutôt que d'inventer une valeur.
