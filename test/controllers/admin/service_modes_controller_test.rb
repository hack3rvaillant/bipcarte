require "test_helper"

# COM-152 — bascule du mode de service réservée au gérant connecté, scopée sur
# Current.restaurant, effective immédiatement (y compris pour les commandes en cours).
class Admin::ServiceModesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @restaurant = restaurants(:bipcarte)
    @restaurant.update!(service_mode: "comptoir")
    @user = users(:admin)
  end

  test "PATCH /admin/service_mode sans session redirige vers la connexion, sans modifier le mode" do
    patch "/admin/service_mode", params: { service_mode: "service_table" }

    assert_response :redirect
    assert_redirected_to "/admin/login"
    assert_equal "comptoir", @restaurant.reload.service_mode
  end

  test "le gérant connecté bascule vers service_table : effet immédiat et notice" do
    sign_in_as(@user)

    patch "/admin/service_mode", params: { service_mode: "service_table" }

    assert_response :see_other
    assert_redirected_to "/admin"
    assert_equal "service_table", @restaurant.reload.service_mode
    assert_equal I18n.t("bipcarte.flash.admin.service_modes.updated", mode: "Service à table"), flash[:notice]
  end

  test "le gérant connecté rebascule vers comptoir à tout moment" do
    @restaurant.update!(service_mode: "service_table")
    sign_in_as(@user)

    patch "/admin/service_mode", params: { service_mode: "comptoir" }

    assert_response :see_other
    assert_equal "comptoir", @restaurant.reload.service_mode
    assert_equal I18n.t("bipcarte.flash.admin.service_modes.updated", mode: "Enlèvement au comptoir"), flash[:notice]
  end

  test "une valeur de mode inconnue est refusée : le mode reste inchangé" do
    sign_in_as(@user)

    patch "/admin/service_mode", params: { service_mode: "livraison" }

    assert_response :see_other
    assert_redirected_to "/admin"
    assert_equal "comptoir", @restaurant.reload.service_mode
    assert_equal I18n.t("bipcarte.flash.admin.service_modes.invalid"), flash[:alert]
  end

  test "la bascule ne touche que le restaurant du gérant connecté" do
    other = Restaurant.create!(name: "Autre Resto", slug: "autre-mode", service_mode: "comptoir")
    sign_in_as(@user)

    patch "/admin/service_mode", params: { service_mode: "service_table" }

    assert_equal "service_table", @restaurant.reload.service_mode
    assert_equal "comptoir", other.reload.service_mode
  end
end
