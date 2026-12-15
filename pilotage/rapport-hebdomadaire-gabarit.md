# Rapport hebdomadaire board — pilotes Bipcarte (gabarit)

> Gabarit de référence (COM-136) : **5 lignes maximum**, une par ligne de pilotage.
> À instancier chaque lundi dans `pilotage/rapports/AAAA-MM-JJ.md` et à commenter sur
> l'issue de la routine KPI. Préparé par Nadia, relu/porté au board avec Camille.
> Aucune donnée personnelle client : agrégats par établissement uniquement.

**Date** : lundi AAAA-MM-JJ · **Période couverte** : du AAAA-MM-JJ au AAAA-MM-JJ ·
**Rédacteur** : Nadia · **Destinataire** : Camille (CEO) / board

| # | Ligne | Indicateur de la semaine | Source |
|---|---|---|---|
| 1 | **Pilotes en service** | X/5 pilotes en service (dont Y payants, Z arrêtés) · statuts et dates d'installation | `pilotage/kpi-pilotes.csv` |
| 2 | **Clients actifs** | X clients actifs (payants + pilotes en service) · MRR € HT · conversions pilote → payant de la semaine | `pilotage/kpi-pilotes.csv` |
| 3 | **Pipeline** | X contacts / Y RDV / Z démos / N signés sur la semaine · cumul signés · part des 24 A | `prospection/*/pipeline.md` |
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
