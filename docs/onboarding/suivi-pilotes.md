# Suivi des pilotes — contact, installation, KPI

> Manon (Onboarding & Support). Une ligne par pilote dans
> [`suivi-pilotes.csv`](./suivi-pilotes.csv), un **journal des contacts** dans
> [`journal-contacts.csv`](./journal-contacts.csv). Les KPI détaillés de semaine sont
> tenus par Nadia dans `pilotage/kpi-pilotes.csv` (COM-136) : on lui **transmet** les
> chiffres, on ne duplique pas son tracker ici.
>
> Règle : **chaque contact** (appel, SMS, email, visite) est noté le jour même dans le
> journal avec la prochaine étape et sa date.

## 1. Fichiers

| Fichier | Contenu | Qui met à jour |
|---|---|---|
| `suivi-pilotes.csv` | Fiche pilote : identité, contacts, statut, dates clés (contact, carte, planification, J0), KPI de départ, risque, conversion. | Manon |
| `journal-contacts.csv` | Un enregistrement par échange (date, pilote, canal, objet, décision, prochaine étape, échéance). | Manon |
| `checklist-j0.md` | Version papier/scan de la checklist signée sur place (à archiver par pilote). | Manon |
| `pilotage/kpi-pilotes.csv` | Tracker KPI hebdomadaire (COM-136, Nadia). | Nadia, sur transmission de Manon |

## 2. Fiche pilote — colonnes de `suivi-pilotes.csv`

| Colonne | Contenu |
|---|---|
| `id` | `P-01` à `P-05` (aligné sur le tracker de Nadia). |
| `restaurant`, `ville`, `slug` | Nom, commune, slug `/r/<slug>`. |
| `gerant`, `telephone`, `email` | Contact professionnel du gérant (pas de données clients). |
| `canal_support` | Canal pilote convenu (téléphone/messagerie/email) et heures de service. |
| `statut` | `a_qualifier` (par défaut tant que Léon n'a pas confirmé la signature), `signe`, `planifie`, `installe` (en service), `en_suivi`, `payant`, `redressement`, `arrete`. |
| `date_signature`, `date_contact_24h`, `date_planification`, `date_j0` | Dates clés ; **date_contact_24h** = contact effectué dans les 24 h de la signature. |
| `carte_recue`, `photos_recues` | `oui/non` + date. |
| `checklist_j0` | `complete` / `reserve` (préciser) / vide. |
| `kpi_depart_commandes_jour`, `kpi_depart_panier_eur`, `kpi_depart_methode` | Point zéro relevé au J0. |
| `suivi_j1`, `suivi_j7`, `suivi_j14`, `suivi_j30` | Date du dernier point fait (`oui/non` + date). |
| `derniere_maj`, `prochaine_action`, `echeance` | Pilotage courant. |
| `risque` / `note` | `faible/moyen/eleve` + remarque courte. |

## 3. Journal des contacts — colonnes de `journal-contacts.csv`

`date_heure, pilote_id, restaurant, canal, interlocuteur, objet, resume, decision_action, prochaine_etape, echeance, tension_ok`

`tension_ok` = `oui` / `non` (le gérant est-il satisfait de l'échange) + un mot éventuel
dans `resume`. Pas de donnée personnelle client.

## 4. Routine de suivi

| Fréquence | Action |
|---|---|
| **Dès signature** (Léon / COM-132) | Contacter sous 24 h (message type 1), noter le contact, demander carte/photos/tables/imprimante. |
| **À la planification** | Proposer 3 créneaux, confirmer 24 h avant ; installation : **3 la semaine du 04/01**, **2 celle du 11/01**. |
| **J0** | Dérouler `checklist-j0.md` 8 points, relever les KPI de départ, laisser la feuille récap. |
| **J+1** | Appel de 5 min, message type 6 ; collecter commandes/jour, incidents, NPS 0–10, verbatims. |
| **J+7 / J+14 / J+30** | Points KPI complets (commandes/jour, part QR vs `/staff`, panier moyen, temps de préparation médian, incidents, adoption salle, NPS, verbatims). |
| **Chaque lundi** | Envoyer à Nadia (COM-136) les chiffres de la semaine par pilote pour `pilotage/kpi-pilotes.csv` ; alerter Camille si un pilote est sous seuil. |
| **En continu** | Support (voir `base-reponses-support.md`), chaque contact noté dans le journal. |

## 5. Critère de conversion en client payant

Signaler à **Camille** un pilote prêt à convertir lorsque, sur les données de Nadia :

- **≥ 20 commandes/semaine pendant 2 semaines consécutives**, **et**
- **NPS gérant ≥ 8**, **et**
- **aucun incident bloquant non résolu**.

Sinon : **plan de redressement écrit** (actions, échéance, prochaine revue) et
**prolongation du pilote sans facturation** ; tracer la décision dans le journal.

## 6. Modèle de plan de redressement (si un pilote est sous seuil)

- Constat chiffré : semaine(s) sous 20 commandes, NPS, incident ouvert.
- Cause identifiée avec le gérant (QR peu visibles, cartes non distribuées, habitude du
  comptoir, formation insuffisante, bug…).
- Actions : ex. sensibilisation salle, repositionnement des chevalets, rappel `/staff`,
  formation complémentaire 10 min, correctif Théo.
- Échéance et date de revue (à J+7 de la prolongation).
- Décision à la revue : poursuite / nouvelle prolongation / arrêt du pilote.
