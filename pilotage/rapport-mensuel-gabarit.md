# Rapport mensuel board — coûts, budget et MRR des pilotes (gabarit)

> Gabarit de référence (COM-136) : à instancier le **premier lundi du mois** dans
> `pilotage/rapports/mensuel-AAAA-MM.md`. Plafonds budgétaires validés par le board le
> 15/12/2026 : **150 €/mois** de coûts récurrents + **200 € ponctuels** (cumul du plan).
> Aucune donnée inventée : une ligne sans justificatif s'écrit `non fourni`.

**Mois** : AAAA-MM · **Rédacteur** : Nadia · **Destinataire** : Camille (CEO) / board

| # | Ligne | Indicateur du mois | Source |
|---|---|---|---|
| 1 | **Coûts récurrents engagés** | X € HT / plafond 150 € par mois (reste Y €) — détail par poste | `pilotage/couts-engages.csv` |
| 2 | **Coûts ponctuels engagés** | X € HT cumulés / plafond 200 € (reste Y €) — détail par poste | `pilotage/couts-engages.csv` |
| 3 | **MRR** | X € HT/mois = Y établissements payants (29 € early adopter 1re année / 39 € standard) · évolution vs mois précédent | `pilotage/kpi-pilotes.csv` |
| 4 | **Conversions pilote → payant** | X conversions dans le mois (critère : ≥ 20 commandes/semaine 2 semaines de suite, NPS ≥ 8, aucun incident bloquant non résolu) · dates de fin de pilote (J+60) et de passage au payant | `pilotage/kpi-pilotes.csv` |
| 5 | **Décisions nécessaires** | Arbitrages attendus du board (budget, tarif, contrat…) ou « aucune » | Camille / board |

**Règles de rédaction** :

- Tout montant est hors taxes et sourcé par une ligne de `pilotage/couts-engages.csv`
  (date, poste, fournisseur, montant, type `recurrent` ou `ponctuel`, justificatif).
- Dépassement de l'un des deux plafonds : le signaler explicitement en ligne 5 et dans
  l'issue du board (une dépense supplémentaire passe par une approval).
- Enregistrer le rapport dans `pilotage/rapports/mensuel-AAAA-MM.md` et le commenter sur
  l'issue de la routine KPI.
