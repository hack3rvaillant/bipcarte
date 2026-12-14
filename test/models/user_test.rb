require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "normalise l'adresse email (espaces et majuscules)" do
    user = User.create!(email_address: "  Nouveau@BipCarte.FR ", password: "password123")

    assert_equal "nouveau@bipcarte.fr", user.email_address
  end

  test "refuse une adresse email en double" do
    User.create!(email_address: "unique@bipcarte.fr", password: "password123")

    duplicate = User.new(email_address: "UNIQUE@bipcarte.fr", password: "password123")

    assert_not duplicate.valid?
    assert duplicate.errors.of_kind?(:email_address, :taken)
  end

  test "exige un mot de passe d'au moins 8 caractères" do
    user = User.new(email_address: "court@bipcarte.fr", password: "court")

    assert_not user.valid?
    assert user.errors.of_kind?(:password, :too_short)
  end

  test "authentifie avec le bon mot de passe et rejette le mauvais" do
    user = User.create!(email_address: "auth@bipcarte.fr", password: "password123")

    assert user.authenticate("password123")
    assert_not user.authenticate("mauvais-password")
  end

  test "détruit ses sessions quand l'utilisateur est supprimé" do
    user = User.create!(email_address: "sessions@bipcarte.fr", password: "password123")
    user.sessions.create!

    assert_difference "Session.count", -1 do
      user.destroy
    end
  end
end
