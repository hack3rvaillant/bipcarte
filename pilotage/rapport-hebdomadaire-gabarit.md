# Rapport hebdomadaire board — pilotes Bipcarte (gabarit)

> Gabarit de référence (COM-136) : **5 lignes maximum**, une par ligne de pilotage.
> À instancier chaque lundi dans `pilotage/rapports/AAAA-MM-JJ.md` et à commenter sur
> l'issue de la routine KPI. Préparé par Nadia, relu/porté au board avec Camille.
> Aucune donnée personnelle client : agrégats par établissement uniquement.
> Le premier lundi du mois, produire aussi le rapport mensuel
> (`pilotage/rapport-mensuel-gabarit.md`, coûts engagés vs plafonds, MRR, conversions).

**Date** : lundi AAAA-MM-JJ · **Période couverte** : du AAAA-MM-JJ au AAAA-MM-JJ ·
**Rédacteur** : Nadia · **Destinataire** : Camille (CEO) / board

| # | Ligne | Indicateur de la semaine | Source |
|---|---|---|---|
| 1 | **Pilotes en service** | X/5 pilotes en service (dont Y payants, Z arrêtés) · statuts, dates d'installation, dates de fin de pilote (J+60) et de passage au payant | `pilotage/kpi-pilotes.csv` |
| 2 | **Clients actifs** | X clients actifs (payants + pilotes en service) · MRR € HT/mois (29 € early adopter / 39 € standard ; cible 31/03/2027 : 50 clients ≈ 1 950 € HT/mois) · conversions pilote → payant de la semaine (critère : ≥ 20 commandes/semaine 2 semaines de suite, NPS ≥ 8, aucun incident bloquant non résolu) | `pilotage/kpi-pilotes.csv` |
| 3 | **Pipeline** | X prospects recensés / Y actifs (hors `pas_cible`) / N score A · X contacts / Y RDV / Z démos / N signés sur la semaine · cumul signés | `prospection/*/pipeline.md` |
| 4 | **Incidents** | X incidents bloquants ouverts (dont N > 24 h) · X incidents résolus dans la semaine · pilotes sous seuil | `kpi-pilotes.csv` + Onboarding & Support |
| 5 | **Décisions nécessaires** | Liste courte des arbitrages attendus du board (approval, tarif, contrat, budget…) ou « aucune » | Camille / board |

**Alertes seuil de conversion** (à remplir si un pilote remplit l'une des 3 conditions :
< 20 commandes/semaine 2 semaines de suite, NPS < 8, incident bloquant non résolu) :
- Aucune / `P-0X <nom>` — condition — chiffres — action proposée.

**Note de lecture** (optionnel, 2 lignes max) : point d'attention de la semaine ou « RAS ».

## Règles de rédaction

- Les 5 lignes du tableau sont **obligatoires** ; ne pas en ajouter d'autres (les détails
  vont dans les issues/tickets liés).
- Chaque chiffre est sourcé (`kpi-pilotes.csv`, `pipeline.md`, Onboarding & Support) ;
  une donnée manquante s'écrit `non fournie`, jamais une estimation inventée.
- Si un pilote est sous le seuil, l'alerter à Camille **le jour même** (commentaire sur
  COM-136 + ligne « Alertes » ci-dessus).
- Enregistrer le rapport dans `pilotage/rapports/AAAA-MM-JJ.md` (date du lundi) et le
  commenter sur l'issue de la routine.
