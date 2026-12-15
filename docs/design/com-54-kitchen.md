# COM-54 — Écran cuisine `/kitchen` : améliorations UI (P1/P2/P3)

Branche `design/COM-54-kitchen-kds`. Aucun changement de logique : transitions F27,
Turbo Streams, sonnerie et repli polling (`kitchen_controller.js`) sont intacts.

## Problème → solution

En coup de feu, le staff lit l'écran de loin (tablette / TV) avec les mains occupées.
Avant : cibles tactiles < 44 px (`ticket-link` 36 px), badges poste/allergènes à 12 px,
notes peu contrastées, pas de repère de statut sur la carte, pas d'heure ni de
bandeau de reconnexion, états vides génériques.

- **P1 — Tactile & lisibilité** : `ticket-link` 44 px min, boutons d'action 52 px,
  badges poste 14,4 px gras (blanc sur `#1e293b`), chips allergènes 14,4 px gras
  (blanc sur `#b42318`), note en bloc ambre plein 16 px gras (`#111827` sur `#fbbf24`),
  titre de tour en pastille, numéro de ticket à 3 rem (48 px), table en pastille.
- **P1 — Statut** : bande latérale de 8 px + pastille libellée (`Reçue` / `En préparation` /
  `Prête`) sur chaque carte ; bord haut et compteur colorés par colonne ; la couleur
  n'est jamais seule (libellé texte toujours présent).
- **P1 — États** : bandeau ambre `role="status" aria-live="polite"` quand le WebSocket
  tombe / hors ligne (sans toucher au repli 3 s ; le défilement est conservé en
  `sessionStorage` pour ne pas perdre le repère) ; compteurs de colonnes en
  `aria-live="polite"` ; message vide explicite par colonne.
- **P2 — Repères** : logo Bipcarte variante sombre + nom du resto dans l'en-tête,
  horloge, heure de commande + temps écoulé (« à l'instant », « il y a 4 min »)
  rafraîchi toutes les 30 s côté Stimulus.
- **P2 — Blocs dédiés** : `.kds-options`, `.kds-note`, `.kds-allergens` (alias des
  classes `.kitchen-*` existantes pour ne rien casser).
- **P3 — Mouvement** : flash ambre 2 s sur une nouvelle carte (nouveaux ids détectés
  par `kds_screen_controller.js`), neutralisé par `prefers-reduced-motion`.

## Contrastes vérifiés (AA ≥ 4,5:1)

| Couple | Ratio |
|---|---|
| Vide `#dbe3ee` sur `#151a23` | 13,5:1 (avant `#94a3b8` sur `#1e293b` : 5,7:1, limite) |
| Bandeau reconnexion `#fef3c7` sur `#78350f` | 8,2:1 |
| Pastilles statut (received/preparing/ready) | 6,4 / 8,2 / 8,3:1 |
| Bouton « En préparation » blanc sur `#92400e` | 7,1:1 (avant `#b45309` : 5,0:1) |
| Note `#111827` sur `#fbbf24` | 10,6:1 |
| Allergènes `#7f1d1d` sur `#fdecea` + chips | 8,8:1 / 6,6:1 |

## Fichiers

- `app/assets/stylesheets/components/kds.css` — styles KDS (mode sombre, tokens locaux
  `--kds-*`, extrait de `application.css`) ; le ticket 80 mm conserve ses règles propres.
- `app/components/kitchen/{board,order_card,order_round}_component.*` — statut, heure,
  temps écoulé, compteurs `aria-live`, états vides explicites, alias `.kds-*`.
- `app/views/kitchen/index.html.erb` — logo sombre, horloge, bandeau reconnexion.
- `app/javascript/controllers/kds_screen_controller.js` — bandeau, horloge/âges,
  flash 2 s, conservation du scroll. `kitchen_controller.js` non modifié.
- `app/assets/images/bipcarte-logo-sombre.svg` — logo local (aucun appel externe).
- Tests : `test/components/kitchen/*`, `test/system/kitchen_screen_test.rb`,
  `test/system/kitchen_kds_screen_js_test.rb`.

## Captures

- `docs/design/captures/avant/kitchen/kitchen-{desktop,mobile}.png`
- `docs/design/captures/apres/kitchen/kitchen-{desktop,mobile}.png`

## Vérifications

- `bin/rails test` : 710 runs, 4132 assertions, 0 échec (couverture 99,52 % / 96,62 %).
- `NO_COVERAGE=1 bin/rails test:system` : 49 runs, 394 assertions, 0 échec.
- `bin/rubocop` : 220 fichiers, 0 offense.
