require "test_helper"

# COM-85 — state machine AASM des imports de carte (F31).
# Persistée sur la colonne string `status` existante, sans migration.
class MenuImportStateMachineTest < ActiveSupport::TestCase
  setup do
    @restaurant = restaurants(:bipcarte)
    @import = @restaurant.menu_imports.create!(status: "pending")
  end

  def build_import(status)
    @restaurant.menu_imports.create!(status: status)
  end

  test "la state machine AASM persiste sur status avec les 6 états et pending initial" do
    assert_equal :status, MenuImport.aasm.attribute_name
    assert_equal %i[pending processing draft failed abandoned published], MenuImport.aasm.states.map(&:name)
    assert_equal :pending, MenuImport.new.aasm.current_state
    assert_equal :pending, @import.aasm.current_state
  end

  test "les événements AASM permis reflètent le cycle de vie de l'import" do
    assert_equal %i[start_processing mark_abandoned], permitted_events(build_import("pending"))
    assert_equal %i[start_processing complete_draft fail_import mark_abandoned], permitted_events(build_import("processing"))
    assert_equal %i[fail_import mark_abandoned mark_published], permitted_events(build_import("draft"))
    assert_equal %i[start_processing fail_import mark_abandoned], permitted_events(build_import("failed"))
    assert_empty permitted_events(build_import("abandoned"))
    assert_empty permitted_events(build_import("published"))
  end

  test "mark_processing! accepte pending, processing (retry) et failed, et efface les erreurs" do
    @import.assign_attributes(error_code: "timeout", error_message: "ancienne erreur")

    @import.mark_processing!
    assert_equal "processing", @import.reload.status
    assert_nil @import.error_code
    assert_nil @import.error_message

    @import.mark_processing!
    assert_equal "processing", @import.reload.status

    failed = build_import("failed")
    failed.mark_processing!
    assert_equal "processing", failed.reload.status
  end

  test "mark_processing! refuse draft, abandoned et published" do
    %w[draft abandoned published].each do |status|
      import = build_import(status)
      assert_raises(AASM::InvalidTransition) { import.mark_processing! }
      assert_equal status, import.reload.status
    end
  end

  test "mark_draft! n'accepte que processing" do
    processing = build_import("processing")
    processing.mark_draft!("categories" => [])

    assert_equal "draft", processing.reload.status
    assert_equal({ "categories" => [] }, processing.draft)

    [ "pending", "draft", "failed", "abandoned", "published" ].each do |status|
      import = build_import(status)
      assert_raises(AASM::InvalidTransition) { import.mark_draft!({ "categories" => [] }) }
      assert_equal status, import.reload.status
    end
  end

  test "mark_failed! accepte processing, draft et failed de façon répétée" do
    processing = build_import("processing")
    processing.mark_failed!(MenuImportVision::TimeoutError.new("Délai dépassé"))
    assert processing.reload.failed?
    assert_equal "timeout", processing.error_code
    assert_equal({}, processing.draft)

    draft = build_import("draft")
    draft.mark_failed!(MenuImportVision::InvalidResponse.new("illisible"))
    assert_equal "invalid_response", draft.reload.error_code

    processing.mark_failed!(MenuImportVision::NotConfigured.new("clé absente"))
    assert_equal "not_configured", processing.reload.error_code
    assert_equal "failed", processing.aasm.from_state.to_s
  end

  test "mark_failed! refuse abandoned et published" do
    %w[abandoned published].each do |status|
      import = build_import(status)
      assert_raises(AASM::InvalidTransition) { import.mark_failed!(StandardError.new("boom")) }
      assert_equal status, import.reload.status
      assert_nil import.error_code
    end
  end

  test "abandon! accepte les 4 statuts abandonnables et refuse published/abandoned" do
    %w[pending processing draft failed].each do |status|
      import = build_import(status)
      assert import.abandon!, "abandon! doit réussir depuis #{status}"
      assert import.reload.abandoned?
      assert_equal :abandoned, import.aasm.current_state
    end

    %w[published abandoned].each do |status|
      import = build_import(status)
      assert_not import.abandon!
      assert_equal status, import.reload.status
    end
  end

  test "publish! fait passer draft à published via AASM et refuse les autres statuts" do
    draft = @restaurant.menu_imports.create!(status: "draft", draft: {
      "categories" => [ { "name" => "Test AASM", "items" => [
        { "uid" => "u1", "name" => "Plat AASM", "price_cents" => 500, "station" => "cuisine" }
      ] } ]
    })
    assert draft.publish!
    assert_equal :published, draft.reload.aasm.current_state

    %w[pending processing failed abandoned published].each do |status|
      import = build_import(status)
      assert_not import.publish!
      assert_equal status, import.reload.status
    end
  end

  test "les événements AASM ne sont pas une porte d'entrée publique" do
    %i[start_processing! complete_draft! fail_import! mark_abandoned! mark_published!].each do |event|
      assert_raises(NoMethodError) { @import.public_send(event) }
    end
    assert_equal "pending", @import.reload.status
  end

  private
    def permitted_events(import)
      import.aasm.events(permitted: true).map(&:name)
    end
end
