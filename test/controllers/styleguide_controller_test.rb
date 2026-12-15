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
    files = Dir[Rails.root.join("app/components/ui/*_component.rb")].sort
    assert_not_empty files

    files.each do |file|
      name = File.basename(file, "_component.rb").camelize
      klass = "Ui::#{name}Component".safe_constantize
      assert klass, "composant manquant : Ui::#{name}Component"
      template = file.sub(/\.rb\z/, ".html.erb")
      assert File.exist?(template), "template manquant : #{template}"
    end
    refute Dir.exist?(Rails.root.join("app/views/shared/ui")), "les partials shared/ui doivent avoir été supprimés"
  end

  test "aucun écran ni test n'appelle encore un partial shared/ui" do
    pattern = /render\s*\(?\s*["']shared\/ui\//
    offenders = Dir[Rails.root.join("{app,test}/**/*.{rb,erb}")].select { |file| File.read(file).match?(pattern) }

    assert_empty offenders, "appels render \"shared/ui/...\" restants : #{offenders.join(', ')}"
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
    # La landing (« / ») a son propre layout `landing` ; les écrans de l'app
    # (cuisine, display, carte client, admin) utilisent le layout application.
    get "/display"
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
