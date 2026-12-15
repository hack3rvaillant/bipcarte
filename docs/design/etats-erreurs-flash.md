# États, erreurs et flash — composants partagés (COM-67)

> Auteur : Mila (designer senior). Référence : `design/brand.md`, `design/handoff.md` §4.3 (COM-46/COM-47), ticket COM-67.

## 1. Principe

Un seul langage visuel pour tous les états transverses : vide, chargement,
erreur de formulaire, bandeau d'état, flash et page d'erreur. Les classes sont
préfixées `.bip-` et vivent dans `app/assets/stylesheets/components/states.css`
(chargée automatiquement par Propshaft via `stylesheet_link_tag :app`).

Les variables `--bip-*` proviennent du design system Tailwind v4 (COM-47,
`app/assets/tailwind/application.css`).

## 2. Composants (ViewComponents, règle COM-68/COM-69)

| Composant | Classes | Rôle |
|---|---|---|
| `Ui::FormErrorsComponent` | `.bip-form-errors` | Résumé `role="alert"`, `tabindex="-1"`, focus au chargement (Stimulus `form-errors`, ignoré si l'onglet n'est pas visible), liens vers l'id de chaque champ (`#<param_key>_<attribut>` par défaut, surchargeable par `field_anchors`, `nil` = pas de lien) |
| `Ui::EmptyStateComponent` | composant du design system (COM-46) | Illustration emoji + titre + phrase + action optionnelle — remplace notre ancien composant `COM-67` (doublon supprimé après merge de #26) |
| `Ui::BannerComponent` | `.bip-banner--error/warn/info/success` | Bandeau d'état, `role="alert"` réservé à l'erreur, `role="status"` pour l'avertissement, l'info et le succès |
| `Ui::SkeletonComponent` | `.bip-skeleton`, `--line`, `--title`, `--photo` | Chargement (shimmer CSS, annulé par `prefers-reduced-motion`), `role="status"` |
| `Ui::FlashComponent` | composant du design system (COM-46, `Ui::AlertComponent`) | Flash Rails harmonisé dans les layouts `application` et `admin` ; `role="status"` / `role="alert"` — notre ancien composant `COM-67` (doublon) supprimé |
| `Ui::NetworkBannerComponent` | `.bip-network-banner` | Bandeau hors connexion, masqué par défaut, affiché tant que l'événement `offline` est actif et masqué au retour en ligne (Stimulus `network-banner`, bouton « Réessayer ») |

Utilisation type :

```erb
<%= render Ui::FormErrorsComponent.new(object: option_group,
                                       title: "Le groupe d'options n'a pas pu être enregistré :") %>
<%= render Ui::EmptyStateComponent.new(title: "Aucune table pour le moment",
                                       description: "Créez votre première table…",
                                       icon: "🪑",
                                       action_label: "Créer ma première table",
                                       action_href: new_admin_table_path) %>
<%= render Ui::BannerComponent.new(tone: :error, title: "L'extraction a échoué.", message: "…") %>
```

## 3. Écrans équipés

- **Tables** (`/admin/tables`) : état vide + CTA de création ; le flash n'est
  plus dupliqué dans la vue (le layout admin l'affiche).
- **Carte** (`/admin/menu`) : état vide « Votre carte est vide » + CTA.
- **Options** (`/admin/menu/menu_items/:id/option_groups`) : état vide par plat
  et par groupe, CTA unique.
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
- **Doublons avec la chaîne design** : la PR #26 (COM-46/COM-68) est mergée
  sur `main` ; `design/COM-67-etats-erreurs-flash` a été rebasée dessus et nos
  doublons `empty_state_component.{rb,html.erb}`, `flash_component.{rb,html.erb}`,
  `state_illustration_component.*`, `Admin::FormErrorsComponent` et leurs tests
  ont été supprimés. Les vues (`tables/index`, `menus/show`,
  `option_groups/index`, `admin/errors/not_found`, layouts) utilisent les
  composants `Ui::EmptyStateComponent` et `Ui::FlashComponent` du design
  system. `app/assets/stylesheets/components/states.css` reprend le contenu de
  la PR #36 (COM-48) et n'y ajoute que les classes propres à COM-67
  (`.bip-form-errors`, `.bip-network-banner`, sous-éléments `.bip-banner__*`,
  variantes de squelette, `.bip-toast`) : c'est l'unique feuille `states.css`,
  à conserver telle quelle quand #36 sera mergée.
