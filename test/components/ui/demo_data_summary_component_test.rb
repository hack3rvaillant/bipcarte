require "components/component_test_case"

module Ui
  class DemoDataSummaryComponentTest < ComponentTestCase
    test "premier clic : affiche les créations et les totaux" do
      summary = DemoRestaurantSeeder::Result.new(
        created_categories: 4, created_menu_items: 10, created_option_groups: 12, created_options: 40,
        created_tables: 4, total_categories: 4, total_menu_items: 10, total_tables: 4
      )

      render_inline(DemoDataSummaryComponent.new(summary: summary))

      assert_selector "[data-demo-data-summary='created']"
      assert_selector "h2", text: "Jeu de données de démo injecté"
      assert_selector "p", text: /Ajouté : 4 catégories, 10 plats et 4 tables\./
      assert_selector "p", text: /Total pour votre restaurant : 4 catégories, 10 plats, 4 tables\./
    end

    test "jeu déjà présent : message clair sans création" do
      summary = DemoRestaurantSeeder::Result.new(
        created_categories: 0, created_menu_items: 0, created_option_groups: 0, created_options: 0,
        created_tables: 0, total_categories: 5, total_menu_items: 12, total_tables: 5
      )

      render_inline(DemoDataSummaryComponent.new(summary: summary))

      assert_selector "[data-demo-data-summary='already_present']"
      assert_selector "h2", text: "Jeu de données de démo déjà présent"
      assert_selector "p", text: /Aucune donnée n'a été ajoutée/
      assert_selector "p", text: /5 catégories, 12 plats et 5 tables/
    end

    test "accepte un hash à clés chaînes (session)" do
      summary = DemoRestaurantSeeder::Result.new(
        created_categories: 0, created_menu_items: 0, created_option_groups: 0, created_options: 0,
        created_tables: 0, total_categories: 4, total_menu_items: 10, total_tables: 4
      ).to_h.stringify_keys

      render_inline(DemoDataSummaryComponent.new(summary: summary))

      assert_selector "[data-demo-data-summary='already_present']"
    end
  end
end
