# Vues et ViewComponents — convention d'architecture

> Décision board du 14/12/2026 (COM-68 / COM-69) : les partials réutilisables deviennent des
> **ViewComponents** (gem `view_component` 4.25, LTS). Stack inchangée : Rails 8, ERB,
> Hotwire (Turbo + Stimulus), TailwindCSS v4 via `tailwindcss-rails` (COM-47),
> Propshaft, Importmap, **aucune chaîne Node**.
>
> **Règle non négociable (COM-69)** : toute nouvelle UI est un **ViewComponent**
> (`app/components/ui/<nom>_component.rb`), **jamais un partial**.
> La règle bloquante `Bipcarte/NoViewPartials` (severity `error`) fait échouer
> `bin/lint-views`, `bin/rubocop`, le commit, `bin/ci` et la CI si un partial est rendu.
>
> **Deux volets, même règle, même message** :
> - `bin/rubocop` → cop `Bipcarte/NoViewPartials` sur les fichiers **Ruby**
>   (`app/helpers`, `app/controllers`, `app/components/**/*.rb`) ;
> - `bin/lint-views` → linter dédié `lib/bipcarte/no_view_partials_linter.rb`
>   sur les **vues ERB** + helpers/contrôleurs (`app/views`, `app/components`, `app/helpers`, `app/controllers`).
>   **RuboCop ne parse pas les `.erb` : `bin/rubocop` ne vérifie PAS les vues. Seule
>   `bin/lint-views` fait foi pour les `.erb`** (elle lit aussi les exclusions `Exclude`
>   de `.rubocop.yml`).

## 1. Où va quoi

| Type | Emplacement | Exemple |
|---|---|---|
| Composant du design system | `app/components/ui/<nom>_component.rb` + `<nom>_component.html.erb` | `Ui::ButtonComponent` |
| Composant métier réutilisable | `app/components/<domaine>/<nom>_component.rb` + template frère | `Kitchen::OrderCardComponent` |
| Test unitaire de composant | `test/components/<chemin>/<nom>_component_test.rb` | `test/components/ui/button_component_test.rb` |
| Fragment purement local, sans logique, propre à un seul écran | markup inline dans la vue (pas de nouveau partial ; les partials legacy restants sont listés en `Exclude` dans `.rubocop.yml`) | `app/views/home/index.html.erb` |

**Aucune nouvelle exception partial** : même un fragment propre à un seul écran sans logique
reste du markup inline dans la vue, ou devient un ViewComponent s'il est réutilisé, porte
de la logique ou des états (variantes, disabled, loading, statut…) ou mérite des tests
unitaires isolés.

## 2. La règle Bipcarte/NoViewPartials

- Interdit dans `app/views/**/*.erb`, `app/components/**/*.erb`, `app/helpers/**/*.rb` et
  `app/controllers/**/*.rb` :
  - `render "chemin/partial"` / `render("chemin/partial", …)` / `render 'form'`
  - `render partial: "…"`, `render partial: "…", locals: { … }`
  - `render partial: "…", collection: …`, `render collection: …`
  - `render @collection` / `render @record` (rendu implicite de partial)
- Autorisé :
  - `render Ui::ButtonComponent.new(label: "…", href: "…")`
  - `render SomeComponent.new(…)`
  - `render component_instance` (variable Ruby qui porte un composant)
  - `yield`, `content_for`, `tag`, `content_tag`
  - le HTML statique des layouts (`app/views/layouts/*.erb`) — mais **pas** de partial
    rendu depuis un layout.
- **Contrôleurs** : `render "home/index"` (template complet), `render :new`,
  `render layout: "ticket"` et `render json: …` sont autorisés. Sont refusés
  `render partial:`, `render collection:` et `render @collection`.
- **Clés de hash reconnues comme partial** (ERB, helpers, composants) :
  `partial`, `collection`, `locals`, `as`, `object` et `layout`
  (`render layout: "x"` depuis une vue est traité comme un partial) ; les autres
  clés (`json:`, `plain:`, `status:`…) ne sont pas signalées.
- **Pas d'exception mailers** : les vues de mailers (`app/views/<mailer>/*.erb`, y
  compris `.text.erb`) suivent la même règle (un ViewComponent peut produire le corps
  du mail).

