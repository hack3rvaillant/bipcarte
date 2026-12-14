require "test_helper"

class AdminSeedPasswordTest < ActiveSupport::TestCase
  test "en dev/test, retombe sur le défaut documenté quand ADMIN_PASSWORD est absent ou blank" do
    assert_equal "bipcarte-dev-password", AdminSeedPassword.resolve(env: {}, environment: ActiveSupport::StringInquirer.new("development"))
    assert_equal "bipcarte-dev-password", AdminSeedPassword.resolve(env: { "ADMIN_PASSWORD" => "  " }, environment: ActiveSupport::StringInquirer.new("test"))
  end

  test "en dev/test, utilise ADMIN_PASSWORD quand il est fourni" do
    assert_equal "mot-de-passe-dev",
      AdminSeedPassword.resolve(env: { "ADMIN_PASSWORD" => "mot-de-passe-dev" }, environment: ActiveSupport::StringInquirer.new("development"))
  end

  test "hors dev/test, refuse ADMIN_PASSWORD absent ou blank (pas de repli sur le défaut)" do
    %w[staging production].each do |env_name|
      environment = ActiveSupport::StringInquirer.new(env_name)

      assert_raises(RuntimeError) { AdminSeedPassword.resolve(env: {}, environment: environment) }
      assert_raises(RuntimeError) { AdminSeedPassword.resolve(env: { "ADMIN_PASSWORD" => " " }, environment: environment) }
    end
  end

  test "hors dev/test, refuse ADMIN_PASSWORD égal au défaut de dev" do
    assert_raises(RuntimeError) do
      AdminSeedPassword.resolve(env: { "ADMIN_PASSWORD" => "bipcarte-dev-password" },
        environment: ActiveSupport::StringInquirer.new("production"))
    end
  end

  test "refuse un mot de passe de moins de 8 caractères dans tous les environnements" do
    assert_raises(RuntimeError) do
      AdminSeedPassword.resolve(env: { "ADMIN_PASSWORD" => "court" }, environment: ActiveSupport::StringInquirer.new("development"))
    end
    assert_raises(RuntimeError) do
      AdminSeedPassword.resolve(env: { "ADMIN_PASSWORD" => "court" }, environment: ActiveSupport::StringInquirer.new("staging"))
    end
  end

  test "hors dev/test, accepte un ADMIN_PASSWORD explicite valide" do
    assert_equal "secret-de-staging-solide",
      AdminSeedPassword.resolve(env: { "ADMIN_PASSWORD" => "secret-de-staging-solide" },
        environment: ActiveSupport::StringInquirer.new("staging"))
  end
end
