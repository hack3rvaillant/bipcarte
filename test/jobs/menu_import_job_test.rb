require "test_helper"

class MenuImportJobTest < ActiveJob::TestCase
  StubClient = Struct.new(:configured, :handler, :calls, keyword_init: true) do
    def configured?
      configured != false
    end

    def extract(blob:)
      self.calls << blob
      handler.call
    end
  end

  setup do
    @restaurant = restaurants(:bipcarte)
    @client = StubClient.new(configured: true, calls: [], handler: -> { payload })
    MenuImportVision.client = @client
  end

  teardown do
    MenuImportVision.client = nil
  end

  def payload
    {
      "categories" => [
        { "name" => "Kebabs", "items" => [
          { "name" => "Kebab classique", "price_cents" => 850 },
          { "name" => "Coca", "price_cents" => 250, "station" => "bar" }
        ] }
      ]
    }
  end

  def create_import(status: "pending", restaurant: @restaurant)
    import = restaurant.menu_imports.create!(status: status)
    import.file.attach(io: File.open(file_fixture("plat.jpg")), filename: "carte.jpg", content_type: "image/jpeg")
    import
  end

  test "un import réussi passe en brouillon sans rien publier" do
    import = create_import

    assert_no_difference -> { @restaurant.categories.count },
                         -> { @restaurant.menu_items.count } do
      MenuImportJob.perform_now(import)
    end

    import.reload
    assert import.draft?
    assert_equal 1, import.attempts
    assert_equal 1, import.draft["categories"].size
    assert_equal [ "Kebab classique", "Coca" ], import.draft["categories"][0]["items"].map { |i| i["name"] }
  end

  test "clé absente ⇒ statut failed, brouillon vide, manuel requis, aucun retry" do
    @client.configured = false
    import = create_import

    assert_no_enqueued_jobs only: MenuImportJob do
      MenuImportJob.perform_now(import)
    end

    import.reload
    assert import.failed?
    assert import.manual_entry_required?
    assert_equal({}, import.draft)
    assert_equal "not_configured", import.error_code
    assert_empty @client.calls
  end

  test "réponse malformée ⇒ failed immédiat, brouillon vide, pas de retry" do
    @client.handler = -> { raise MenuImportVision::InvalidResponse, "Réponse d'extraction non-JSON." }
    import = create_import

    assert_no_enqueued_jobs only: MenuImportJob do
      MenuImportJob.perform_now(import)
    end

    import.reload
    assert import.failed?
    assert_equal "invalid_response", import.error_code
    assert_equal({}, import.draft)
  end

  test "timeout ⇒ retries bornés (3 tentatives max), puis failed + saisie manuelle" do
    @client.handler = -> { raise MenuImportVision::TimeoutError, "Délai d'extraction dépassé." }
    import = create_import

    perform_enqueued_jobs only: MenuImportJob do
      MenuImportJob.perform_later(import)
    end

    import.reload
    assert import.failed?, "l'import doit finir en échec visible"
    assert import.manual_entry_required?
    assert_equal({}, import.draft)
    assert_equal "timeout", import.error_code
    assert_equal MenuImportJob::MAX_ATTEMPTS, @client.calls.size
    assert_equal MenuImportJob::MAX_ATTEMPTS, import.attempts
    assert_no_enqueued_jobs only: MenuImportJob
  end

  test "erreur transitoire puis succès : le retry réutilise le même import (pas de doublon de brouillon)" do
    attempts = 0
    @client.handler = lambda do
      attempts += 1
      raise MenuImportVision::TransientError, "API vision indisponible (HTTP 503)." if attempts == 1

      payload
    end
    import = create_import

    assert_no_difference -> { MenuImport.count } do
      perform_enqueued_jobs only: MenuImportJob do
        MenuImportJob.perform_later(import)
      end
    end

    import.reload
    assert import.draft?
    assert_equal 2, @client.calls.size
    assert_equal 2, import.attempts
    assert_equal 1, @restaurant.menu_imports.count
    assert_equal 1, @restaurant.menu_imports.where(status: "draft").count
  end

  test "saturation : plusieurs imports en file sont traités séquentiellement sans perte" do
    imports = 4.times.map { create_import }
    transient_failure_remaining = 1
    @client.handler = lambda do
      if transient_failure_remaining.positive?
        transient_failure_remaining -= 1
        raise MenuImportVision::TransientError, "HTTP 429"
      end

      payload
    end

    perform_enqueued_jobs only: MenuImportJob do
      imports.each { |import| MenuImportJob.perform_later(import) }
    end

    imports.each do |import|
      import.reload
      assert import.draft?, "import #{import.id} doit aboutir au brouillon (statut #{import.status})"
      assert_equal 2, import.draft["categories"][0]["items"].size
    end
    assert_equal 4, @restaurant.menu_imports.count
    assert_equal 5, @client.calls.size, "4 succès + 1 tentative transitoire rejouée"
  end

  test "abandon pendant l'appel vision : le job ne réécrit pas le brouillon" do
    import = create_import
    @client.handler = lambda do
      import.update!(status: "abandoned")
      payload
    end

    MenuImportJob.perform_now(import)

    import.reload
    assert import.abandoned?
    assert_equal({}, import.draft)
  end

  test "abandon pendant l'appel vision puis InvalidResponse : l'import reste abandonné" do
    import = create_import
    @client.handler = lambda do
      import.update!(status: "abandoned")
      raise MenuImportVision::InvalidResponse, "Réponse d'extraction non-JSON."
    end

    MenuImportJob.perform_now(import)

    import.reload
    assert import.abandoned?, "l'échec du job ne doit pas écraser l'abandon"
    assert_equal({}, import.draft)
    assert_nil import.error_code
  end

  test "abandon pendant l'appel vision puis timeout (retries épuisés) : l'import reste abandonné" do
    import = create_import
    @client.handler = lambda do
      import.update!(status: "abandoned")
      raise MenuImportVision::TimeoutError, "Délai d'extraction dépassé."
    end

    perform_enqueued_jobs only: MenuImportJob do
      MenuImportJob.perform_later(import)
    end

    import.reload
    assert import.abandoned?, "les retries ne doivent pas écraser l'abandon"
    assert_equal({}, import.draft)
    assert_nil import.error_code
    assert_equal 1, @client.calls.size, "le retry ne retraite pas un import abandonné"
  end

  test "un import failed peut être relancé par le job et aboutir en brouillon" do
    @client.handler = -> { raise MenuImportVision::InvalidResponse, "Réponse illisible." }
    import = create_import
    MenuImportJob.perform_now(import)
    assert import.reload.failed?

    @client.handler = -> { payload }
    MenuImportJob.perform_now(import)

    import.reload
    assert import.draft?, "mark_processing! depuis failed doit être autorisé"
    assert_equal 1, import.draft["categories"].size
    assert_nil import.error_code
  end

  test "un import abandonné ou publié n'est pas retraité par le job" do
    import = create_import(status: "abandoned")
    MenuImportJob.perform_now(import)
    assert import.reload.abandoned?
    assert_empty @client.calls

    import.update!(status: "published")
    MenuImportJob.perform_now(import)
    assert import.reload.published?
    assert_empty @client.calls
  end
end