Le cop RuboCop maison `Bipcarte/NoViewPartials` (AST `on_send`, `RESTRICT_ON_SEND = %i[render]`)
bloque les fichiers Ruby (helpers, contrôleurs) avec la severity `error`.
**RuboCop ne parse pas les `.erb` : `bin/rubocop` ne vérifie donc pas les vues ; seule
`bin/lint-views` fait foi pour les ERB** (elle lit `Include`/`Exclude` depuis `.rubocop.yml`).
Les deux volets partagent la même règle et le même message.

## Message d'erreur bloquant

Le linter affiche le message ci-dessous, avec le chemin et la ligne :

```
app/views/kitchen/index.html.erb:24:9: Bipcarte/NoViewPartials: Partial interdit : utilisez un ViewComponent (app/components/ui/<nom>_component.rb) et appelez render Ui::<Nom>Component.new(...). Voir docs/architecture/vues-viewcomponents.md (COM-68). Si le composant n'existe pas encore, créez-le avec son test unitaire (render_inline).
  24 | <%= render "kitchen/orders/board", orders: @orders %>
```

Si le composant n'existe pas encore : **le créer avec son test** dans la même PR.
Aucun plafond de couverture ne doit baisser (SimpleCov, voir `QUALITE.md`).

## Exclusions legacy (liste strictement décroissante)

Les partials existants avant COM-68/COM-69 sont listés dans `.rubocop.yml`
(section `Bipcarte/NoViewPartials`, clé `Exclude`) avec un TODO. Ils sont convertis
par les tickets de migration Nora/Mila (COM-68 et suivants). **Toute nouvelle
exclusion est interdite sans validation écrite de Théo (CTO).** Un test
(`test/lib/bipcarte/no_view_partials_linter_test.rb`) échoue si une entrée `Exclude`
pointe encore sur un fichier inexistant : la liste ne peut que **décroître**.

## Commandes

```bash
bin/lint-views                # vérifie app/views (ERB), app/components, app/helpers, app/controllers
bin/lint-views app/views/foo  # cible un fichier ou un dossier (exclusions legacy appliquées)
bin/lint-views --help
bin/rubocop                   # cop Bipcarte/NoViewPartials sur les fichiers Ruby (pas les .erb)
```

- Le hook overcommit `LintViews` (pre-commit) et la CI (job `lint`) appellent `bin/lint-views`.
- `bin/ci` inclut l'étape `Style: Vues (ViewComponents)`.
- Tests : `test/lib/bipcarte/no_view_partials_linter_test.rb` (linter + config YAML)
  et `test/lib/rubocop/cop/bipcarte/no_view_partials_cop_test.rb` (cop RuboCop).

## 3. Convention de nommage et d'écriture

- Classe Ruby `Ui::ButtonComponent` dans `app/components/ui/button_component.rb`,
  template sidecar **à plat** dans le même dossier : `app/components/ui/button_component.html.erb`.
  Pas de sous-dossier `button_component/`.
- **API explicite** : arguments nommés (`def initialize(label:, variant: :primary, ...)`),
  pas de `local_assigns`, pas de hash fourre-tout pour les arguments d'un composant.
  Exception documentée : `Ui::TabsComponent` accepte une liste d'onglets sous forme de
  paires `[label, href]` ou de Hash `{ label:, href:, active: }`.
  Une variante, une taille ou une tonalité inconnue **retombe sur la valeur par défaut**
  (`VARIANTS.fetch(variant, VARIANTS[:primary])`, `TONES.fetch(tone, TONES[:neutral])`,
  `SIZES.fetch(size, SIZES[:md])`) : repli silencieux, pas d'exception `ArgumentError`.
- **Pas de logique métier** dans un composant (ni requête SQL, ni règle de commande) :
  il reçoit des valeurs déjà calculées (`order`, `label`, `status`…). Les helpers de
  formatage restent dans `app/helpers` ou dans le modèle.
