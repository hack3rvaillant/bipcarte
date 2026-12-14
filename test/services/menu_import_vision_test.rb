require "test_helper"

class MenuImportVisionTest < ActiveSupport::TestCase
  FakeClient = Struct.new(:response, :error, :configured, :calls, keyword_init: true) do
    def configured?
      configured != false
    end

    def extract(blob:)
      self.calls << blob
      raise error if error

      response
    end
  end

  FakeResponse = Struct.new(:code, :body)

  setup do
    @restaurant = restaurants(:bipcarte)
    @import = @restaurant.menu_imports.create!(status: "pending")
    @import.file.attach(io: File.open(file_fixture("plat.jpg")), filename: "carte.jpg", content_type: "image/jpeg")
  end

  teardown do
    MenuImportVision.client = nil
  end

  def fake_client(response: nil, error: nil, configured: true)
    FakeClient.new(response: response, error: error, configured: configured, calls: [])
  end

  def valid_payload
    {
      categories: [
        { name: "Kebabs", items: [
          { name: "Kebab classique", description: "Viande, crudités", price_euros: "8,50", station: "cuisine",
            options: [ { name: "Sauce", required: true, min_sel: 1, max_sel: 1,
                         options: [ { name: "Blanche", price_delta_cents: 0 }, { name: "Biggy", price_delta: "0,50" } ] } ] },
          { name: "Coca 33 cl", price_cents: 250, station: "bar" }
        ] },
        { name: "Desserts", items: [ { name: "Tiramisu", price: "4.50" } ] }
      ]
    }
  end

  test "extrait un brouillon structuré : ordre, prix en centimes, station par défaut, options" do
    client = fake_client(response: valid_payload)

    draft = MenuImportVision.new(@import, client: client).call

    assert_equal [ "Kebabs", "Desserts" ], draft["categories"].map { |c| c["name"] }
    kebab = draft["categories"][0]["items"][0]
    assert_equal "Kebab classique", kebab["name"]
    assert_equal 850, kebab["price_cents"]
    assert_equal "cuisine", kebab["station"]
    assert_match(/\A\h{8}\z/, kebab["uid"])
    assert_equal [ [ "Blanche", 0 ], [ "Biggy", 50 ] ],
                 kebab["options"][0]["options"].map { |o| [ o["name"], o["price_delta_cents"] ] }
    assert_equal true, kebab["options"][0]["required"]

    coca = draft["categories"][0]["items"][1]
    assert_equal 250, coca["price_cents"]
    assert_equal "bar", coca["station"]

    dessert = draft["categories"][1]["items"][0]
    assert_equal 450, dessert["price_cents"]
    assert_equal "cuisine", dessert["station"], "station par défaut"
    assert_equal 1, client.calls.size
  end

  test "aucune publication automatique : le service ne crée ni catégorie ni plat" do
    avant = [ @restaurant.categories.count, @restaurant.menu_items.count ]
    MenuImportVision.new(@import, client: fake_client(response: valid_payload)).call
    assert_equal avant, [ @restaurant.categories.count, @restaurant.menu_items.count ]
  end

  test "réponse JSON en chaîne valide est acceptée" do
    client = fake_client(response: valid_payload.to_json)
    draft = MenuImportVision.new(@import, client: client).call
    assert_equal 2, draft["categories"].size
  end

  test "réponse non-JSON ⇒ InvalidResponse claire" do
    client = fake_client(response: "pas du json")
    error = assert_raises(MenuImportVision::InvalidResponse) do
      MenuImportVision.new(@import, client: client).call
    end
    assert_match(/non-JSON/, error.message)
  end

  test "champs manquants (catégories) ⇒ erreur de validation claire" do
    client = fake_client(response: { plats: [] })
    error = assert_raises(MenuImportVision::ValidationError) do
      MenuImportVision.new(@import, client: client).call
    end
    assert_match(/catégories manquantes/, error.message)
  end

  test "nom de plat vide, prix négatif ou poste inconnu ⇒ validation claire" do
    [ { name: "  ", price_cents: 100 }, { name: "Plat", price_cents: -1 },
      { name: "Plat", price: "-2" }, { name: "Plat", price_cents: "abc" },
      { name: "Plat", price_cents: 100, station: "plonge" } ].each do |item|
      client = fake_client(response: { categories: [ { name: "Cat", items: [ item ] } ] })
      assert_raises(MenuImportVision::ValidationError, "item invalide : #{item.inspect}") do
        MenuImportVision.new(@import, client: client).call
      end
    end
  end

  test "catégorie sans plat ou options malformées ⇒ validation claire" do
    [ { categories: [ { name: "Cat", items: [ { name: "Plat", price_cents: 100, options: [ { options: [] } ] } ] } ] },
      { categories: [ { name: "Cat", items: [ { name: "Plat", price_cents: 100, options: "sauce" } ] } ] },
      { categories: [ { name: "Cat", items: [ { name: "Plat", price_cents: 100, options: [ { name: "Sauce", options: [ { name: "X", price_delta_cents: -1 } ] } ] } ] } ] } ].each do |payload|
      client = fake_client(response: payload)
      assert_raises(MenuImportVision::ValidationError) do
        MenuImportVision.new(@import, client: client).call
      end
    end

    client = fake_client(response: { categories: [ { name: "Cat", items: [] } ] })
    assert_raises(MenuImportVision::ValidationError) do
      MenuImportVision.new(@import, client: client).call
    end
  end

  test "timeout ⇒ TimeoutError, brouillon vide, aucune publication" do
    client = fake_client(error: MenuImportVision::TimeoutError.new("Délai d'extraction dépassé."))
    assert_raises(MenuImportVision::TimeoutError) do
      MenuImportVision.new(@import, client: client).call
    end
    assert_equal "pending", @import.reload.status
    assert_equal 0, @restaurant.menu_items.count
  end

  test "clé API absente ⇒ NotConfigured, le client n'est pas appelé" do
    client = FakeClient.new(response: valid_payload, configured: false, calls: [])
    error = assert_raises(MenuImportVision::NotConfigured) do
      MenuImportVision.new(@import, client: client).call
    end
    assert_match(/non configuré/, error.message)
    assert_empty client.calls
  end

  test "Client.configured? sans clé dans ENV ni credentials ⇒ false et extract lève NotConfigured" do
    original_env = ENV["VISION_API_KEY"]
    ENV.delete("VISION_API_KEY")
    credentials = Rails.application.credentials
    vision_key = credentials.dig(:vision, :api_key)
    assert vision_key.blank?, "aucune clé vision ne doit être commitée dans les credentials"

    client = MenuImportVision::Client.new(transport: ->(*) { raise "ne doit pas être appelé" })
    assert_not client.configured?
    assert_raises(MenuImportVision::NotConfigured) { client.extract(blob: @import.file.blob) }
  ensure
    ENV["VISION_API_KEY"] = original_env
  end

  test "Client HTTP : 200 avec JSON structuré ⇒ brouillon normalisé (image et PDF)" do
    api_body = { choices: [ { message: { content: valid_payload.to_json } } ] }.to_json
    capture = []
    transport = ->(uri, body, headers) { capture << [ uri, JSON.parse(body), headers ]; FakeResponse.new("200", api_body) }

    ENV["VISION_API_KEY"] = "sk-test-secret"
    client = MenuImportVision::Client.new(transport: transport)
    draft = MenuImportVision.new(@import, client: client).call
    assert_equal [ "Kebabs", "Desserts" ], draft["categories"].map { |c| c["name"] }
    uri, payload, headers = capture.last
    assert_equal "https://api.openai.com/v1/chat/completions", uri.to_s
    assert_equal "application/json", headers["Content-Type"]
    assert_not_includes payload.to_s, "sk-test-secret"
    assert_equal "image_url", payload["messages"].last["content"].last["type"]
    assert_match(/\Adata:image\/jpeg;base64,/, payload["messages"].last["content"].last["image_url"]["url"])

    @import.file.attach(io: File.open(file_fixture("plat.pdf")), filename: "carte.pdf", content_type: "application/pdf")
    client.extract(blob: @import.file.blob)
    assert_equal "file", capture.last[1]["messages"].last["content"].last["type"]
    assert_match(/\Adata:application\/pdf;base64,/, capture.last[1]["messages"].last["content"].last["file"]["file_data"])
  ensure
    ENV.delete("VISION_API_KEY")
  end

  test "Client HTTP : 429, 500, réponse sans contenu ou non-JSON ⇒ erreurs typées" do
    ENV["VISION_API_KEY"] = "sk-test-secret"
    client_for = ->(code, body) { MenuImportVision::Client.new(transport: ->(*) { FakeResponse.new(code, body) }) }

    assert_raises(MenuImportVision::TransientError) { client_for.call("429", "{}").extract(blob: @import.file.blob) }
    assert_raises(MenuImportVision::TransientError) { client_for.call("503", "{}").extract(blob: @import.file.blob) }
    assert_raises(MenuImportVision::InvalidResponse) { client_for.call("401", "{}").extract(blob: @import.file.blob) }
    assert_raises(MenuImportVision::InvalidResponse) { client_for.call("200", "pas du json").extract(blob: @import.file.blob) }
    assert_raises(MenuImportVision::InvalidResponse) { client_for.call("200", { choices: [] }.to_json).extract(blob: @import.file.blob) }
    assert_raises(MenuImportVision::InvalidResponse) do
      client_for.call("200", { choices: [ { message: { content: "pas du json" } } ] }.to_json).extract(blob: @import.file.blob)
    end
  ensure
    ENV.delete("VISION_API_KEY")
  end

  test "Client HTTP : exceptions réseau et timeout ⇒ TimeoutError ou TransientError" do
    ENV["VISION_API_KEY"] = "sk-test-secret"

    timeout_client = MenuImportVision::Client.new(transport: ->(*) { raise Net::ReadTimeout })
    assert_raises(MenuImportVision::TimeoutError) { timeout_client.extract(blob: @import.file.blob) }

    open_timeout_client = MenuImportVision::Client.new(transport: ->(*) { raise Net::OpenTimeout })
    assert_raises(MenuImportVision::TimeoutError) { open_timeout_client.extract(blob: @import.file.blob) }

    refused_client = MenuImportVision::Client.new(transport: ->(*) { raise Errno::ECONNREFUSED })
    assert_raises(MenuImportVision::TransientError) { refused_client.extract(blob: @import.file.blob) }
  ensure
    ENV.delete("VISION_API_KEY")
  end

  test "Client HTTP réel (Net::HTTP stubbé) : POST avec la clé dans l'en-tête, jamais dans l'URL" do
    ENV["VISION_API_KEY"] = "sk-test-secret"
    api_body = { choices: [ { message: { content: valid_payload.to_json } } ] }.to_json
    captured = nil
    fake_http = Object.new
    fake_http.define_singleton_method(:use_ssl=) { |_| }
    fake_http.define_singleton_method(:open_timeout=) { |_| }
    fake_http.define_singleton_method(:read_timeout=) { |_| }
    fake_http.define_singleton_method(:write_timeout=) { |_| }
    fake_http.define_singleton_method(:request) { |req| captured = req; FakeResponse.new("200", api_body) }

    client = MenuImportVision::Client.new(http_factory: ->(_host, _port) { fake_http })
    draft = MenuImportVision.new(@import, client: client).call
    assert_equal 2, draft["categories"].size
    assert_equal "Bearer sk-test-secret", captured["Authorization"]
    assert_not_includes captured.path, "sk-test-secret"
  ensure
    ENV.delete("VISION_API_KEY")
  end

  test "bornes de sélection invalides ⇒ ValidationError dès l'extraction" do
    invalid_groups = [
      { name: "Sauce", required: true, min_sel: 0, max_sel: 1, options: [ { name: "A" } ] },
      { name: "Sauce", required: false, min_sel: 2, max_sel: 1, options: [ { name: "A" }, { name: "B" } ] },
      { name: "Sauce", required: false, min_sel: -1, max_sel: 1, options: [ { name: "A" } ] },
      { name: "Sauce", required: false, min_sel: "abc", max_sel: 1, options: [ { name: "A" } ] },
      { name: "Sauce", required: false, min_sel: 0, max_sel: 3, options: [ { name: "A" } ] },
      { name: "Sauce", required: false, min_sel: 0, max_sel: 0, options: [ { name: "A" } ] },
      { name: "Sauce", required: false, min_sel: 0, max_sel: 1, options: [] }
    ]
    invalid_groups.each do |group|
      client = fake_client(response: { categories: [ { name: "Cat", items: [
        { name: "Plat", price_cents: 100, options: [ group ] }
      ] } ] })
      assert_raises(MenuImportVision::ValidationError, "groupe invalide : #{group.inspect}") do
        MenuImportVision.new(@import, client: client).call
      end
    end
  end

  test "bornes de sélection par défaut (min 0, max 1) et chaînes de chiffres acceptées" do
    client = fake_client(response: { categories: [ { name: "Cat", items: [
      { name: "Plat", price_cents: 100, options: [ { name: "Sauce", options: [ { name: "A" }, { name: "B" } ] } ] }
    ] } ] })
    group = MenuImportVision.new(@import, client: client).call["categories"][0]["items"][0]["options"][0]
    assert_equal 0, group["min_sel"]
    assert_equal 1, group["max_sel"]
    assert_equal false, group["required"]

    client2 = fake_client(response: { categories: [ { name: "Cat", items: [
      { name: "Plat", price_cents: 100, options: [ { name: "Sauce", required: true, min_sel: "1", max_sel: "2",
                                                     options: [ { name: "A" }, { name: "B" } ] } ] }
    ] } ] })
    group2 = MenuImportVision.new(@import, client: client2).call["categories"][0]["items"][0]["options"][0]
    assert_equal 1, group2["min_sel"]
    assert_equal 2, group2["max_sel"]
    assert_equal true, group2["required"]
  end

  test "parse_euros_to_cents accepte les formats courants et refuse les négatifs" do
    assert_equal 850, MenuImportVision.parse_euros_to_cents("8,50")
    assert_equal 850, MenuImportVision.parse_euros_to_cents("8.5")
    assert_equal 800, MenuImportVision.parse_euros_to_cents(8)
    assert_equal 1250, MenuImportVision.parse_euros_to_cents("12,50 €")
    assert_nil MenuImportVision.parse_euros_to_cents("-1")
    assert_nil MenuImportVision.parse_euros_to_cents("abc")
    assert_nil MenuImportVision.parse_euros_to_cents(nil)
  end

  test "parse_euros_to_cents : valeur numérique dont la conversion BigDecimal échoue ⇒ nil" do
    # Objet qui se déclare Float sans l'être : BigDecimal(« pas-un-nombre ») lève ArgumentError,
    # rattrapée par le rescue de parse_euros_to_cents (aucune exception ne doit remonter).
    invalide = Object.new
    invalide.define_singleton_method(:is_a?) { |klass| klass == Float }
    invalide.define_singleton_method(:to_s) { "pas-un-nombre" }

    assert_nil MenuImportVision.parse_euros_to_cents(invalide)
  end

  test "stringify : réponse ni String ni Hash (Integer, Array, nil) ⇒ ValidationError" do
    [ 42, [ 1, 2 ], nil ].each do |raw|
      client = fake_client(response: raw)
      error = assert_raises(MenuImportVision::ValidationError, "réponse brute : #{raw.inspect}") do
        MenuImportVision.new(@import, client: client).call
      end
      assert_match(/invalide/, error.message)
    end
  end

  test "catégorie ou plat mal typés, sans nom ou sans liste de plats ⇒ ValidationError claire" do
    [
      { categories: [ "Kebabs" ] },
      { categories: [ { name: "  ", items: [ { name: "Plat", price_cents: 100 } ] } ] },
      { categories: [ { name: "Cat", items: "aucun" } ] },
      { categories: [ { name: "Cat", items: [ "Plat" ] } ] }
    ].each do |payload|
      client = fake_client(response: payload)
      assert_raises(MenuImportVision::ValidationError, "payload invalide : #{payload.inspect}") do
        MenuImportVision.new(@import, client: client).call
      end
    end
  end

  test "groupe d'options ou choix mal typés, sans nom ou sans choix ⇒ ValidationError claire" do
    [
      "sauce",
      { name: "Sauce" },
      { name: "Sauce", options: [ "Blanche" ] },
      { name: "Sauce", options: [ { name: " " } ] }
    ].each do |group|
      client = fake_client(response: { categories: [ { name: "Cat", items: [
        { name: "Plat", price_cents: 100, options: [ group ] }
      ] } ] })
      assert_raises(MenuImportVision::ValidationError, "groupe invalide : #{group.inspect}") do
        MenuImportVision.new(@import, client: client).call
      end
    end
  end

  test "price_cents et price_delta_cents en chaîne de chiffres sont convertis en entiers" do
    client = fake_client(response: { categories: [ { name: "Cat", items: [
      { name: "Plat", price_cents: "850", options: [ { name: "Sauce", options: [
        { name: "A", price_delta_cents: "50" }
      ] } ] }
    ] } ] })

    item = MenuImportVision.new(@import, client: client).call["categories"][0]["items"][0]

    assert_equal 850, item["price_cents"]
    assert_equal 50, item["options"][0]["options"][0]["price_delta_cents"]
  end

  test "Client HTTP : un transport sans write_timeout= est accepté" do
    ENV["VISION_API_KEY"] = "sk-test-secret"
    api_body = { choices: [ { message: { content: valid_payload.to_json } } ] }.to_json
    fake_http = Object.new
    fake_http.define_singleton_method(:use_ssl=) { |_| }
    fake_http.define_singleton_method(:open_timeout=) { |_| }
    fake_http.define_singleton_method(:read_timeout=) { |_| }
    fake_http.define_singleton_method(:request) { |_req| FakeResponse.new("200", api_body) }
    fake_http.define_singleton_method(:respond_to_missing?) { |*| false }

    client = MenuImportVision::Client.new(http_factory: ->(_host, _port) { fake_http })
    draft = MenuImportVision.new(@import, client: client).call

    assert_equal 2, draft["categories"].size
  ensure
    ENV.delete("VISION_API_KEY")
  end
end
