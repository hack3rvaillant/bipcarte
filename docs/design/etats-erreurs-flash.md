# États, erreurs et flash — composants partagés (COM-67)

> Auteur : Mila (designer senior). Référence : `design/brand.md`, `design/handoff.md` §4.3 (COM-46/COM-47), ticket COM-67.

## 1. Principe

Un seul langage visuel pour tous les états transverses : vide, chargement,
erreur de formulaire, bandeau d'état, flash et page d'erreur. Les classes sont
préfixées `.bip-` et vivent dans `app/assets/stylesheets/components/states.css`
(chargée automatiquement par Propshaft via `stylesheet_link_tag :app`).

Les variables `--bip-*` (COM-47) sont utilisées **avec une valeur de repli
identique à `design/brand.md`** : le rendu est correct sur `main` avant le merge
du design system, et identique une fois les tokens disponibles.

## 2. Composants (ViewComponents, règle COM-68/COM-69)

| Composant | Classes | Rôle |
|---|---|---|
| `Ui::FormErrorsComponent` | `.bip-form-errors` | Résumé `role="alert"`, `tabindex="-1"`, focus au chargement (Stimulus `form-errors`, ignoré si l'onglet n'est pas visible), liens vers l'id de chaque champ (`#<param_key>_<attribut>` par défaut, surchargeable par `field_anchors`, `nil` = pas de lien) |
| `Ui::EmptyStateComponent` | `.bip-empty`, `--compact`, `--dark`, `.bip-errorstate` | Illustration + titre + phrase + action optionnelle (lien ≥ 44 px) |
| `Ui::StateIllustrationComponent` | `.bip-empty__illustration` | 5 micro-SVG locaux (`empty_menu`, `empty_table`, `empty_options`, `empty_import`, `error`), `aria-hidden` |
| `Ui::BannerComponent` | `.bip-banner--error/warn/info/success` | Bandeau d'état, `role="alert"` réservé à l'erreur, `role="status"` pour l'avertissement, l'info et le succès |
| `Ui::SkeletonComponent` | `.bip-skeleton`, `--line`, `--title`, `--photo` | Chargement (shimmer CSS, annulé par `prefers-reduced-motion`), `role="status"` |
| `Ui::FlashComponent` | `.bip-flash--notice`, `.bip-flash--alert` | Flash Rails harmonisé dans les layouts `application` et `admin` ; `role="status"` / `role="alert"` |
| `Ui::NetworkBannerComponent` | `.bip-network-banner` | Bandeau hors connexion, masqué par défaut, affiché tant que l'événement `offline` est actif et masqué au retour en ligne (Stimulus `network-banner`, bouton « Réessayer ») |

Utilisation type :

```erb
<%= render Ui::FormErrorsComponent.new(object: @option_group,
                                       title: "Le groupe d'options n'a pas pu être enregistré :") %>
<%= render Ui::EmptyStateComponent.new(title: "Aucune table pour le moment",
                                       description: "Créez votre première table…",
                                       illustration: :empty_table,
                                       action_label: "Créer ma première table",
                                       action_href: new_admin_table_path) %>
<%= render Ui::BannerComponent.new(tone: :error, title: "L'extraction a échoué.", message: "…") %>
```

## 3. Écrans équipés

