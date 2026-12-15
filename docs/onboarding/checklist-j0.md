# Checklist J0 — Installation pilote Bipcarte

> À imprimer et remplir **sur place**. Un exemplaire scanné est archivé dans le dossier
> du pilote et recopié dans [suivi-pilotes.md](./suivi-pilotes.md).
> Guide détaillé : [guide-installation-j0.md](./guide-installation-j0.md).

## Identification

| Champ | Valeur |
|---|---|
| Restaurant | |
| Ville / adresse | |
| Identifiant pilote (P-01 à P-05) | |
| Date d'installation (J0) | |
| Créneau (début – fin) | |
| Intervenant Bipcarte | Manon |
| Gérant présent (nom) | |
| Salarié formé (nom) | |
| Téléphone / email du gérant | |
| Slug (`/r/<slug>`) | |
| URL de service utilisée | ☐ `https://bipcarte.fr` (prod)  ☐ staging (démo uniquement) |

## Les 8 points du J0 — tout doit être coché pour prononcer « pilote en service »

| # | Point | Fait | Preuve / note |
|---|---|---|---|
| 1 | **Compte gérant + restaurant créés (< 24 h, création assistée)** — demande passée par ticket assigné à Théo (nom, slug unique, email unique, mot de passe ≥ 8, logo) ; connexion vérifiée sur `/admin/login`, champs nom/slug/logo corrects, mot de passe provisoire remis **en main propre** (rotation/oubli via Théo) | ☐ | Date/heure de la demande : ____ Délai effectif : ____ |
| 2 | **Carte importée (F31) ou saisie, puis validée par le gérant** — import JPEG/PNG/PDF 10 Mo max, PDF 5 pages max (HEIC refusé) ; brouillon relu, prix TTC, postes cuisine/bar, publication explicite du gérant ; contrôle carte client (prix, photos, options, allergènes) | ☐ | Mode : ☐ import  ☐ saisie — Nb catégories : ____ Nb plats : ____ |
| 3 | **Tables créées et QR générés/posés** — libellés uniques, tables actives, planche A4 (grille 3 colonnes paginée automatiquement) imprimée à 100 %, QR posés et scannés avec 2 téléphones (bon numéro de table affiché) | ☐ | Nb tables : ____ QR testés : ____ |
| 4 | **Imprimante 80 mm appairée + ticket test depuis `/kitchen`** — imprimante par défaut, format 80 mm, marges min., en-têtes/pieds désactivés ; ticket **« Ticket Cuisine »** (et **« Ticket Bar »** si besoin) imprimé et relu | ☐ | Modèle imprimante : ____ Poste(s) testé(s) : ____ |
| 5 | **`/kitchen` sur l'écran cuisine et `/display` sur un 2e écran** — session gérant ouverte sur l'appareil cuisine, plein écran, veille désactivée, premier geste fait (sonnerie active) ; `/display` ouvert en plein écran sur le 2e écran | ☐ | Appareil cuisine : ____ Appareil /display : ____ |
| 6 | **Test réel : 1 commande QR + 1 commande `/staff` jusqu'à « Prête »** — confirmation avec numéro, arrivée dans `/kitchen`, passage `En préparation` → `Prête`, affichage sur `/display` et suivi client, puis `Servie / retirée` ; tour 2 testé via suivi → « ＋ Ajouter un plat » → « Ajouter au tour » (un nouveau scan seul crée un nouveau ticket) | ☐ | N° ticket QR : ____ N° ticket /staff : ____ |
| 7 | **Formation 10 min (gérant + 1 salarié) + feuille récap laissée sur place** — chaque geste fait par le gérant et le salarié (connexion, `/staff`, `/kitchen`, `/display`, QR client, épuisé, secours, contacts) ; feuille récap relue | ☐ | Personnes formées : ________________ |
| 8 | **KPI de départ notés** — commandes/jour comptoir et panier moyen avant Bipcarte, méthode de mesure précisée | ☐ | Voir tableau ci-dessous |

## KPI de départ (avant Bipcarte)

| Indicateur | Valeur | Méthode / période de référence |
|---|---|---|
| Commandes/jour au comptoir | | ☐ ticket de caisse  ☐ comptage  ☐ estimation gérant — base : ____ jours d'ouverture |
| Panier moyen (€ TTC) | | ☐ caisse  ☐ estimation gérant |
| Tables actives / total | | |
| Salariés concernés | | |
| Heures de service | | Midi : ____ – ____ · Soir : ____ – ____ |

## Vérifications de sécurité et de bon sens

- ☐ Aucun mot de passe noté sur cette feuille ni dans un commentaire.
- ☐ Le gérant sait sur quel appareil la session gérant reste ouverte (et que `/display` est public).
- ☐ Le gérant sait comment utiliser **`/staff` en mode secours** (QR indisponible, client sans smartphone).
- ☐ Le gérant connaît le canal de contact support et les heures de réponse.
- ☐ Un plat a été marqué « épuisé » puis remis en vente.
- ☐ Les QR posés sont visibles depuis chaque place, sans reflet gênant.

## Incidents constatés pendant l'installation

| Heure | Description | Contournement utilisé (`/staff`, papier…) | Escaladé à Théo ? | Résolu ? |
|---|---|---|---|---|
| | | | ☐ | ☐ |
| | | | ☐ | ☐ |

## Clôture

| | |
|---|---|
| Statut du pilote à la fin du J0 | ☐ **En service** (8/8 points)  ☐ En service avec réserve : ________________  ☐ Reporté : ________________ |
| Points ouverts / actions Manon | |
| Prochaine étape planifiée | ☐ J+1 le ____  ☐ J+7 le ____  ☐ J+14 le ____  ☐ J+30 le ____ |
| Signature gérant | |
| Signature Manon | |
| Date de saisie dans le suivi des pilotes | |
