require "test_helper"

# COM-101 — les textes des layouts, du mailer de démo, de la PWA et du styleguide
# sont servis par config/locales/fr-FR.yml, sans changer un seul texte visible.
class I18nLayoutsMailerPwaStyleguideTest < ActionDispatch::IntegrationTest
  test "le mail de demande de démo lit ses libellés dans les clés i18n" do
    demo_request = DemoRequest.create!(
      restaurant_name: "Kebab du Coin",
      city: "Saint-Médard-en-Jalles",
      contact: "06 12 34 56 78",
      message: nil,
      consent: true
    )

    email = DemoRequestMailer.notify(demo_request, to: "demo@bipcarte.fr")
    body = email.body.to_s

    assert_equal "Nouvelle demande de démo — Kebab du Coin", email.subject
    assert_includes body, I18n.t("bipcarte.mailers.demo_request.notify.heading", id: demo_request.id)
    assert_includes body, "Nouvelle demande de démo Bipcarte ##{demo_request.id}"
    assert_includes body, I18n.t("bipcarte.mailers.demo_request.notify.restaurant", value: "Kebab du Coin")
    assert_includes body, "Restaurant : Kebab du Coin"
    assert_includes body, I18n.t("bipcarte.mailers.demo_request.notify.city", value: "Saint-Médard-en-Jalles")
    assert_includes body, "Ville : Saint-Médard-en-Jalles"
    assert_includes body, I18n.t("bipcarte.mailers.demo_request.notify.contact", value: "06 12 34 56 78")
    assert_includes body, "Contact : 06 12 34 56 78"
    assert_includes body, I18n.t("bipcarte.mailers.demo_request.notify.message_label")
    assert_includes body, "Message :"
    assert_includes body, I18n.t("bipcarte.mailers.demo_request.notify.empty_message")
    assert_includes body, "—"
    assert_match(/Date de la demande : \d{2}\/\d{2}\/\d{4} à \d{2}:\d{2}/, body)
  end

  test "le manifeste PWA lit son nom et sa description dans les clés i18n" do
    get "/manifest.json"

    assert_response :success
    manifest = JSON.parse(response.body)
    assert_equal I18n.t("bipcarte.brand.name"), manifest["name"]
    assert_equal I18n.t("bipcarte.brand.name"), manifest["short_name"]
    assert_equal "Bipcarte", manifest["name"]
    assert_equal I18n.t("bipcarte.pwa.manifest.description"), manifest["description"]
    assert_equal "Bipcarte — commandez à table par QR code. Commandez, on vous appelle.", manifest["description"]
  end

  test "le layout landing tire ses titres, meta et libellés des clés i18n" do
    get root_path

    assert_response :success
    assert_select "title", I18n.t("bipcarte.layouts.landing.title")
    assert_select "meta[name='description'][content=?]", I18n.t("bipcarte.layouts.landing.description")
    assert_select "meta[property='og:title'][content=?]", I18n.t("bipcarte.layouts.landing.og_title")
    assert_select "meta[property='og:description'][content=?]", I18n.t("bipcarte.layouts.landing.og_description")
    assert_select "meta[property='og:site_name'][content=?]", I18n.t("bipcarte.brand.name")
    assert_select "a.skip-link[href='#contenu']", text: I18n.t("bipcarte.layouts.landing.skip_to_content")
    assert_select "a.skip-link[href='#demo']", text: I18n.t("bipcarte.layouts.landing.skip_to_demo")
    assert_select "a.header-cta", text: I18n.t("bipcarte.layouts.landing.cta_demo")
    assert_select "nav.site-nav a", count: 4
    assert_select "footer.site-footer p.copyright", text: I18n.t("bipcarte.layouts.landing.footer.copyright")
    assert_select "footer.site-footer a", text: I18n.t("bipcarte.layouts.landing.footer.legal_mentions")
    assert_equal "Comment ça marche", I18n.t("bipcarte.layouts.landing.nav.how_it_works")
    assert_equal "© 2026 Bipcarte — Tous droits réservés.", I18n.t("bipcarte.layouts.landing.footer.copyright")
  end

  test "le layout admin tire ses libellés de navigation des clés i18n" do
    sign_in_as

    get admin_menu_path

    assert_response :success
    assert_select "a.admin-skip-link[href='#contenu']", text: I18n.t("bipcarte.layouts.admin.skip_to_content")
    assert_select "nav.admin-nav[aria-label=?]", I18n.t("bipcarte.layouts.admin.nav.aria")
    assert_select "nav.admin-nav a", text: I18n.t("bipcarte.layouts.admin.nav.dashboard")
    assert_select "nav.admin-nav a", text: I18n.t("bipcarte.layouts.admin.nav.menu")
    assert_select "nav.admin-nav a", text: I18n.t("bipcarte.layouts.admin.nav.tables")
    assert_select "nav.admin-nav a[href='/admin/tester']", text: I18n.t("bipcarte.layouts.admin.nav.tester")
    assert_select "nav.admin-nav form button", text: I18n.t("bipcarte.layouts.admin.nav.logout")
    assert_equal "Admin — Bipcarte", I18n.t("bipcarte.layouts.admin.title")
    assert_equal "Tableau de bord", I18n.t("bipcarte.layouts.admin.nav.dashboard")
    assert_equal "Carte", I18n.t("bipcarte.layouts.admin.nav.menu")
    assert_equal "Tester", I18n.t("bipcarte.layouts.admin.nav.tester")
    assert_equal "Navigation gérant", I18n.t("bipcarte.layouts.admin.nav.aria")
    assert_equal "Aller au contenu", I18n.t("bipcarte.layouts.admin.skip_to_content")
  end

  test "les layouts application et ticket déclarent leurs titres par défaut en i18n" do
    assert_equal "Bipcarte", I18n.t("bipcarte.layouts.application.title")
    assert_equal "Ticket — Bipcarte", I18n.t("bipcarte.layouts.ticket.title")
    assert_equal "Style guide — Bipcarte", I18n.t("bipcarte.layouts.styleguide.title")
  end

  test "le styleguide tire ses titres, sections et libellés des clés i18n" do
    get styleguide_path

    assert_response :success
    assert_select "title", I18n.t("bipcarte.styleguide.title")
    assert_select "nav[aria-label=?]", I18n.t("bipcarte.styleguide.nav.aria")
    assert_select "nav ol a", count: 12
    %w[
      identity colors typography buttons badges price_number cards forms
      navigation tables dialogs print
    ].each do |section|
      assert_select "nav ol a", text: I18n.t("bipcarte.styleguide.sections.#{section}")
    end
    assert_equal "Identité & marque", I18n.t("bipcarte.styleguide.sections.identity")
    assert_equal "Impression (80 mm & A4)", I18n.t("bipcarte.styleguide.sections.print")
    assert_includes response.body, ERB::Util.html_escape(I18n.t("bipcarte.styleguide.header.subtitle"))
    assert_includes response.body, ERB::Util.html_escape(I18n.t("bipcarte.styleguide.header.tagline"))
    assert_includes response.body, ERB::Util.html_escape(I18n.t("bipcarte.styleguide.identity.description"))
    assert_includes response.body, ERB::Util.html_escape(I18n.t("bipcarte.styleguide.cards.empty_title"))
    assert_includes response.body, ERB::Util.html_escape(I18n.t("bipcarte.styleguide.forms.dish_name.label"))
  end
end
