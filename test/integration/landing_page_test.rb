require "test_helper"

class LandingPageTest < ActionDispatch::IntegrationTest
  TITLE = "Bipcarte — Commande à table par QR code, sans borne ni app"
  DESCRIPTION = "Vos clients scannent le QR de leur table, commandent depuis leur téléphone et vous les appelez quand c'est prêt. " \
    "Sans borne, sans app, sans matériel. Démo gratuite."

  test "GET / répond 200 en français avec le titre et la meta description exacts" do
    get "/"

    assert_response :success
    assert_select "html[lang='fr-FR']", 1
    assert_select "title", TITLE
    assert_select "meta[name='description'][content=?]", DESCRIPTION
  end

  test "la page a un seul h1 et les sections dans l'ordre du brief" do
    get "/"

    assert_select "h1", 1

    ids = %w[probleme comment-ca-marche fonctionnalites compatibilite pour-qui offre-pilote faq demo]
    positions = ids.map { |id| response.body.index(%(id="#{id}")) }
    assert positions.all?(&:present?), "Une section attendue est absente : #{ids.zip(positions).inspect}"
    assert_equal positions.sort, positions, "Les sections ne sont pas dans l'ordre attendu"
  end

  test "les textes clés du copy sont présents" do
    get "/"

    # Texte visible tel que rendu par le navigateur (Nokogiri décode les entités) :
    # l'échappement exact du balisage est vérifié par I18nLandingTextsTest.
    visible_text = Nokogiri::HTML(response.body).at_css("body").text.squish

    [
      "Commande à table par QR code pour les fast-foods indépendants",
      "Vos clients commandent depuis leur table. Vous les appelez quand c'est prêt.",
      "Sans borne. Sans app. Sans matériel.",
      "Commandez, on vous appelle.",
      "Le comptoir sature, et ce n'est pas votre cuisine le problème.",
      "Trois étapes, du scan à l'appel.",
      "Tout le parcours, du scan au comptoir.",
      "Rien à acheter. Votre matériel actuel suffit.",
      "Fait pour les indépendants, pas pour les chaînes.",
      "Offre pilote — nous consulter.",
      "Questions fréquentes.",
      "Je veux une démo",
      "© 2026 Bipcarte — Tous droits réservés."
    ].each do |text|
      assert_includes visible_text, text, "Texte attendu absent du rendu visible : #{text}"
    end
  end

  test "les 12 blocs fonctionnalités et les 10 questions FAQ sont présents" do
    get "/"

    assert_select "#fonctionnalites [data-feature]", 12
    assert_select "#faq details", 10
    [
      "Une carte digitale par table",
      "Des commandes précises",
      "Allergènes, calories et labels",
      "Un numéro, pas un compte",
      "Suivi de commande et tours multiples",
      "« Commande prête » : alerte et écran d'appel",
      "Un écran cuisine qui sonne",
      "Tickets 80 mm par poste",
      "Ruptures en un geste",
      "Votre carte, prête en une photo",
      "Vos QR codes prêts à imprimer",
      "Les clients sans smartphone aussi"
    ].each { |title| assert_select "#fonctionnalites h3", text: title }

    [
      "Il faut acheter du matériel ?",
      "Mes clients doivent-ils installer une application ?",
      "Et un client qui n'a pas de smartphone ?",
      "Est-ce que ça remplace ma caisse ?",
      "Combien ça coûte ?",
      "Combien de temps pour installer le service ?",
      "Puis-je gérer mes plats épuisés et ma carte moi-même ?",
      "Mes données et celles de mes clients sont-elles protégées ?",
      "Est-ce que ça marche sur un petit téléphone et en 4G ?",
      "Vous faites du paiement en ligne, du SMS ou une application ?"
    ].each { |question| assert_select "#faq summary", text: question }
  end

  test "CTA, skip-links et zone aria-live sont présents" do
    get "/"

    assert_select "header a[href='/#demo']", text: "Je veux une démo"
    assert_select ".hero a[href='#demo']", text: "Je veux une démo"
    assert_select ".hero a[href='#comment-ca-marche']", text: "Voir comment ça marche"
    assert_select "a.skip-link[href='#contenu']", text: "Aller au contenu"
    assert_select "a.skip-link[href='#demo']", text: "Aller au formulaire de démo"
    assert_select "#demo [aria-live='polite']", minimum: 1
  end

  test "le formulaire a les labels, attributs et honeypot exacts" do
    get "/"

    assert_select "form[action='/demo_requests'][method='post']"
    assert_select "label[for='demo_request_restaurant_name']", text: "Nom du restaurant"
    assert_select "label[for='demo_request_city']", text: "Ville"
    assert_select "label[for='demo_request_contact']", text: "Téléphone ou e-mail"
    assert_select "label[for='demo_request_message']", text: "Votre message (facultatif)"

    assert_select "input[name='demo_request[restaurant_name]'][maxlength='120'][autocomplete='organization'][required]"
    assert_select "input[name='demo_request[city]'][maxlength='120'][autocomplete='address-level2'][required]"
    assert_select "input[name='demo_request[contact]'][maxlength='160'][autocomplete='tel email'][required]"
    assert_select "textarea[name='demo_request[message]'][maxlength='1000'][rows='4']"
    assert_select "input[name='demo_request[consent]'][required]"

    assert_select ".honeypot input[name='demo_request[site_web]'][tabindex='-1'][autocomplete='off'][aria-hidden='true']"
    assert_select ".honeypot label", 0

    assert_select "input[type='submit'][value='Envoyer ma demande de démo'][data-turbo-submits-with='Envoi en cours…']"
    assert_includes response.body, "Vos coordonnées servent uniquement à vous recontacter au sujet de votre demande de démo."
  end

  test "aucune ressource externe n'est chargée" do
    get "/"

    assert_no_match %r{fonts\.googleapis}, response.body
    assert_no_match(/google-analytics/i, response.body)
    assert_no_match(/@import\s+url\(https?:/i, response.body)
    assert_no_match(/cdn\./i, response.body)

    external_refs = response.body.scan(/(?:src|href)="(https?:\/\/[^"]+)"/).flatten
    external_refs.reject! { |url| url.start_with?("https://bipcarte.fr/") }
    assert_empty external_refs, "Ressources externes détectées : #{external_refs.inspect}"
  end

  test "poids de la page sous 100 Ko" do
    get "/"

    assert_operator response.body.bytesize, :<, 100_000
  end

  test "aucun contenu interdit sur la landing" do
    get "/"

    [
      "€",
      "à partir de",
      "par mois",
      "/mois",
      "essai gratuit",
      "abonnement",
      "Stripe",
      "Google Analytics",
      "Matomo",
      "Plausible",
      "Hotjar",
      "Pixel",
      "App Store",
      "Play Store",
      "staging.bipcarte.fr"
    ].each do |forbidden|
      assert_not_includes response.body, forbidden, "Contenu interdit présent : #{forbidden}"
    end
  end

  test "SEO prod-like : canonical et Open Graph" do
    get "/"

    assert_select "link[rel='canonical'][href='https://bipcarte.fr/']"
    assert_select "meta[property='og:type'][content='website']"
    assert_select "meta[property='og:site_name'][content='Bipcarte']"
    assert_select "meta[property='og:locale'][content='fr_FR']"
    assert_select "meta[property='og:url'][content='https://bipcarte.fr/']"
    assert_select "meta[property='og:title'][content='Bipcarte — Commandez, on vous appelle.']"
    assert_select "meta[property='og:description'][content='La commande à table par QR code pour les fast-foods indépendants. Sans borne, sans app, sans matériel.']"
    assert_select "meta[name='robots']", 0

    if File.exist?(Rails.public_path.join("og-image.png"))
      assert_select "meta[property='og:image'][content='https://bipcarte.fr/og-image.png']"
      assert_select "meta[property='og:image:width'][content='1200']"
      assert_select "meta[property='og:image:height'][content='630']"
    else
      assert_select "meta[property='og:image']", 0
    end
  end

  test "SEO staging : noindex, aucun canonical ni og:url, rien de bipcarte.fr dans le head" do
    with_env("STAGING_PROTECTED" => "true") do
      get "/"

      assert_response :success
      assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]
      assert_select "meta[name='robots'][content='noindex, nofollow']"
      assert_select "link[rel='canonical']", 0
      assert_select "meta[property='og:url']", 0
      assert_select "meta[property='og:image']", 0

      head = Nokogiri::HTML(response.body).at_css("head").to_html
      assert_not_includes head, "bipcarte.fr"
    end
  end

  private
    def with_env(vars)
      previous = ENV.to_h.slice(*vars.keys)
      vars.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
      yield
    ensure
      vars.each_key { |key| previous.key?(key) ? ENV[key] = previous[key] : ENV.delete(key) }
    end
end
