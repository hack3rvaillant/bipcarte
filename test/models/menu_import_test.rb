require "test_helper"

class MenuImportTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @restaurant = restaurants(:bipcarte)
    @import = @restaurant.menu_imports.new(status: "draft", draft: draft_payload)
    @import.file.attach(io: File.open(file_fixture("plat.jpg")), filename: "carte.jpg", content_type: "image/jpeg")
    @import.save!
  end

  def draft_payload
    {
      "categories" => [
        { "name" => "Kebabs", "items" => [
          { "uid" => "u1", "name" => "Kebab classique", "description" => "Viande, crudités", "price_cents" => 850,
            "station" => "cuisine", "options" => [
              { "name" => "Sauce", "required" => true, "min_sel" => 1, "max_sel" => 1,
                "options" => [ { "name" => "Blanche", "price_delta_cents" => 0 },
                               { "name" => "Biggy", "price_delta_cents" => 50 } ] }
            ] },
          { "uid" => "u2", "name" => "Coca 33 cl", "description" => "", "price_cents" => 250,
            "station" => "bar", "options" => [] }
        ] }
      ]
    }
  end

  test "publish! crée catégories, plats et options en transaction puis marque publié" do
    assert_difference -> { @restaurant.categories.count } => 1,
                      -> { @restaurant.menu_items.count } => 2,
                      -> { OptionGroup.count } => 1,
                      -> { Option.count } => 2 do
      assert @import.publish!
    end

    assert @import.reload.published?
    categorie = @restaurant.categories.find_by!(name: "Kebabs")
    kebab = categorie.menu_items.find_by!(name: "Kebab classique")
    assert_equal 850, kebab.price_cents
    assert_equal "cuisine", kebab.station
    assert_equal "Viande, crudités", kebab.description
    groupe = kebab.option_groups.find_by!(name: "Sauce")
    assert groupe.required?
    assert_equal [ [ "Blanche", 0 ], [ "Biggy", 50 ] ],
                 groupe.options.map { |o| [ o.name, o.price_delta_cents ] }

    coca = categorie.menu_items.find_by!(name: "Coca 33 cl")
    assert_equal "bar", coca.station
    assert_nil coca.description
  end

  test "publish! réutilise la catégorie existante du même nom et ajoute en fin de liste" do
    existante = @restaurant.categories.create!(name: "Kebabs", position: 0)
    existant = @restaurant.menu_items.create!(category: existante, name: "Ancien kebab", price_cents: 700, position: 0)

    assert_difference -> { @restaurant.categories.count } => 0,
                      -> { @restaurant.menu_items.count } => 2 do
      assert @import.publish!
    end

    assert_equal 1, existante.menu_items.where(name: "Kebab classique").count
    nouveau = existante.menu_items.find_by!(name: "Kebab classique")
    assert_operator nouveau.position, :>, existant.reload.position
  end

  test "publish! refuse un import qui n'est pas en brouillon" do
    @import.update!(status: "failed")
    assert_no_difference -> { @restaurant.menu_items.count } do
      assert_not @import.publish!
    end
  end

  test "publication concurrente (objet en mémoire périmé) : une seule série de plats créée" do
    # Simule deux POST « Publier » simultanés : `concurrent` a lu le statut draft
    # avant que `@import` ne publie, puis appelle publish! sous le verrou restaurant.
    concurrent = MenuImport.find(@import.id)
    assert @import.publish!

    assert_no_difference -> { @restaurant.categories.count },
                         -> { @restaurant.menu_items.count } do
      assert_not concurrent.publish!
    end
    assert concurrent.reload.published?
    assert concurrent.errors[:base].any?
    assert_equal 2, @restaurant.menu_items.count
  end

  test "publish! refuse un brouillon vide" do
    @import.update!(draft: { "categories" => [] })
    assert_not @import.publish!
    assert @import.errors[:base].any?
    assert @import.reload.draft?
  end

  test "publish! fait rollback complet si un plat est invalide (transaction)" do
    @import.update!(draft: {
      "categories" => [
        { "name" => "Nouvelle catégorie", "items" => [
          { "uid" => "u1", "name" => "Plat valide", "price_cents" => 500, "station" => "cuisine" },
          { "uid" => "u2", "name" => "Plat cassé", "price_cents" => nil, "station" => "cuisine" }
        ] }
      ]
    })

    assert_no_difference -> { @restaurant.categories.count },
                         -> { @restaurant.menu_items.count } do
      assert_not @import.publish!
    end
    assert @import.reload.draft?
    assert @import.errors[:base].any?
  end

  test "publish! purge le fichier source après publication" do
    assert @import.publish!
    perform_enqueued_jobs(only: ActiveStorage::PurgeJob)
    assert_not @import.reload.file.attached?
  end

  test "abandon! ne touche pas la carte, marque abandonné et purge le fichier" do
    assert_no_difference -> { Category.count },
                         -> { MenuItem.count } do
      assert @import.abandon!
    end
    assert @import.reload.abandoned?
    perform_enqueued_jobs only: ActiveStorage::PurgeJob
    assert_not @import.reload.file.attached?
  end

  test "abandon! refuse un import déjà publié ou déjà abandonné" do
    assert @import.publish!
    assert_not @import.abandon!
    assert @import.reload.published?, "un import publié ne redevient jamais abandonné"

    @import.update!(status: "abandoned")
    assert_not @import.abandon!
    assert @import.reload.abandoned?
  end

  test "mark_failed_if_processing! ne réécrit pas un import abandonné ou publié" do
    error = MenuImportVision::TimeoutError.new("Délai dépassé")

    @import.update!(status: "abandoned", draft: {})
    assert_not @import.mark_failed_if_processing!(error)
    assert @import.reload.abandoned?
    assert_equal({}, @import.draft)

    @import.update!(status: "processing")
    assert @import.mark_failed_if_processing!(error)
    assert @import.reload.failed?
    assert_equal "timeout", @import.error_code
  end

  test "mark_failed! vide le brouillon et expose manual_entry_required" do
    @import.mark_failed!(MenuImportVision::TimeoutError.new("Délai dépassé"))
    @import.reload
    assert @import.failed?
    assert @import.manual_entry_required?
    assert_equal({}, @import.draft)
    assert_equal "timeout", @import.error_code
    assert_match(/momentanément indisponible/, @import.error_message)

    {
      MenuImportVision::NotConfigured.new("clé absente") => "not_configured",
      MenuImportVision::InvalidResponse.new("illisible") => "invalid_response",
      MenuImportVision::TransientError.new("HTTP 500") => "vision_unavailable",
      StandardError.new("boom") => "unexpected_error"
    }.each do |error, code|
      @import.mark_failed!(error)
      assert_equal code, @import.reload.error_code
      assert @import.error_message.present?
      assert_equal({}, @import.draft)
    end
  end

  test "abandon! et publish! sans fichier attaché ne tentent aucune purge" do
    sans_fichier = @restaurant.menu_imports.create!(status: "draft", draft: draft_payload)
    assert sans_fichier.abandon!
    assert sans_fichier.reload.abandoned?

    autre = @restaurant.menu_imports.create!(status: "draft", draft: draft_payload)
    assert autre.publish!
    assert autre.reload.published?
  end

  test "publish! force le poste cuisine quand la station du brouillon est inconnue" do
    @import.update!(draft: { "categories" => [ { "name" => "Kebabs", "items" => [
      { "uid" => "u1", "name" => "Plat mystère", "price_cents" => 500, "station" => "plonge" }
    ] } ] })

    assert @import.publish!
    plat = @restaurant.menu_items.find_by!(name: "Plat mystère")
    assert_equal "cuisine", plat.station
  end

  test "les statuts inconnus sont refusés" do
    @import.status = "inconnu"
    assert_not @import.valid?
  end

  test "item_needs_review? signale nom vide, nom blanc et prix nil, mais pas un prix à 0" do
    assert MenuImport.item_needs_review?({ "name" => "   ", "price_cents" => 0 })
    assert MenuImport.item_needs_review?({ "name" => "Plat", "price_cents" => nil })
    assert MenuImport.item_needs_review?({ "name" => "", "price_cents" => 500 })
    assert MenuImport.item_needs_review?({ "needs_review" => true, "name" => "Plat", "price_cents" => 500 })
    assert_not MenuImport.item_needs_review?({ "name" => "Plat", "price_cents" => 0 })
  end
end