- **Tables** (`/admin/tables`) : état vide + CTA de création ; le flash n'est
  plus dupliqué dans la vue (le layout admin l'affiche).
- **Carte** (`/admin/menu`) : état vide « Votre carte est vide » + CTA.
- **Options** (`/admin/menu/menu_items/:id/option_groups`) : état vide par plat
  et par groupe (`compact`), CTA unique.
- **Import** (`/admin/menu/imports/:id`) : squelette pendant l'analyse, bandeau
  d'erreur en échec, bandeaux info/succès pour abandon/publié.
- **Formulaires admin** : catégories, plats, groupes d'options, options, tables
  utilisent tous `Ui::FormErrorsComponent` (`.form-errors`, `.error-messages` et
  `admin/shared/_errors` supprimés). Les champs dont l'attribut d'erreur diffère
  de l'id HTML reçoivent leur mapping via `field_anchors` :

  | Formulaire | Attribut d'erreur | Id du champ | Raison |
  |---|---|---|---|
  | Plat | `price_cents` | `menu_item_price_euros` | saisie en euros |
  | Plat | `category` | `menu_item_category_id` | select/hidden `_category_id` (création seulement) |
  | Plat | `station` | `menu_item_station_cuisine` | radios `menu_item_station_<poste>` |
  | Plat | `labels` / `allergens` | `menu_item_labels_vegan` / `menu_item_allergens_gluten` | cases à cocher `menu_item_<attr>_<valeur>` |
  | Option | `price_delta_cents` | `option_price_delta_euros` | saisie en euros |

  Les tests d'intégration (`assert_form_error_anchor_targets_exist`) vérifient
  que chaque `href="#…"` du résumé pointe vers un `id` présent dans la page.
- **Layouts** : `application` et `admin` affichent le flash et le bandeau réseau.

## 4. Pages d'erreur publiques

`public/404.html`, `public/422.html`, `public/500.html` : autonomes, `lang="fr"`,
logo Bipcarte inline SVG, phrase en français simple, lien « Retour à l'accueil »,
aucun appel externe (police système, aucun script, aucune image distante),
`noindex, nofollow`, contraste AA en clair et en sombre.

`Admin::BaseController#render_not_found` rend désormais
`admin/errors/not_found` (statut HTTP **404 inchangé**) : message français et
lien « Retour au tableau de bord » au lieu d'une page blanche.

## 5. Accessibilité

- Contrastes : erreur `#b42318` sur `#fdecea`, succès `#0e7c4a` sur `#e7f6ee`,
  alerte `#9a5b00` sur `#fff4d6`, info `#1d4ed8` sur `#e8efff` (≥ 4,5:1).
- Rôles : `role="alert"` pour les erreurs seulement, `role="status"` pour les
  avertissements, informations et succès (un bandeau d'avertissement rendu au
  chargement ne doit pas être annoncé agressivement) ; le flash est aussi dans
  `aria-live="polite"`.
- Focus visible : contour 3 px braise, offset 2 px sur résumé, liens et boutons.
- Cibles tactiles ≥ 44 px (actions d'état vide, bouton « Réessayer »).
- Le sens n'est jamais porté par la couleur seule (icône + texte).

## 6. Points à arbitrer / suite

- Validation de Théo sur le rendu de la 404 admin (`render` au lieu de
  `head :not_found`) : aucun changement de code HTTP ni de logique de rescue.
- **Doublons avec la chaîne design (PR #26 COM-46/COM-68 et #36 COM-48)** :
  `Ui::EmptyStateComponent`, `Ui::FlashComponent` et
  `app/assets/stylesheets/components/states.css` existent aussi dans ces
  branches approuvées mais **pas encore mergées sur `main`**. PR #44 ne doit
  pas être mergée avant #26 puis #36. Dès leur merge : rebaser
  `design/COM-67-etats-erreurs-flash` sur `main`, supprimer nos
  `empty_state_component.*`, `flash_component.*` et les tests associés, ne
  garder qu'une seule feuille `components/states.css` (celle du design system),
  puis y reporter uniquement nos ajouts propres (`.bip-form-errors`,
  `.bip-network-banner`, `.bip-banner__*`, variantes de squelette) et brancher
  `tables/index`, `menus/show`, `option_groups/index`, `admin/errors/not_found`
  et les layouts sur les composants du design system. Les noms de classes
  `.bip-empty`, `.bip-banner--*`, `.bip-skeleton`, `.bip-flash` et
  `.bip-form-errors` sont volontairement identiques à `design/handoff.md` §4.3.
