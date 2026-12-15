require "components/component_test_case"

module Admin
  module Tables
    class FormComponentTest < ComponentTestCase
      setup do
        @restaurant = restaurants(:bipcarte)
      end

      test "nouvelle table : champs, aide, action et libellé de création" do
        table = Table.new(restaurant: @restaurant)

        render_inline(FormComponent.new(table: table))

        assert_selector "form[action='/admin/tables']"
        assert_selector "div.form-field label[for='table_label']", text: "Libellé"
        assert_selector "input[name='table[label]'][required][maxlength='60'][autofocus]"
        assert_selector "p.form-hint", text: "Ce libellé apparaît sur l'étiquette imprimée (ex. « Table 7 »)."
        assert_selector "div.form-field.form-field-checkbox input[type='checkbox'][name='table[active]']"
        assert_selector "label[for='table_active']", text: "Table active"
        assert_selector "p.form-hint", text: /Une table inactive disparaît de la planche/
        assert_selector "div.form-actions input[type='submit'][value='Créer la table']"
        assert_selector "div.form-actions a[href='/admin/tables']", text: "Annuler"
      end

      test "table existante : action de mise à jour, valeur et libellé d'enregistrement" do
        table = @restaurant.tables.create!(label: "Table 7", active: true)

        render_inline(FormComponent.new(table: table))

        assert_selector "form[action='/admin/tables/#{table.id}']"
        assert_selector "input[name='table[label]'][value='Table 7']"
        assert_selector "input[type='submit'][value='Enregistrer']"
      end

      test "table invalide : affiche les erreurs avec full_message" do
        table = Table.new(restaurant: @restaurant, label: "")
        table.valid?

        render_inline(FormComponent.new(table: table))

        assert_selector ".bip-form-errors"
        assert_selector ".bip-form-errors li", text: /Libellé doit être rempli\(e\)/
      end
    end
  end
end