- **Pas de HTML concaténé en Ruby** : le markup vit dans le template ERB sidecar ;
  `call` est réservé aux composants sans template. `html_safe`/`raw` restent interdits
  (cop maison `Bipcarte/NoUnsafeHtml`). Seule exception : injection d'un HTML généré
  côté serveur de façon fiable (ex. SVG `TableQrCode` dans `PrintQrSheetA4Component`),
  dans le template ERB et avec un commentaire de provenance explicite — jamais sur une
  donnée saisie par l'utilisateur.
- **Mêmes noms et mêmes classes Tailwind que le design system COM-47** : la conversion
  d'un partial `shared/ui/_button.html.erb` en `Ui::ButtonComponent` conserve
  strictement les mêmes variantes (`primary`, `secondary`, `ghost`, `danger`), tailles
  et classes `.bip-*` / utilitaires Tailwind. Le rendu doit être identique.
- Contenu arbitraire passé par le **bloc** du composant (`render Ui::CardComponent.new { ... }`),
  rendu dans le template par `<%= content %>`. Aucun composant n'utilise pour l'instant
  de slot `renders_one` / `renders_many` ; en introduire un est possible mais doit être
  documenté et testé.
- Aucun JS bundlé : les data-attributes Stimulus (`data-controller`, `data-action`)
  sont passés par `**html_attributes` / `data:`.
- Accessibilité : conserver les attributs `aria-*`, `role`, `disabled` des partials
  d'origine ; un composant interactif sans nom accessible est un bug.

## 4. Tester un composant

`test/components/component_test_case.rb` définit `ComponentTestCase`, qui inclut
`ViewComponent::TestHelpers` : `render_inline` et les matchers Capybara
(`assert_selector`, `assert_text`, `refute_selector`…) y sont disponibles.
Les tests de composants héritent de `ComponentTestCase` — **ne pas** inclure
`ViewComponent::TestHelpers` dans `ActiveSupport::TestCase` : son `#page` redéfinit
celui des tests système et casse toute la suite `test/system/`. Le test de socle
(`test/components/view_component_setup_test.rb`) verrouille cette séparation avec
`refute ActiveSupport::TestCase.include?(ViewComponent::TestHelpers)`.

```ruby
require "components/component_test_case"

class Ui::ButtonComponentTest < ComponentTestCase
  test "primary rend un bouton avec le libellé" do
    render_inline(Ui::ButtonComponent.new(label: "Valider"))

    assert_selector "button.bg-primary", text: "Valider"
  end

  test "disabled désactive le bouton" do
    render_inline(Ui::ButtonComponent.new(label: "Valider", disabled: true))

    assert_selector "button[disabled]"
  end
end
```

Règles :
- **un test par variante/état** (primary/secondary/ghost/danger, disabled, loading,
  badge par statut, etc.) et un test de l'argument `class:`/`data:` si exposé ;
- tester le **comportement HTML** (sélecteurs, attributs, textes), pas la chaîne
  d'implémentation ;
- SimpleCov suit `app/**/*.rb` : chaque composant doit être couvert par ses tests
  (seuils 90 % lignes / 60 % branches, cliquet `refuse_coverage_drop`) ;
- la vérification du rendu des pages réelles reste faite par les tests contrôleur /
  système existants (non-régression) + `/styleguide` pour le design system.

## 5. Migrer un partial vers un composant

1. Créer `app/components/...` + template sidecar, en copiant à l'identique le markup et
   les classes du partial.
2. Écrire `test/components/...` (rouge → vert).
3. Remplacer **tous** les appels `render "chemin/partial", ...` par
   `render XxxComponent.new(...)` (vérifier avec `grep -rn 'chemin/partial' app test`).
4. Supprimer le partial dans le même commit — pas de doublon maintenu — et retirer son
   entrée de `Exclude` dans `.rubocop.yml`.
5. Mettre à jour le style guide (`/styleguide`) et le test `styleguide_controller_test`
   qui liste les partials du design system.

**Coexistence pendant la migration** : tant qu'un partial a encore des appelants sur
une branche en vol, il reste en place. Interdit de le supprimer dans une PR qui ne
migre pas tous ses appelants. Les branches en cours (COM-24/26/34/43/48…) ne sont pas
percutées : chaque lot de migration est un ticket dédié, mergé après les leurs.

## 6. Inventaire et décisions (COM-68)

### Design system (`app/views/shared/ui/_*`, livrés par COM-47) → `Ui::*Component`

