require "test_helper"

class DemoOrdersSeederTest < ActiveSupport::TestCase
  test "enabled? actif en développement par défaut, désactivable explicitement" do
    assert DemoOrdersSeeder.enabled?(env: {}, environment: "development")
    assert_not DemoOrdersSeeder.enabled?(env: { "SEED_DEMO_ORDERS" => "false" }, environment: "development")
    assert_not DemoOrdersSeeder.enabled?(env: {}, environment: "test")
    assert DemoOrdersSeeder.enabled?(env: { "SEED_DEMO_ORDERS" => "true" }, environment: "test")
  end

  test "enabled? refuse la production sans marqueur staging explicite" do
    assert_not DemoOrdersSeeder.enabled?(env: {}, environment: "production")
    assert_not DemoOrdersSeeder.enabled?(env: { "SEED_DEMO_ORDERS" => "true" }, environment: "production")
    assert_not DemoOrdersSeeder.enabled?(
      env: { "SEED_DEMO_ORDERS" => "true", "STAGING_PROTECTED" => "false" }, environment: "production"
    )
    assert DemoOrdersSeeder.enabled?(
      env: { "SEED_DEMO_ORDERS" => "true", "STAGING_PROTECTED" => "true" }, environment: "production"
    )
  end

  test "reset_allowed? réserve la tâche au dev et au staging" do
    assert DemoOrdersSeeder.reset_allowed?(env: {}, environment: "development")
    assert DemoOrdersSeeder.reset_allowed?(env: {}, environment: "test")
    assert_not DemoOrdersSeeder.reset_allowed?(env: {}, environment: "production")
    assert DemoOrdersSeeder.reset_allowed?(
      env: { "STAGING_PROTECTED" => "true" }, environment: "production"
    )
  end
end
