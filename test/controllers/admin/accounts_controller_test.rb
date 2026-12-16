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

  # COM-148 (1) : la confirmation du mot de passe est rate-limitée par la
  # politique :admin_account_delete (5 tentatives / 15 min / utilisateur).
  test "mot de passe : 5 tentatives puis 429 + Retry-After, même le bon mot de passe est refusé" do
    sign_in_as(@user)
    policy = RateLimit::Policies.fetch(:admin_account_delete)

    policy.to.times do
      delete "/admin/account", params: { password: "mauvais-password" }
      assert_response :unprocessable_entity
    end

    assert_no_difference [ "Restaurant.count", "User.count", "Session.count" ] do
      delete "/admin/account", params: { password: "password123" }
    end

    assert_response :too_many_requests
    retry_after = response.headers["Retry-After"]
    assert retry_after.present?, "Retry-After attendu sur le 429"
    assert_operator retry_after.to_i, :>, 0
    assert_operator retry_after.to_i, :<=, policy.within
    assert_select "main[role='alert'] p", text: I18n.t("bipcarte.rate_limit.admin_account_delete")
    assert_not_includes response.body, "Mot de passe incorrect"

    # Le compteur est propre à l'utilisateur : la session admin reste valide.
    get "/admin"
    assert_response :success
  end

  test "rate-limit de suppression : le compteur est isolé par utilisateur" do
    sign_in_as(@user)
    policy = RateLimit::Policies.fetch(:admin_account_delete)
    policy.to.times { delete "/admin/account", params: { password: "mauvais-password" } }
    delete "/admin/account", params: { password: "mauvais-password" }
    assert_response :too_many_requests

    other = Restaurant.create!(name: "Autre Resto", slug: "autre-rate-limit")
    other_user = User.create!(restaurant: other, email_address: "autre-rate@example.com",
      password: "password123")
    sign_in_as(other_user)

    delete "/admin/account", params: { password: "password123" }

    assert_response :see_other
    assert_not Restaurant.exists?(other.id)
  end

  # COM-148 (1) : store indisponible ⇒ 503 générique fail-closed (aucune
  # suppression, aucune vérification de mot de passe silencieuse).
  test "rate-limit de suppression : store indisponible ⇒ 503 fail-closed, rien n'est supprimé" do
    sign_in_as(@user)
    failing_store = FailingIncrementStore.new("rate_limit:admin_account_delete:")
    original_cache = Rails.cache
    Rails.cache = failing_store

    begin
      assert_no_difference [ "Restaurant.count", "User.count", "Session.count" ] do
        delete "/admin/account", params: { password: "password123" }
      end
    ensure
      Rails.cache = original_cache
    end

    assert_response :service_unavailable
    assert_includes response.body, I18n.t("bipcarte.rate_limit.service_unavailable.message")
    get "/admin"
    assert_response :success
  end

  # COM-148 (2) : une contrainte restrict_with_error qui fait lever
  # ActiveRecord::RecordNotDestroyed (RestaurantPurge#call) ⇒ 422 + flash
  # générique (jamais de 500), la purge étant transactionnelle rien n'est parti.
  test "RecordNotDestroyed : 422 + flash générique, aucune donnée supprimée" do
    sign_in_as(@user)

    original = RestaurantPurge.instance_method(:call)
    RestaurantPurge.define_method(:call) do
      raise ActiveRecord::RecordNotDestroyed, "restaurant introuvable pour suppression"
    end

    begin
      assert_no_difference [ "Restaurant.count", "User.count", "Session.count" ] do
        delete "/admin/account", params: { password: "password123" }
      end
    ensure
      RestaurantPurge.define_method(:call, original)
    end

    assert_response :unprocessable_entity
    assert_equal I18n.t("bipcarte.flash.admin.accounts.destroy_failed"), flash[:alert]
    assert_select "[role='alert']", text: /Suppression impossible/
    assert_select "form[action='/admin/account']"
    assert_not_includes response.body, "restaurant introuvable pour suppression"

    get "/admin"
    assert_response :success
  end

  # Store memory_store dont l'incrémentation échoue pour les clés d'un préfixe
  # donné (simule Solid Cache indisponible pour la politique de suppression).
  class FailingIncrementStore
    def initialize(prefix)
      @prefix = prefix
      @backing = ActiveSupport::Cache::MemoryStore.new
    end

    def increment(key, amount = 1, **options)
      return nil if key.to_s.start_with?(@prefix)

      @backing.increment(key, amount, **options)
    end

    def read(key) = @backing.read(key)
    def write(key, value, **options) = @backing.write(key, value, **options)
    def delete(key) = @backing.delete(key)
    def clear = @backing.clear
  end
end