| Partial | Composant | Test |
|---|---|---|
| `_button` | `Ui::ButtonComponent` | `test/components/ui/button_component_test.rb` |
| `_badge` | `Ui::BadgeComponent` | `badge_component_test.rb` |
| `_card` | `Ui::CardComponent` | `card_component_test.rb` |
| `_alert` | `Ui::AlertComponent` | `alert_component_test.rb` |
| `_flash` | `Ui::FlashComponent` | `flash_component_test.rb` |
| `_empty_state` | `Ui::EmptyStateComponent` | `empty_state_component_test.rb` |
| `_spinner` | `Ui::SpinnerComponent` | `spinner_component_test.rb` |
| `_input` | `Ui::InputComponent` | `input_component_test.rb` |
| `_textarea` | `Ui::TextareaComponent` | `textarea_component_test.rb` |
| `_select` | `Ui::SelectComponent` | `select_component_test.rb` |
| `_checkbox` | `Ui::CheckboxComponent` | `checkbox_component_test.rb` |
| `_switch` | `Ui::SwitchComponent` | `switch_component_test.rb` |
| `_quantity_stepper` | `Ui::QuantityStepperComponent` | `quantity_stepper_component_test.rb` |
| `_bottom_sheet` | `Ui::BottomSheetComponent` | `bottom_sheet_component_test.rb` |
| `_modal` | `Ui::ModalComponent` | `modal_component_test.rb` |
| `_tabs` | `Ui::TabsComponent` | `tabs_component_test.rb` |
| `_topbar` | `Ui::TopbarComponent` | `topbar_component_test.rb` |
| `_price` | `Ui::PriceComponent` | `price_component_test.rb` |
| `_order_number` | `Ui::OrderNumberComponent` | `order_number_component_test.rb` |
| `_status_pill` | `Ui::StatusPillComponent` | `status_pill_component_test.rb` |
| `_table` | `Ui::TableComponent` | `table_component_test.rb` |
| `_print_ticket_80mm` | `Ui::PrintTicketComponent` | `print_ticket_component_test.rb` |
| `_print_qr_sheet_a4` | `Ui::PrintQrSheetA4Component` | `print_qr_sheet_a4_component_test.rb` |

### Partials métier → composants (migration déléguée, lot par lot)

| Partial actuel | Composant cible | Motif |
|---|---|---|
| `admin/shared/_errors` | `Admin::FormErrorsComponent` | réutilisé par 5 formulaires, logique d'états |
| `admin/menu_imports/_import_state` | `Admin::MenuImportStateComponent` | états de suivi d'import, réutilisable |
| `kitchen/orders/_card` | `Kitchen::OrderCardComponent` | carte de commande réutilisée en collection, statuts |
| `kitchen/orders/_board` | `Kitchen::BoardComponent` | tableau KDS multi-colonnes, slots |
| `display/_ready_orders` | `Display::ReadyOrdersComponent` | liste d'états, testable |
| `customer/orders/_status` | `Customer::OrderStatusComponent` | logique de statut client, réutilisé |
| `admin/{categories,menu_items,tables,options,option_groups}/_form` | `Admin::<Ressource>::FormComponent` | formulaires new/edit partagés, erreurs |

### Ce qui reste en partial (et pourquoi)

- Aucun partial du design system ne reste : tous ont un intérêt de réutilisation et de
  test unitaire.
- Les fragments propres à un seul écran sans logique sont du markup inline dans la vue
  (pas de nouveau partial). Les partials legacy encore présents sont listés dans
  `Exclude` de `.rubocop.yml` et migrés par tickets dédiés.

## 7. Configuration

- `Gemfile` : `gem "view_component", "~> 4.25"`.
- `test/components/component_test_case.rb` : `require "view_component/test_helpers"` +
  `include ViewComponent::TestHelpers` dans `ComponentTestCase` (base des tests de
  composants uniquement, pour ne pas casser les tests système).
- Pas d'initializer : la config par défaut de ViewComponent 4.25 suffit (pas de
  previews, instrumentation désactivée, composants dans `app/components`). Aucun impact
  Docker/Kamal (gem Ruby pure, ni Node ni asset).
