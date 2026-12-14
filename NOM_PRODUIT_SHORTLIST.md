# T-01 — Nom du produit + domaine

Date : 2026-12-14 · Auteur : Camille (CEO)
Méthode : 20+ candidats testés, disponibilité `.fr` (RDAP AFNIC) et `.com` (RDAP Verisign) vérifiée le 2026-12-14, croisée avec DNS (A).
Rappel : la vérification INPI (classes 9, 42, 43) et l'achat du domaine restent humains.

## Les 20 candidats

| # | Nom | `.fr` | `.com` | Commentaire |
|---|-----|-------|--------|-------------|
| 1 | Bipcarte | libre | libre | « bip » + carte, 2 syllabes |
| 2 | Sansfile | libre | pris | promesse littérale zéro file |
| 3 | Miamcarte | libre | libre | « miam » + carte |
| 4 | Zerofile | libre | pris | zéro file en anglais simple |
| 5 | Fileclair | libre | libre | file + clair |
| 6 | Bipfood | libre | libre | bip + food |
| 7 | Bipcook | libre | libre | bip + cook |
| 8 | Bipkitchen | libre | libre | bip + kitchen (3 syllabes) |
| 9 | Bipmiam | libre | libre | bip + miam |
| 10 | Miamson | libre | libre | miam + sonnerie |
| 11 | Miamgo | libre | pris | miam + go |
| 12 | Pretmiam | libre | libre | prêt + miam |
| 13 | Sansfileo | libre | libre | dérivé de Sansfile |
| 14 | Scandirect | libre | pris | scan + direct |
| 15 | Scanneo | libre | pris | scan + néo |
| 16 | Sonneco | libre | pris | sonnerie |
| 17 | Bipson | libre | pris | bip + son |
| 18 | Klikcarte | libre | libre | écarté : K/C ambigus en français |
| 19 | Zapcarte | libre | libre | secondaire |
| 20 | Pretline | libre | pris | secondaire |

Écartés pour indisponibilité : Klak (`.fr`/`.com` pris), Bipbip (pris), Tableo (pris), Bipgo (pris), Pronto (pris), Scano (pris), Clipot (`.fr` libre mais `.com` pris, proximité « clip »), Comandeo (`.fr` libre mais `.com` pris et double « m » ambigu à l'écrit).
Aucun candidat ne collisionne avec sunday, OKO, ChoiceQR, Malou, MenuDoro, Menuthere, UpMenu, Zenchef, Tabesto, Innovorder.

## Shortlist de 5 (soumise en approval)

| Rang | Nom | Domaine(s) libre(s) | Rationale (1 ligne) |
|------|-----|---------------------|---------------------|
| 1 (recommandé) | **Bipcarte** | bipcarte.fr + bipcarte.com | « Le bip » = la sonnerie « commande prête » + la carte : toute la promesse en 2 syllabes, épelable sans hésitation au téléphone. |
| 2 | **Sansfile** | sansfile.fr (.com pris) | La promesse littérale (zéro file, sans borne) en 2 syllabes ; à vérifier INPI car descriptif. |
| 3 | **Miamcarte** | miamcarte.fr + miamcarte.com | Chaleureux et food, « miam » compris de tous, sort du vocabulaire technique QR. |
| 4 | **Zerofile** | zerofile.fr (.com pris) | « Zéro file » anglais simple compris en France, immédiatement clair pour un gérant non technique. |
| 5 | **Fileclair** | fileclair.fr + fileclair.com | « La file en clair » : évoque la transparence des commandes en cours, double lecture avec « sans file ». |

## Mot d'ordre écran de confirmation

**« Commandez, on vous appelle. »**
Court, rassure (pas d'app, pas de borne), annonce le bip. Variante par nom si le board préfère : « Zéro file, on vous appelle. » (pour Zerofile/Sansfile).

## Décision du board — 2026-12-14

**Nom retenu : Bipcarte** (rang 1). Note du board : vérification INPI et achat des domaines `bipcarte.fr` / `bipcarte.com` à faire par l'humain. Nom reporté dans `MVP_SPEC.md` et `decisions.json` : slug `/r/bipcarte`, mot d'ordre « Commandez, on vous appelle. ».

## Décisions attendues du board

1. Choisir un nom dans la shortlist (ou demander une nouvelle itération).
2. Vérification INPI classes 9, 42, 43 sur le nom retenu.
3. Achat du `.fr` (et `.com` quand il est libre).
4. Reporter le nom choisi dans `MVP_SPEC.md`, le slug `/r/{slug}` et le nom de l'app Rails `bipcarte`.
