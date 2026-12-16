require "application_system_test_case"

# Aperçu local de la photo sur la fiche plat (Stimulus photo-preview).
class AdminMenuItemsPhotoPreviewJsTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 360, 800 ]

  setup do
    @restaurant = restaurants(:bipcarte)
    @category = @restaurant.categories.create!(name: "Burgers")
  end

  test "choisir une photo affiche un aperçu local et le nom du fichier" do
    ui_sign_in_as_admin
    visit new_admin_menu_item_path(category_id: @category.id)

    assert_text "Aucune photo pour le moment"
    assert_selector "div[data-photo-preview-connected='true']"

    attach_file "Photo", Rails.root.join("test/fixtures/files/plat.jpg")

    assert_text "Photo sélectionnée : plat.jpg"
    assert_selector "img[data-photo-preview-target='preview']"
    assert_no_selector "[data-photo-preview-target='placeholder']"
  end

  private
    def ui_sign_in_as_admin
      visit "/admin/login"
      fill_in "Email", with: users(:admin).email_address
      fill_in "Mot de passe", with: AuthenticationHelper::TEST_PASSWORD
      click_button "Se connecter"
      assert_current_path "/admin"
    end
end
