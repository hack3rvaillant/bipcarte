require "test_helper"

# Garde i18n de la landing (COM-100) : les textes affichés de app/views/home/index.html.erb
# sont lus dans config/locales/fr-FR.yml (bipcarte.home.*), sans changement visible.
class I18nLandingTextsTest < ActionDispatch::IntegrationTest
  TITLE = "Bipcarte — Commande à table par QR code, sans borne ni app"

  test "clés i18n de la landing : titre, meta et hero" do
    get "/"

    assert_response :success
    assert_select "title", I18n.t("bipcarte.home.meta.title")
    assert_equal TITLE, I18n.t("bipcarte.home.meta.title")
    assert_select "meta[name='description'][content=?]", I18n.t("bipcarte.home.meta.description")
    assert_body_has I18n.t("bipcarte.home.hero.title")
    assert_body_has I18n.t("bipcarte.home.hero.cta_demo")
    assert_body_has I18n.t("bipcarte.home.hero.cta_how_it_works")
  end

  test "chaque section majeure de la landing a son titre et son texte en i18n" do
    get "/"

    assertions = {
      "bipcarte.home.problem.title" => "h2",
      "bipcarte.home.steps.title" => "h2",
      "bipcarte.home.steps.cta" => "a",
      "bipcarte.home.features.title" => "h2",
      "bipcarte.home.compatibility.title" => "h2",
      "bipcarte.home.audience.title" => "h2",
      "bipcarte.home.pilot_offer.title" => "h2",
      "bipcarte.home.faq.title" => "h2",
      "bipcarte.home.demo.title" => "h2"
    }

    assertions.each do |key, selector|
      value = I18n.t(key)
      assert value.present?, "Clé i18n vide : #{key}"
      assert_select selector, text: value
    end

    assert_select "input[type='submit']" do |inputs|
      assert_equal I18n.t("bipcarte.home.demo.form.submit"), inputs.first["value"]
    end
  end

  test "les 12 fonctionnalités et 10 FAQ sont en i18n" do
    get "/"

    (1..12).each do |index|
      assert_select "#fonctionnalites h3", text: I18n.t("bipcarte.home.features.items.item_#{index}.title")
      key = "bipcarte.home.features.items.item_#{index}.body_html"
      key = "bipcarte.home.features.items.item_#{index}.body" unless I18n.exists?(key)
      assert_body_has I18n.t(key), html: key.end_with?("_html")
    end

    (1..10).each do |index|
      assert_select "#faq summary", text: I18n.t("bipcarte.home.faq.items.q#{index}.question")
      answer = I18n.t("bipcarte.home.faq.items.q#{index}.answer_html")
      assert_body_has answer.split("%{mentions_legales}").first, html: true
    end
  end

  test "les libellés et textes d'aide du formulaire de démo sont en i18n" do
    get "/"

    assert_select "label[for='demo_request_restaurant_name']", text: DemoRequest.human_attribute_name(:restaurant_name)
    assert_select "label[for='demo_request_city']", text: DemoRequest.human_attribute_name(:city)
    assert_select "label[for='demo_request_contact']", text: DemoRequest.human_attribute_name(:contact)
    assert_select "label[for='demo_request_message']", text: I18n.t("bipcarte.home.demo.form.message_label")
    assert_select "input[type='submit']" do |inputs|
      assert_equal I18n.t("bipcarte.home.demo.form.submit"), inputs.first["value"]
    end
    assert_select "input[data-turbo-submits-with=?]", I18n.t("bipcarte.home.demo.form.submitting")
    assert_body_has I18n.t("bipcarte.home.demo.form.mention")
  end

  private
    def assert_body_has(text, html: false)
      expected = html ? text : ERB::Util.html_escape(text)
      assert_includes response.body, expected
    end
end
