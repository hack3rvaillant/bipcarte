require "test_helper"

class SessionTest < ActiveSupport::TestCase
  test "appartient à un utilisateur" do
    session = users(:admin).sessions.create!(ip_address: "127.0.0.1", user_agent: "test")

    assert_equal users(:admin), session.user
  end

  test "refuse une session sans utilisateur" do
    session = Session.new

    assert_not session.valid?
    assert session.errors.of_kind?(:user, :blank)
  end
end
