# Vues et ViewComponents — convention d'architecture

> Décision board du 14/12/2026 (COM-68) : les partials réutilisables deviennent des
> **ViewComponents** (gem `view_component` 4.25, LTS). Stack inchangée : Rails 8, ERB,
> Hotwire (Turbo + Stimulus), TailwindCSS v4 via `tailwindcss-rails` (COM-47),
> Propshaft, Importmap, **aucune chaîne Node**.

## 1. Où va quoi

| Type | Emplacement | Exemple |
|---|---|---|
| Composant du design system | `app/components/ui/<nom>_component.rb` + `<nom>_component.html.erb` | `Ui::ButtonComponent` |
| Composant métier réutilisable | `app/components/<domaine>/<nom>_component.rb` + template frère | `Kitchen::OrderCardComponent` |
| Test unitaire de composant | `test/components/<chemin>/<nom>_component_test.rb` | `test/components/ui/button_component_test.rb` |
| Fragment purement local, sans logique, propre à un seul écran | partial `app/views/<écran>/_<fragment>.html.erb` | `admin/menus/_header.html.erb` |

**Quand faire un composant plutôt qu'un partial** : dès qu'un fragment est réutilisé
à plus d'un endroit, porte de la logique ou des états (variantes, disabled, loading,
statut…), ou mérite des tests unitaires isolés. On garde un partial **uniquement** pour
un fragment de mise en page propre à un seul écran, sans logique ni réutilisation.

## 2. Convention de nommage et d'écriture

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

## 3. Tester un composant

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

## 4. Migrer un partial vers un composant

1. Créer `app/components/...` + template sidecar, en copiant à l'identique le markup et
   les classes du partial.
2. Écrire `test/components/...` (rouge → vert).
3. Remplacer **tous** les appels `render "chemin/partial", ...` par
   `render XxxComponent.new(...)` (vérifier avec `grep -rn 'chemin/partial' app test`).
4. Supprimer le partial dans le même commit — pas de doublon maintenu.
5. Mettre à jour le style guide (`/styleguide`) et le test `styleguide_controller_test`
   qui liste les partials du design system.

**Coexistence pendant la migration** : tant qu'un partial a encore des appelants sur
une branche en vol, il reste en place. Interdit de le supprimer dans une PR qui ne
migre pas tous ses appelants. Les branches en cours (COM-24/26/34/43/48…) ne sont pas
percutées : chaque lot de migration est un ticket dédié, mergé après les leurs.

## 5. Inventaire et décisions (COM-68)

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
- Les fragments propres à un seul écran sans logique (en-têtes de page, blocs de texte
  statiques des vues `admin/*/index|show`, `customer/*`, `home/*`) restent des partials
  ou du markup inline dans la vue.

## 6. Configuration

- `Gemfile` : `gem "view_component", "~> 4.25"`.
- `test/components/component_test_case.rb` : `require "view_component/test_helpers"` +
  `include ViewComponent::TestHelpers` dans `ComponentTestCase` (base des tests de
  composants uniquement, pour ne pas casser les tests système).
- Pas d'initializer : la config par défaut de ViewComponent 4.25 suffit (pas de
  previews, instrumentation désactivée, composants dans `app/components`). Aucun impact
  Docker/Kamal (gem Ruby pure, ni Node ni asset).
