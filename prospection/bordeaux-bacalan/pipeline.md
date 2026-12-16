# Pipeline de prospection — Bordeaux Bacalan (33300)

Généré le 2026-12-15 par `prospection/scripts/maj_pipeline.py` depuis `restaurants-cibles.csv` et `suivi-prospects.csv` — ne pas éditer à la main.

## Vue d'ensemble

- Prospects au total : **46** (dont hors cible `pas_cible` : 18)
- Prospects actifs (hors `pas_cible`) : **28**

| Statut | Nombre | Part des actifs |
|---|---:|---:|
| a_appeler | 28 | 100.0 % |
| appele | 0 | 0.0 % |
| contacte_email | 0 | 0.0 % |
| relance_1 | 0 | 0.0 % |
| relance_2 | 0 | 0.0 % |
| relance_3 | 0 | 0.0 % |
| rdv | 0 | 0.0 % |
| demo | 0 | 0.0 % |
| signe | 0 | 0.0 % |
| injoignable | 0 | 0.0 % |
| refuse | 0 | 0.0 % |
| pas_cible | 18 | — |

### Taux de conversion (sur les prospects actifs)

| Étape | Définition | Nombre | Taux |
|---|---|---:|---:|
| Appelés | canal hors `email`/`instagram_dm`, statut `appele`, `rdv`, `demo`, `signe` ou `injoignable` | 0 | 0.0 % |
| Contactés par écrit | canal `email` ou `instagram_dm`, statut de la séquence écrite ou converti (`appele`, `rdv`, `demo`, `signe`, `injoignable`) | 0 | 0.0 % |
| Contactés (appel ou écrit) | union des deux lignes ci-dessus | 0 | 0.0 % |
| RDV obtenus | statut `rdv`, `demo` ou `signe` | 0 | 0.0 % |
| Démos faites | statut `demo` ou `signe` | 0 | 0.0 % |
| Signés | statut `signe` | 0 | 0.0 % |

Taux appel → RDV : — · écrit → RDV : — · RDV → démo : — · démo → signé : —

## Actions du jour et en retard

Aucune action datée à échéance aujourd'hui ou en retard.

### En retard (0)

_Aucune._

### Aujourd'hui (0)

_Aucune._

## Top 10 à appeler

Prospects au statut `a_appeler`, score A prioritaire, dans l'ordre de `restaurants-cibles.csv`.

| # | Nom | Score | Type | Téléphone | Note / avis | Signal clé |
|---:|---|---|---|---|---|---|
| 1 | Crousty Burger | A | burger/tacos/poulet | 06 13 63 43 48 | 4.5 / 172 | Note 4.5/172 avis Google (restaurants-de-france, nov. 2026) ; Uber Eats 4.8 (58 avis) ; ouvert midi + soir jusqu'à 23h ; page locale sans site propre ; aucun QR/commande maison identifié |
| 2 | Le Gourmand | A | kebab/tacos | 05 56 04 37 50 | 4.0 / 424 | Kebab/tacos face à la Cité du Vin ; 4.0/424 avis Google (restaurants-de-france nov. 2026) et 4.3/210 (guide-bordeaux) ; Uber Eats 4.0 (110+) ; ouvert jusqu'à 23h15 ; terrasse et flux touristique |
| 3 | La Baraka | A | kebab/oriental | 05 40 71 56 65 | 4.5 / 209 | Kebab et couscous à Bacalan ; 4.5/209 avis (guide-bordeaux/bigchef, 2026) ; avis élogieux récents sur le kebab galette ; société EL BARAKA (SIREN 999 365 141) créée en 2026 ; midi + soir |
| 4 | Ed Motors | A | burger/tapas (garage moto) | 06 37 23 48 53 | 4.8 / 377 | Restaurant-bar à tapas et burgers dans un garage moto (concept) ; 4.8/377 avis ; clientèle soir ; téléphone et horaires sur le site ; aucun dispositif QR/commande identifié |
| 5 | L'Effet Mer | A | pizza/tapas/bar | 06 32 00 80 64 | 4.1 / 2128 | Bar-restaurant-terrasse en bord de Garonne (pizzas, tapas, cocktails) ; 4.1/2128 avis Google ; très gros volume de clientèle ; site vitrine sans commande en ligne identifiée |
| 6 | Aux Douceurs de Bacalan | A | boulangerie/pâtisserie/snacking | 05 56 43 06 00 | 3.9 / 242 | Boulangerie-pâtisserie artisanale (SIREN 814 795 639, créée 2015, 6-9 salariés) ; 3.9/242 avis ; ouverture 6h30-19h (coupure 13h30-16h) ; snacking sur place ; pas de digital identifié |
| 7 | Thaï Asie | A | thaï/traiteur à emporter | 09 67 74 17 55 | 4.6 / 125 | Traiteur thaïlandais à emporter (SARL THAI ASIE, SIREN 818 738 635, créée 2016, 1-2 salariés, NAF restauration rapide) ; 4.6/125 avis ; petit volume mais indépendant typique cible Bipcarte |
| 8 | Bread Storming | B | sandwicherie/salade | non vérifié | non vérifié / non vérifié | Sandwichs/salades sur mesure, réputé pour la file d'attente du midi (Petit Futé) ; second établissement ouvert en 2018 sur les quais de Bacalan ; ouvert lun-ven 11h-14h30 ; téléphone non confirmé (annuaire 05 64 12 88 70) |
| 9 | Papadum Indian Food | B | indien/traiteur | 05 56 36 20 78 | non vérifié / non vérifié | Cuisine indienne à emporter (SAS MINA, enseigne Papadum, SIREN 909 838 054, créée 2022) ; contrôle hygiène satisfaisant 2026 ; note et avis non vérifiés ; site papadum.fr |
| 10 | Su and Shi | B | sushi/japonais | 05 56 50 63 93 | non vérifié / non vérifié | Sushi bar des Bassins à flot, présent sur Deliveroo (menu en ligne) ; site groupe suandshi.com avec plusieurs restaurants ; téléphone OSM ; note non vérifiée |

## Outbound écrit en cours (e-mail / DM Instagram)

Prospects dans la séquence `contacte_email` → `relance_1` (J+3) → `relance_2` (J+7) → `relance_3` (J+14), triés par échéance de la prochaine action.

_Aucun prospect dans la séquence écrite._

## Journal des interactions

Aucune interaction enregistrée à ce jour.

## Intégrité

- Contrôles OK : 46/46 lignes du CSV source présentes, aucun doublon, statuts/étapes/canaux valides, scores et téléphones conformes au CSV source (un téléphone modifié exige une note), statuts écrits (`contacte_email`, `relance_1`..`relance_3`) avec canal `email`/`instagram_dm` et date de dernier contact, dates cohérentes.
- Mise à jour : éditer `suivi-prospects.csv` puis relancer `python3 prospection/scripts/maj_pipeline.py`.
