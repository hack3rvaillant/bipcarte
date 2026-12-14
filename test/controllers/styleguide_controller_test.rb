require "test_helper"

class StyleguideControllerTest < ActionDispatch::IntegrationTest
  test "styleguide is reachable without authentication outside production" do
    get "/styleguide"
    assert_response :success
    assert_includes response.body, "Style guide"
    assert_includes response.body, "Commandez, on vous appelle."
  end

  test "styleguide renders form controls with real attributes, not Ruby hashes" do
    get "/styleguide"
    assert_response :success
    assert_select "input[name='dish_name'][type='text']"
    assert_select "input[type='checkbox'][name='accept_terms']"
    assert_select "input[type='number'][name='quantity']"
    assert_no_match(/\{type: "/, response.body)
  end

  test "styleguide renders dialog previews opened via the open attribute" do
    get "/styleguide"
    assert_response :success
    assert_select "dialog[open]"
  end

  test "styleguide components all exist" do
    %w[
      Button Badge Card Alert Flash EmptyState Spinner Input Textarea Select Checkbox Switch
      QuantityStepper BottomSheet Modal Tabs Topbar Price OrderNumber StatusPill Table
      PrintTicket PrintQrSheetA4
    ].each do |name|
      klass = "Ui::#{name}Component".safe_constantize
      assert klass, "composant manquant : Ui::#{name}Component"
      template = Rails.root.join("app/components/ui/#{name.underscore}_component.html.erb")
      assert File.exist?(template), "template manquant : #{template}"
    end
    refute Dir.exist?(Rails.root.join("app/views/shared/ui")), "les partials shared/ui doivent avoir été supprimés"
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

  test "existing screens link the compiled tailwind stylesheet" do
    get "/"
    assert_response :success
    assert_select "link[rel='stylesheet'][href^='/assets/tailwind-']"
  end

  private
    def with_rails_env(name)
      original = Rails.env
      Rails.env = name
      yield
    ensure
      Rails.env = original
    end
end
