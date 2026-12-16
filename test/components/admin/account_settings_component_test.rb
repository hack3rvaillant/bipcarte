require "components/component_test_case"

module Admin
  class AccountSettingsComponentTest < ComponentTestCase
    test "affiche les informations du restaurant et le formulaire de suppression" do
      restaurant = Restaurant.new(name: "Kebab du Coin", slug: "kebab-du-coin",
        trial_ends_at: Time.zone.local(2026, 12, 30, 10, 0, 0))
      user = User.new(email_address: "gerant@example.com")

      render_inline(AccountSettingsComponent.new(restaurant: restaurant, user: user,
        action_url: "/admin/account"))

      assert_selector "h1", text: "Mon compte"
      assert_selector "dd", text: "Kebab du Coin"
      assert_selector "dd", text: "kebab-du-coin"
      assert_selector "dd", text: "gerant@example.com"
      assert_selector "p", text: /Essai en cours jusqu'au/
      assert_selector "form[action='/admin/account']" do
        assert_selector "input[name='_method'][value='delete']", visible: :all
        assert_selector "input[name='password'][type='password'][required][autocomplete='current-password']"
        assert_selector "button[type='submit']", text: "Supprimer définitivement mon compte"
      end
    end

    test "sans date de fin d'essai, indique que le compte est actif sans essai" do
      restaurant = Restaurant.new(name: "Pilote", slug: "pilote", trial_ends_at: nil)
      user = User.new(email_address: "pilote@example.com")

      render_inline(AccountSettingsComponent.new(restaurant: restaurant, user: user,
        action_url: "/admin/account"))

      assert_selector "p", text: "Compte actif, sans date de fin d'essai."
      assert_no_selector "p", text: /Essai en cours/
    end
  end
end
