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
| `Ui::FormErrorsComponent` | `.bip-form-errors` | Résumé `role="alert"`, `tabindex="-1"`, focus au chargement (Stimulus `form-errors`), liens vers l'id de chaque champ (`#<param_key>_<attribut>`) |
| `Ui::EmptyStateComponent` | `.bip-empty`, `--compact`, `--dark`, `.bip-errorstate` | Illustration + titre + phrase + action optionnelle (lien ≥ 44 px) |
| `Ui::StateIllustrationComponent` | `.bip-empty__illustration` | 5 micro-SVG locaux (`empty_menu`, `empty_table`, `empty_options`, `empty_import`, `error`), `aria-hidden` |
| `Ui::BannerComponent` | `.bip-banner--error/warn/info/success` | Bandeau d'état, `role="alert"` pour erreur/avertissement, `role="status"` sinon |
| `Ui::SkeletonComponent` | `.bip-skeleton`, `--line`, `--title`, `--photo` | Chargement (shimmer CSS, annulé par `prefers-reduced-motion`), `role="status"` |
| `Ui::FlashComponent` | `.bip-flash--notice`, `.bip-flash--alert` | Flash Rails harmonisé dans les layouts `application` et `admin` ; `role="status"` / `role="alert"` |
| `Ui::NetworkBannerComponent` | `.bip-network-banner` | Bandeau hors connexion, masqué par défaut, piloté par Stimulus `network-banner` (événements `online`/`offline`, bouton « Réessayer ») |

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
  `admin/shared/_errors` supprimés).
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
- Rôles : `role="alert"` pour erreurs/avertissements, `role="status"` pour les
  informations et succès ; le flash est aussi dans `aria-live="polite"`.
- Focus visible : contour 3 px braise, offset 2 px sur résumé, liens et boutons.
- Cibles tactiles ≥ 44 px (actions d'état vide, bouton « Réessayer »).
- Le sens n'est jamais porté par la couleur seule (icône + texte).

## 6. Points à arbitrer / suite

- Validation de Théo sur le rendu de la 404 admin (`render` au lieu de
  `head :not_found`) : aucun changement de code HTTP ni de logique de rescue.
- À la fusion de COM-47/COM-73 : `Ui::FlashComponent`, `Ui::EmptyStateComponent`
  et `Ui::AlertComponent` existent dans le design system Tailwind ; conserver
  l'API la plus complète et remplacer les classes `.bip-*` locales par les
  utilitaires Tailwind équivalents. Les noms de classes `.bip-empty`,
  `.bip-banner--*`, `.bip-skeleton`, `.bip-flash` et `.bip-form-errors` sont
  volontairement identiques à `design/handoff.md` §4.3.
