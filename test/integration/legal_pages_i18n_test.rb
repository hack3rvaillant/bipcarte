require "test_helper"

class LegalPagesI18nTest < ActionDispatch::IntegrationTest
  PAGES = {
    "/mentions-legales" => {
      title: "bipcarte.legal.mentions_legales.title",
      heading: "bipcarte.legal.mentions_legales.heading",
      section: "bipcarte.legal.mentions_legales.section_1_title"
    },
    "/cgu" => {
      title: "bipcarte.legal.cgu.title",
      heading: "bipcarte.legal.cgu.heading_html",
      section: "bipcarte.legal.cgu.article_1_title"
    },
    "/cgv" => {
      title: "bipcarte.legal.cgv.title",
      heading: "bipcarte.legal.cgv.heading",
      section: "bipcarte.legal.cgv.article_1_title"
    },
    "/cookies" => {
      title: "bipcarte.legal.cookies.title",
      heading: "bipcarte.legal.cookies.heading",
      section: "bipcarte.legal.cookies.section_1_title"
    },
    "/politique-confidentialite" => {
      title: "bipcarte.legal.politique_confidentialite.title",
      heading: "bipcarte.legal.politique_confidentialite.heading",
      section: "bipcarte.legal.politique_confidentialite.section_1_title"
    }
  }.freeze

  PAGES.each do |path, keys|
    test "GET #{path} rend ses textes depuis les clés fr-FR sans translation missing" do
      get path

      assert_response :success
      assert_no_match(/translation missing/i, response.body)
      assert_select "title", text: I18n.t(keys[:title])
      assert_select "h1", text: I18n.t(keys[:heading])
      assert_select "h2", text: I18n.t(keys[:section])
      assert_select "html[lang='fr-FR']", 1
    end
  end

  test "les textes légaux contiennent du HTML de mise en forme en clés _html" do
    get "/mentions-legales"

    assert_response :success
    assert_select "p strong", text: "bipcarte.fr"
    assert_select "p a[href='/#demo']", text: I18n.t("bipcarte.legal.common.demo_section_link")
    assert_select "p a[href='/politique-confidentialite']", text: I18n.t("bipcarte.legal.common.privacy_policy_link")
  end

  test "les CGV et CGU gardent leurs liens internes issus des clés de traduction" do
    get "/cgu"

    assert_response :success
    assert_select "a[href='/mentions-legales']", text: I18n.t("bipcarte.legal.common.mentions_legales_link")
    assert_select "a[href='/cgv']", text: I18n.t("bipcarte.legal.common.cgv_link_full")

    get "/cgv"

    assert_response :success
    assert_select "a[href='/politique-confidentialite']", text: I18n.t("bipcarte.legal.common.privacy_policy_link")

    get "/cookies"

    assert_response :success
    assert_select "p a[href='/mentions-legales']", text: I18n.t("bipcarte.legal.common.mentions_legales_link")
  end

  test "toutes les clés legal.* ont une valeur chaîne en fr-FR" do
    legal = YAML.load_file(Rails.root.join("config/locales/fr-FR.yml"))
                .dig("fr-FR", "bipcarte", "legal")
    leaves = []

    walk = lambda do |node, prefix|
      node.each do |key, value|
        full_key = [ prefix, key ].reject(&:empty?).join(".")
        if value.is_a?(Hash)
          walk.call(value, full_key)
        else
          leaves << [ full_key, value ]
        end
      end
    end
    walk.call(legal, "")

    assert leaves.any?
    leaves.each do |key, value|
      assert_kind_of String, value, "bipcarte.legal.#{key} doit être une chaîne"
      assert value.present?, "bipcarte.legal.#{key} ne doit pas être vide"
    end
  end
end
