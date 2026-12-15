require "test_helper"

class RegistrationTest < ActiveSupport::TestCase
  def valid_attributes(overrides = {})
    {
      restaurant_name: "Kebab du Coin",
      email_address: "gerant@example.com",
      password: "password123",
      password_confirmation: "password123"
    }.merge(overrides)
  end

  test "crée atomiquement restaurant + gérant, essai de 14 jours et slug dérivé du nom" do
    travel_to Time.utc(2026, 12, 16, 10, 0, 0) do
      registration = Registration.new(valid_attributes(email_address: "  Gerant@Example.COM "))

      assert_difference -> { Restaurant.count } => 1, -> { User.count } => 1 do
        assert registration.save
      end

      assert_equal "kebab-du-coin", registration.restaurant.slug
      assert_equal "gerant@example.com", registration.restaurant.users.first.email_address
      assert_equal registration.user.id, registration.restaurant.users.first.id
      assert_in_delta Time.current + 14.days, registration.restaurant.trial_ends_at, 1.second
      assert registration.user.authenticate("password123")
    end
  end

  test "slug unique en cas de collision : suffixe numérique, jamais de 500" do
    Restaurant.create!(name: "Kebab du Coin", slug: "kebab-du-coin")

    second = Registration.new(valid_attributes(email_address: "deux@example.com"))
    assert second.save
    assert_equal "kebab-du-coin-2", second.restaurant.slug

    third = Registration.new(valid_attributes(email_address: "trois@example.com"))
    assert third.save
    assert_equal "kebab-du-coin-3", third.restaurant.slug
  end

  test "email déjà utilisé : erreur de validation, aucun restaurant ni utilisateur créé" do
    existing = users(:admin)
    original_digest = existing.password_digest

    registration = Registration.new(valid_attributes(email_address: "  ADMIN@BipCarte.FR "))

    assert_no_difference [ "Restaurant.count", "User.count", "Session.count" ] do
      assert_not registration.save
    end
    assert registration.errors.of_kind?(:email_address, :taken)
    assert_equal original_digest, existing.reload.password_digest
  end

  test "nom vide : erreur, rollback, aucun enregistrement" do
    registration = Registration.new(valid_attributes(restaurant_name: ""))

    assert_no_difference [ "Restaurant.count", "User.count" ] do
      assert_not registration.save
    end
    assert registration.errors.of_kind?(:restaurant_name, :blank)
  end

  test "mot de passe trop court : erreur, rollback" do
    registration = Registration.new(valid_attributes(password: "court", password_confirmation: "court"))

    assert_no_difference [ "Restaurant.count", "User.count" ] do
      assert_not registration.save
    end
    assert registration.errors.of_kind?(:password, :too_short)
  end

  test "confirmation différente : erreur, rollback" do
    registration = Registration.new(valid_attributes(password_confirmation: "autre-password"))

    assert_no_difference [ "Restaurant.count", "User.count" ] do
      assert_not registration.save
    end
    assert registration.errors.of_kind?(:password_confirmation, :confirmation)
  end

  test "email vide : erreur, rollback" do
    registration = Registration.new(valid_attributes(email_address: "   "))

    assert_no_difference [ "Restaurant.count", "User.count" ] do
      assert_not registration.save
    end
    assert registration.errors.of_kind?(:email_address, :blank)
  end
end
