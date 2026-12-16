require "test_helper"

# COM-130 (T4) — suppression self-service par le gérant :
# DELETE /admin/account avec confirmation du mot de passe actuel. Suppression
# atomique du restaurant + compte + sessions (mêmes dépendances que la purge),
# déconnexion, redirection landing avec notice. Jamais le restaurant d'un autre.
class Admin::AccountsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @restaurant = restaurants(:bipcarte)
    @user = users(:admin)
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @item = @restaurant.menu_items.create!(category: @category, name: "Kebab",
      price_cents: 850, station: "cuisine")
    @table = @restaurant.tables.create!(label: "Table 1")
    @order = @restaurant.orders.create!(table: @table)
    @round = @order.order_rounds.create!
    @order_item = @round.order_items.create!(menu_item: @item, name_snapshot: "Kebab",
      unit_price_cents: 850, qty: 1, station: "cuisine")
    @event = @order.order_events.create!(to_status: "received")
  end

  test "GET /admin/account affiche la page compte et le formulaire de suppression" do
    sign_in_as(@user)

    get "/admin/account"

    assert_response :success
    assert_select "h1", "Mon compte"
    assert_select "a[href='/admin/account'][aria-current='page']", text: "Compte"
    assert_select "form[action='/admin/account']" do
      assert_select "input[name='_method'][value='delete']"
      assert_select "input[name='password'][type='password'][required]"
      assert_select "button[type='submit']", text: /Supprimer définitivement mon compte/
    end
  end

  test "mot de passe correct : supprime restaurant, compte, sessions et toutes les données, déconnecte et redirige" do
    sign_in_as(@user)
    other = Restaurant.create!(name: "Autre Resto", slug: "autre-suppression")
    other_user = User.create!(restaurant: other, email_address: "autre-suppr@example.com",
      password: "password123")

    assert_difference -> { Restaurant.count } => -1,
                      -> { User.count } => -1,
                      -> { Session.count } => -1,
                      -> { Category.count } => -1,
                      -> { MenuItem.count } => -1,
                      -> { Table.count } => -1,
                      -> { Order.count } => -1,
                      -> { OrderRound.count } => -1,
                      -> { OrderItem.count } => -1,
                      -> { OrderEvent.count } => -1 do
      delete "/admin/account", params: { password: "password123" }
    end

    assert_response :see_other
    assert_redirected_to "/"
    assert_equal I18n.t("bipcarte.flash.admin.accounts.destroyed"), flash[:notice]

    assert Restaurant.exists?(other.id), "le restaurant d'un autre gérant reste intact"
    assert User.exists?(other_user.id)

    # Déconnecté : le cookie de session ne donne plus accès à l'admin.
    get "/admin"
    assert_redirected_to "/admin/login"
  end

  test "mot de passe incorrect : rien n'est supprimé, erreur affichée" do
    sign_in_as(@user)

    assert_no_difference [ "Restaurant.count", "User.count", "Session.count", "Category.count",
      "MenuItem.count", "Table.count", "Order.count", "OrderRound.count", "OrderItem.count",
      "OrderEvent.count" ] do
      delete "/admin/account", params: { password: "mauvais-password" }
    end

    assert_response :unprocessable_entity
    assert_select "[role='alert']", text: /Mot de passe incorrect/
    assert_select "form[action='/admin/account']"

    get "/admin"
    assert_response :success
  end

  test "mot de passe manquant : rien n'est supprimé, erreur affichée" do
    sign_in_as(@user)

    assert_no_difference [ "Restaurant.count", "User.count", "Session.count" ] do
      delete "/admin/account"
    end

    assert_response :unprocessable_entity
    assert_select "[role='alert']", text: /Mot de passe incorrect/
  end

  test "impossible de cibler un autre restaurant : la suppression est scopée sur Current.restaurant" do
    sign_in_as(@user)
    other = Restaurant.create!(name: "Autre Resto", slug: "autre-cible")
    other_user = User.create!(restaurant: other, email_address: "autre-cible@example.com",
      password: "password123")
    other_category = other.categories.create!(name: "Pizzas")

    delete "/admin/account", params: { password: "password123", restaurant_id: other.id, id: other.id }

    assert_response :see_other
    assert_not Restaurant.exists?(@restaurant.id)
    assert_not User.exists?(@user.id)
    assert Restaurant.exists?(other.id), "le restaurant visé par le paramètre reste intact"
    assert User.exists?(other_user.id)
    assert Category.exists?(other_category.id)
  end

  test "CSRF actif : DELETE /admin/account sans jeton est refusé et ne supprime rien" do
    sign_in_as(@user)
    previous = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true

    assert_no_difference [ "Restaurant.count", "User.count", "Session.count" ] do
      delete "/admin/account", params: { password: "password123" }
    end
    assert_response :unprocessable_entity
  ensure
    ActionController::Base.allow_forgery_protection = previous
  end
end
