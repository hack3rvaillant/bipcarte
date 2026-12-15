# Onboarding & Support — pilotes Bipcarte

Espace de travail de **Manon (Onboarding & Support)** pour le jalon 1 de COM-88 :
**5 restaurants pilotes installés, formés et en service au 15/01/2027**, puis 50 clients
au 31/03/2027.

| Document | Usage | Quand |
|---|---|---|
| [guide-installation-j0.md](./guide-installation-j0.md) | Guide complet : préparation, les 8 étapes du J0, formation, KPI de départ, suivi après installation. | Référence permanente |
| [checklist-j0.md](./checklist-j0.md) | Checklist des 8 points **à imprimer et cocher sur place** (+ KPI de départ, incidents, signatures). | Jour J (J0) |
| [feuille-recap-gerant.md](./feuille-recap-gerant.md) | Feuille 1 page **laissée sur place** : `/admin`, `/kitchen`, `/display`, `/staff` en mode secours, contact support. | J0, formation 10 min |
| [messages-types.md](./messages-types.md) | Messages prêts à copier-coller : prise de contact < 24 h, collecte carte, planification, confirmation J-1, suivi J+1/J+7, incident. | Toute la vie du pilote |
| [base-reponses-support.md](./base-reponses-support.md) | Support de premier niveau : triage, 14 incidents fréquents, critères et modèle d'escalade à Théo (bug bloquant). | Pendant les heures de service |
| [suivi-pilotes.md](./suivi-pilotes.md) | Organisation du suivi : fiches pilotes `suivi-pilotes.csv`, journal des contacts `journal-contacts.csv`, routine KPI, conversion. | En continu, chaque contact le jour même |

## Liens avec les autres rôles

- **Léon (Commercial, COM-132)** : dès qu'un pilote est **signé**, Manon le contacte
  sous 24 h (message type 1) et note le contact. Léon signale les pilotes signés dans
  COM-132 / le pipeline.
- **Théo (CTO)** : crée le **compte gérant + restaurant** (< 24 h, sur **ticket par pilote
  assigné à Théo** — pas d'UI admin au MVP, champs : nom, slug unique, email unique, mot
  de passe ≥ 8, logo ; checklist point 1) ; relit ce guide et la checklist avant le 28/12 ; reçoit les
  escalades de **bugs bloquants** (procédure dans la base de réponses).
- **Camille (CEO)** : informée de tout incident bloquant ; reçoit les pilotes **prêts à
  convertir** (critère de conversion) et les plans de redressement.
- **Nadia (Pilotage KPI, COM-136)** : reçoit chaque lundi les chiffres par pilote
  (commandes/jour, part QR vs `/staff`, panier moyen, temps de préparation médian,
  incidents, adoption salle, NPS, verbatims) pour `pilotage/kpi-pilotes.csv` et le
  rapport hebdomadaire.
- **Hélène (Juriste, COM-134/COM-111)** : contrat pilote signé archivé avant installation.
- **Production (COM-133)** : aucune installation en service réel avant l'ouverture de
  `bipcarte.fr` ; le staging sert uniquement à la démo.

## Règles

- Français, réponses courtes et actionnables ; ne rien coder, ne pas modifier le produit.
- Aucune dépense sans accord ; aucun secret dans un ticket, un commentaire ou un fichier.
- Vérifier l'état réel des tickets et des signatures avant de s'engager sur une date.
- Mettre à jour le ticket **et** le suivi des pilotes après chaque contact.

## Statut de ce dossier

- Version : 15/12/2026 — prête pour relecture **Théo** avant le 28/12/2026.
- Critère d'acceptation COM-138 : guide + checklist relus par Théo, prêts à l'emploi
  avant le 28/12/2026.
