# Plan d'extension de la base — état au 16/12/2026

Demande COM-137 : « étendre la base si le volume qualifié manque (objectif : 200 prospects actionnables) ».
Ce document fait le constat chiffré et propose la méthode pour les semaines suivantes.

**Mise à jour du 16/12** : **Saint-Aubin-de-Médoc** recensé et qualifié (`prospection/saint-aubin-de-medoc/`, 23 établissements :
A 0 · B 15 · C 8). La base passe de 5 à 6 communes (254 recensés, 131 actifs, 72 actionnables joignables).

**Mise à jour du 15/12 (3e passe)** : **Le Haillan** recensé et qualifié (`prospection/le-haillan/`, 38 établissements :
A 6 · B 11 · C 21). La base passe de 4 à 5 communes.

**Mise à jour du 15/12 (2e passe)** : la première commune de la liste, **Eysines**, a été recensée et qualifiée
(`prospection/eysines/`, 44 établissements : A 6 · B 15 · C 23). La base passe de 3 à 4 communes.

## Constat (après ajout d'Eysines, du Haillan et de Saint-Aubin-de-Médoc)

| Indicateur | Valeur | Source |
|---|---:|---|
| Établissements recensés (6 communes) | 254 | `pipeline-global.md` |
| Scores après re-scoring et ajout d'Eysines / Le Haillan / Saint-Aubin | A 36 · B 95 · C 123 | `pipeline-global.md` |
| Prospects actifs (hors `pas_cible`) | 131 | `suivi-prospects.csv` |
| **Actionnables joignables (A+B avec téléphone vérifié ou email public)** | **72** | `pipeline-global.md` |
| Contacts nécessaires pour tenir 25/semaine sur 15 semaines (15/12 → 31/03) | 375 | calcul COM-137 |
| Semaines de cadence couvertes par la base actuelle | ≈ 2,9 | 72 / 25 |

Autrement dit : à cadence tenue, la base actuelle est épuisée en **un peu plus de deux semaines**. L'objectif « 200
prospects actionnables » donnerait 8 semaines à 25 contacts/semaine ; il faudrait donc **en plus** continuer à
alimenter la base (+25 prospects actionnables par semaine) ou activer le bouche-à-oreille (`bouche-a-oreille.md`).

## Communes candidates (repérées, volume brut)

Source : `cartedesartisans.fr` — annuaire SIRENE de la restauration rapide par commune (NAF 5610C), consulté le
15/12/2026. Le nombre est le **nombre brut d'entreprises** listées (inclut chaînes et entreprises individuelles
sans nom commercial) : c'est un plafond, pas un vivier qualifié.

| Commune | Brut SIRENE (restauration rapide) | Proximité | Statut |
|---|---:|---|---|
| Eysines (33320) | 35 | limitrophe Saint-Médard-en-Jalles | **recensée le 15/12** — 44 qualifiés, A 6 · B 15 · C 23 (`prospection/eysines/`) |
| Le Haillan (33185) | 20 | limitrophe Saint-Médard-en-Jalles | **recensée le 15/12** — 38 qualifiés, A 6 · B 11 · C 21 (`prospection/le-haillan/`) |
| Saint-Aubin-de-Médoc (33160) | 12 (11 SIRENE cartedesartisans / 16 sectorama) | même intercommunalité | **recensée le 16/12** — 23 qualifiés, A 0 · B 15 · C 8 (`prospection/saint-aubin-de-medoc/`) |
| Bordeaux Chartrons (33000) | 101 (Bordeaux entier) | non recensé dans Bacalan (cœur Chartrons exclu) | à recenser par bbox OSM |
| Martignas-sur-Jalle / Le Taillan-Médoc | page 404 sur la source | limitrophes | à recenser via OSM |

## Méthode (identique aux 3 dossiers existants)

1. **OSM / Overpass** sur la bbox de la commune : `amenity=restaurant|fast_food|cafe|bakery|food_truck` +
   `shop=bakery|pastry`. Overpass était instable ce jour (502/504) : réessayer, miroirs dans
   `enrichir_depuis_osm.py`.
2. **Recoupement web** par établissement (annuaire, site du resto, Uber Eats / Deliveroo) pour téléphone, note,
   nombre d'avis, présence d'une commande en ligne/QR.
3. **Qualification** selon la grille (indépendant, restauration rapide, 20+ avis, pas de QR, coordonnées vérifiées → A ;
   signal manquant → B ; chaîne ou hors cible → C), avec `source_url` + `date_verif` sur chaque donnée sensible.
4. Ajout dans `restaurants-cibles.csv`, puis `maj_pipeline.py --commune <slug> --init`, puis re-scoring tracé.

## Estimation de rendement

Sur les 3 dossiers existants : 149 recensés → 38 joignables A+B, soit ≈ 25 % du volume recensé.
Pour gagner ~160 prospects actionnables, il faudrait donc recenser ≈ 600 établissements, soit environ **4 à 6
communes** de plus (Eysines, Le Haillan, Saint-Aubin, Martignas, Le Taillan, Chartrons). C'est un travail
hebdomadaire (1 commune / semaine), à planifier avec le board.
