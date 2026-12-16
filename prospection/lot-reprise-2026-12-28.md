# Lot de reprise post-go/no-go — 2026-12-28

Brouillon préparé le 2026-12-16 par `prospection/scripts/generer_lot_reprise.py`. **Rien n'est envoyé, rien n'est planifié dans le CRM** : le gel outbound est actif (`prospection/outbound-gel.json`, `gele: true`) et le lot attend une **approbation explicite du board**.

## Conditions de départ (les trois sont nécessaires)

1. **Go du board sur COM-31** (validation du staging) le **2026-12-28**.
2. **Levée explicite du gel** (`gele: false` + référence de la décision du board).
3. **Approbation de ce lot unique** : bloc `approbation` du JSON passé à `statut: approuve` avec `par`, `reference` (commentaire Paperclip) et `date`.

## Emails — aucun dans ce lot

Aucun prospect A à appeler n'a d'adresse email **professionnelle** publique : les adresses grand public sont refusées par le protocole (`gestion_brouillons_mail_hostinger.py`) et retirées du dépôt. Tout email futur suivra le protocole unique : `gestion_brouillons_mail_hostinger.py` (brouillon Hostinger → carte d'approbation Paperclip → envoi après accord humain), jamais un envoi direct.

## Contacts A à traiter par appel (31)

| # | Commune | Nom | Type | Téléphone | Note / avis |
|---:|---|---|---|---|---|
| 1 | bordeaux-bacalan | Crousty Burger | burger/tacos/poulet | 06 13 63 43 48 | 4.5 / 172 |
| 2 | bordeaux-bacalan | Le Gourmand | kebab/tacos | 05 56 04 37 50 | 4.0 / 424 |
| 3 | bordeaux-bacalan | La Baraka | kebab/oriental | 05 40 71 56 65 | 4.5 / 209 |
| 4 | bordeaux-bacalan | L'Effet Mer | pizza/tapas/bar | 06 32 00 80 64 | 4.1 / 2128 |
| 5 | bordeaux-bacalan | Aux Douceurs de Bacalan | boulangerie/pâtisserie/snacking | 05 56 43 06 00 | 3.9 / 242 |
| 6 | bordeaux-bacalan | Thaï Asie | thaï/traiteur à emporter | 09 67 74 17 55 | 4.6 / 125 |
| 7 | bordeaux-ginko | Darawok | sushi/asian bowl | 05 56 07 64 49 | 4.5 / 246 |
| 8 | bordeaux-ginko | Chihiro | japonais/sushi/ramen | 05 57 82 70 09 | 4.7 / 437 |
| 9 | bordeaux-ginko | Le Petit Vietnam | vietnamien | 09 73 50 07 05 | 4.6 / 593 |
| 10 | eysines | Burger Bro'z (ex Tacos Bro'z) | burger/tacos/kebab | 05 56 42 52 42 | 4.5 / 600+ |
| 11 | eysines | Pronto Pizza (La Pizza du Grand Louis) | pizza | 05 56 16 06 42 | 4.7 / 168 |
| 12 | eysines | La Pizza au Coin du Feu | pizza | 07 65 70 46 90 | 4.9 / 155 |
| 13 | eysines | Piccola Italia | pizza (à emporter) | 05 40 05 48 16 | 4.7 / 202 |
| 14 | eysines | Sushi 7 | sushi/japonais | 05 56 99 21 19 | 4.6 / 230+ |
| 15 | le-haillan | Délices Bro'z | burger/tacos/snack | 05 57 25 46 67 | 4.9 / 178 |
| 16 | le-haillan | Slimfreddy's | burger (mini-burgers)/américain | 07 82 62 21 71 | 4.9 / 1066 |
| 17 | le-haillan | Miam Pizza | pizza | 05 57 21 64 87 | 4.9 / 2230 |
| 18 | le-haillan | Pizza Délice (Les Saveurs d'Italie) | pizza | 05 56 12 09 52 | 4.1 / 884 |
| 19 | le-haillan | You Tacos (Tacos & You) | tacos/kebab/burger | 09 87 34 88 88 | 3.5 / 361 |
| 20 | le-haillan | Phoenix Food (original tacos) | tacos | 09 88 05 18 84 | 4.8 / 63 |
| 21 | saint-medard-en-jalles | Erkan Kebab | kebab | 07 49 46 64 19 | 4.9 / 490 |
| 22 | saint-medard-en-jalles | Costa Kebab | kebab/tacos/burger | 05 56 05 92 38 | 4.6 / 2000+ |
| 23 | saint-medard-en-jalles | Bazlama | kebab/tacos | 09 83 31 47 34 | 4.6 / 500+ |
| 24 | saint-medard-en-jalles | Gajac Pizza | pizza | 05 56 95 99 59 | 4.7 / 1815 |
| 25 | saint-medard-en-jalles | Fury Food | tacos/burger/poulet | 05 64 12 65 20 | 4.5 / 200+ |
| 26 | saint-medard-en-jalles | Ness Tacos | tacos/kebab | 06 99 39 60 85 | 4.0 / 91 |
| 27 | saint-medard-en-jalles | French Naan | kebab/tacos | 05 16 35 80 27 | 4.7 / 84 |
| 28 | saint-medard-en-jalles | Le Foody | burger/fast-food | 09 82 35 66 43 | 4.9 / 171 |
| 29 | saint-medard-en-jalles | La Crêpe Funky | crêperie (galettes/crêpes) | 06 49 82 62 64 | 4.8 / 516 |
| 30 | saint-medard-en-jalles | Sushi Lu | sushi | 05 56 47 52 86 | 4.7 / 1500+ |
| 31 | saint-medard-en-jalles | Chez Malty (ex-Non Solo Pizza) | pizza/tacos/burger | 07 65 83 52 28 | 4.9 / non vérifié |

Script d'appel 30 s et objections : `prospection/saint-medard-en-jalles/kit-approche.md`. Rappels : pas de prix improvisé (grille COM-134), pas de lien staging, démo en direct.

## Exclus du lot — en pause, ne rien renvoyer (9)

Décision board du 15/12 (interaction `eb8128a3-f52b-480a-9bd5-1e660256d291`) : aucune relance, aucun message.

| Commune | Nom | Score |
|---|---|---|
| bordeaux-bacalan | Ed Motors | A |
| bordeaux-bacalan | Boulangerie Honoré | B |
| bordeaux-bacalan | Boulangerie B3 | B |
| bordeaux-bacalan | Alma | B |
| bordeaux-ginko | ETIENNE Coffee & Shop | B |
| eysines | Mondial Kebab | A |
| saint-medard-en-jalles | Aloha Pizza | A |
| saint-medard-en-jalles | Comptoir des Cocottes | A |
| saint-medard-en-jalles | La Casa di Stefano | A |
