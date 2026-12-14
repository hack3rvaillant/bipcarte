require "test_helper"

class StyleguideControllerTest < ActionDispatch::IntegrationTest
  test "styleguide is reachable without authentication outside production" do
    get "/styleguide"
    assert_response :success
    assert_includes response.body, "Style guide"
    assert_includes response.body, "Commandez, on vous appelle."
  end

  test "styleguide partials all exist" do
    %w[
      button badge card alert flash empty_state spinner input textarea select checkbox switch
      quantity_stepper bottom_sheet modal tabs topbar price order_number status_pill table
      print_ticket_80mm print_qr_sheet_a4
    ].each do |partial|
      path = Rails.root.join("app/views/shared/ui/_#{partial}.html.erb")
      assert File.exist?(path), "partial manquant : #{path}"
    end
  end

  test "styleguide returns 404 for anonymous visitors in production" do
    with_rails_env("production") do
      get "/styleguide"
      assert_response :not_found
    end
  end

  test "styleguide stays reachable for a signed-in manager in production" do
    sign_in_as
    with_rails_env("production") do
      get "/styleguide"
      assert_response :success
    end
  end

  test "existing screens link the tailwind stylesheet" do
    get "/"
    assert_response :success
    assert_includes response.body, "tailwind"
  end

  private
    def with_rails_env(name)
      original = Rails.method(:env)
      Rails.define_singleton_method(:env) { ActiveSupport::StringInquirer.new(name) }
      yield
    ensure
      Rails.define_singleton_method(:env) { original.call }
    end
end
