require "test_helper"

# Garde-fou i18n de l'import de carte (COM-96) : les textes affichés viennent
# des clés de config/locales/fr-FR.yml et restent strictement identiques.
class MenuImportMessagesTest < ActiveSupport::TestCase
  FakeClient = Struct.new(:response, :error, :configured, keyword_init: true) do
    def configured?
      configured != false
    end

    def extract(blob:)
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

  def upload(path, content_type:, filename: File.basename(path))
    Rack::Test::UploadedFile.new(path, content_type, original_filename: filename)
  end

  def from_content(name, content)
    dir = Dir.mktmpdir
    path = File.join(dir, name)
    File.binwrite(path, content)
    yield path
  ensure
    FileUtils.remove_entry(dir) if dir
  end

  test "les messages de publication de MenuImport viennent des clés fr-FR" do
    assert_equal "Cet import a déjà été publié ou n'est plus un brouillon.",
                 I18n.t("bipcarte.menu_import.already_published")
    assert_equal "Le brouillon ne contient aucun plat à publier.",
                 I18n.t("bipcarte.menu_import.nothing_to_publish")

    brouillon_vide = @restaurant.menu_imports.create!(status: "draft", draft: { "categories" => [] })
    assert_not brouillon_vide.publish!
    assert_includes brouillon_vide.errors[:base], I18n.t("bipcarte.menu_import.nothing_to_publish")
  end

  test "les messages d'échec d'extraction de MenuImport viennent des clés fr-FR" do
    @import.update!(status: "processing")

    {
      MenuImportVision::NotConfigured.new("x") => "bipcarte.menu_import.failure.not_configured",
      MenuImportVision::TimeoutError.new("x") => "bipcarte.menu_import.failure.unavailable",
      MenuImportVision::TransientError.new("x") => "bipcarte.menu_import.failure.unavailable",
      MenuImportVision::InvalidResponse.new("x") => "bipcarte.menu_import.failure.invalid_response",
      StandardError.new("x") => "bipcarte.menu_import.failure.unexpected"
    }.each do |error, key|
      @import.mark_failed!(error)
      assert_equal I18n.t(key), @import.reload.error_message, "message attendu pour #{error.class}"
    end
  end

  test "les textes visibles des messages d'échec sont inchangés" do
    attendus = {
      "bipcarte.menu_import.failure.not_configured" =>
        "L'extraction automatique n'est pas disponible pour le moment. Saisissez votre carte manuellement.",
      "bipcarte.menu_import.failure.unavailable" =>
        "Le service d'extraction n'a pas répondu à temps ou est momentanément indisponible. " \
        "Saisissez votre carte manuellement, ou réessayez plus tard.",
      "bipcarte.menu_import.failure.invalid_response" =>
        "La carte n'a pas pu être lue automatiquement. Saisissez votre carte manuellement.",
      "bipcarte.menu_import.failure.unexpected" =>
        "L'extraction a échoué. Saisissez votre carte manuellement."
    }

    attendus.each { |key, texte| assert_equal texte, I18n.t(key) }
  end

  test "les messages du validator viennent des clés fr-FR et restent inchangés" do
    error = assert_raises(MenuImportFileValidator::InvalidFile) do
      MenuImportFileValidator.validate!(nil)
    end
    assert_equal I18n.t("bipcarte.menu_import_file_validator.missing_file"), error.message

    error = assert_raises(MenuImportFileValidator::InvalidFile) do
      MenuImportFileValidator.validate!(upload(file_fixture("plat.jpg"), content_type: "image/jpeg", filename: "carte.png"))
    end
    assert_equal "Format non pris en charge : importez une photo JPEG/PNG ou un PDF.", error.message

    dir = Dir.mktmpdir
    path = File.join(dir, "carte.heic")
    File.binwrite(path, "heic")
    error = assert_raises(MenuImportFileValidator::InvalidFile) do
      MenuImportFileValidator.validate!(upload(path, content_type: "image/heic", filename: "carte.heic"))
    end
    assert_equal "Les photos HEIC ne sont pas prises en charge : convertissez-les en JPEG ou importez un PDF.",
                 error.message
  ensure
    FileUtils.remove_entry(dir) if dir
  end

  test "le message de dépassement de pages du validator interpole le nombre de pages" do
    pages = (1..6).map { |i| "#{i} 0 obj << /Type /Page >> endobj\n" }.join
    from_content("six.pdf", "%PDF-1.4\n#{pages}%%EOF\n") do |path|
      error = assert_raises(MenuImportFileValidator::InvalidFile) do
        MenuImportFileValidator.validate!(upload(path, content_type: "application/pdf", filename: "six.pdf"))
      end
      assert_equal "Le PDF contient 6 pages (5 maximum) : découpez votre carte ou importez des photos JPEG/PNG.",
                   error.message
    end
  end

  test "les messages de rejet de MenuImportVision viennent des clés fr-FR" do
    client = FakeClient.new(response: "pas du json")
    error = assert_raises(MenuImportVision::InvalidResponse) do
      MenuImportVision.new(@import, client: client).call
    end
    assert_equal I18n.t("bipcarte.menu_import_vision.invalid_response_not_json"), error.message

    client = FakeClient.new(response: { plats: [] })
    error = assert_raises(MenuImportVision::ValidationError) do
      MenuImportVision.new(@import, client: client).call
    end
    assert_equal I18n.t("bipcarte.menu_import_vision.invalid_response_missing_categories"), error.message

    client = FakeClient.new(response: { categories: [ { name: "Cat", items: [ { name: "Plat", price_cents: -1 } ] } ] })
    error = assert_raises(MenuImportVision::ValidationError) do
      MenuImportVision.new(@import, client: client).call
    end
    assert_equal "Prix invalide pour « Plat ».", error.message
  end

  test "le rejet d'un groupe d'options par MenuImportVision interpole ses libellés" do
    client = FakeClient.new(response: { categories: [ { name: "Cat", items: [
      { name: "Plat", price_cents: 100, options: [ { name: "Sauce", required: true, min_sel: 0, max_sel: 1,
                                                     options: [ { name: "A" } ] } ] }
    ] } ] })
    error = assert_raises(MenuImportVision::ValidationError) do
      MenuImportVision.new(@import, client: client).call
    end
    assert_equal "Bornes de sélection invalides pour « Sauce » (plat « Plat »).", error.message
  end

  test "les erreurs du client vision viennent des clés fr-FR" do
    error = assert_raises(MenuImportVision::NotConfigured) do
      MenuImportVision.new(@import, client: FakeClient.new(response: nil, configured: false)).call
    end
    assert_equal "Service d'extraction non configuré.", error.message

    original = ENV["VISION_API_KEY"]
    ENV["VISION_API_KEY"] = "sk-test-secret"
    client = MenuImportVision::Client.new(transport: ->(*) { FakeResponse.new("429", "{}") })
    error = assert_raises(MenuImportVision::TransientError) { client.extract(blob: @import.file.blob) }
    assert_equal "API vision indisponible (HTTP 429).", error.message

    timeout_client = MenuImportVision::Client.new(transport: ->(*) { raise Net::ReadTimeout })
    error = assert_raises(MenuImportVision::TimeoutError) { timeout_client.extract(blob: @import.file.blob) }
    assert_equal "Délai d'extraction dépassé.", error.message
  ensure
    ENV["VISION_API_KEY"] = original
  end
end
