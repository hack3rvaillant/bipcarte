require "test_helper"
require "nokogiri"

class AdminTablesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @restaurant = restaurants(:bipcarte)
  end

  # --- Autorisation (auth gérant COM-9) : aucune route tables sans session ---

  test "toutes les routes /admin/tables sans session renvoient 302 vers /admin/login sans écriture" do
    table = @restaurant.tables.create!(label: "Table 1")

    get "/admin/tables"
    assert_redirected_to "/admin/login"

    get "/admin/tables/new"
    assert_redirected_to "/admin/login"

    get "/admin/tables/print"
    assert_redirected_to "/admin/login"

    assert_no_difference -> { Table.count } do
      post "/admin/tables", params: { table: { label: "Intruse" } }
    end
    assert_redirected_to "/admin/login"

    get "/admin/tables/#{table.id}/edit"
    assert_redirected_to "/admin/login"

    patch "/admin/tables/#{table.id}", params: { table: { label: "Renommée" } }
    assert_redirected_to "/admin/login"
    assert_equal "Table 1", table.reload.label

    assert_no_difference -> { Table.count } do
      delete "/admin/tables/#{table.id}"
    end
    assert_redirected_to "/admin/login"
    assert Table.exists?(table.id)
  end


  # --- Liste ---

  test "GET /admin/tables liste les tables du restaurant avec leur URL stable" do
    active = @restaurant.tables.create!(label: "Table 1", active: true)
    inactive = @restaurant.tables.create!(label: "Table 2", active: false)
    autre_resto = Restaurant.create!(name: "Autre", slug: "autre-resto")
    autre_resto.tables.create!(label: "Table 99")

    sign_in_as
    get "/admin/tables"

    assert_response :success
    assert_select "h1", "Tables"
    assert_select "tr[data-table-id]", count: 2
    assert_select "tr[data-table-id='#{active.id}']", text: /Table 1/
    assert_select "tr[data-table-id='#{inactive.id}']", text: /Table 2/
    assert_select "tr[data-table-id='#{active.id}']", text: /Active/
    assert_select "tr[data-table-id='#{inactive.id}']", text: /Inactive/
    assert_includes response.body, "/r/#{@restaurant.slug}/t/#{active.token}"
    assert_includes response.body, "/r/#{@restaurant.slug}/t/#{inactive.token}"
    assert_not_includes response.body, "Table 99"
    assert_select "a[href='/admin/tables/print']"
  end

  test "GET /admin/tables ne fait pas de requête par table (pas de N+1)" do
    @restaurant.tables.create!(label: "Table 1")
    sign_in_as
    une_table = count_queries { get "/admin/tables" }

    9.times { |i| @restaurant.tables.create!(label: "Table B#{i}") }
    dix_tables = count_queries { get "/admin/tables" }

    assert_response :success
    assert_equal une_table, dix_tables
  end

  # --- Création ---

  test "GET /admin/tables/new affiche le formulaire de création" do
    sign_in_as
    get "/admin/tables/new"

    assert_response :success
    assert_select "h1", "Nouvelle table"
    assert_select "form[action='/admin/tables']"
    assert_select "input[name='table[label]']"
    assert_select "input[type='checkbox'][name='table[active]'][checked='checked']"
  end

  test "POST /admin/tables crée une table avec un token stable" do
    sign_in_as

    assert_difference -> { Table.count }, 1 do
      post "/admin/tables", params: { table: { label: "Terrasse 3" } }
    end

    assert_redirected_to "/admin/tables"
    table = Table.last
    assert_equal "Terrasse 3", table.label
    assert_equal @restaurant.id, table.restaurant_id
    assert_predicate table.token, :present?
    assert_equal 128, Base64.urlsafe_decode64(table.token).bytesize * 8

    follow_redirect!
    assert_select "p[role='status']", text: /Terrasse 3/
  end

  test "POST /admin/tables refuse un libellé vide sans créer de table" do
    sign_in_as

    assert_no_difference -> { Table.count } do
      post "/admin/tables", params: { table: { label: "  " } }
    end

    assert_response :unprocessable_entity
    assert_select ".bip-form-errors[role='alert']", text: /Label/
  end

  test "POST /admin/tables refuse un libellé déjà utilisé dans le restaurant" do
    @restaurant.tables.create!(label: "Table 1")
    sign_in_as

    assert_no_difference -> { Table.count } do
      post "/admin/tables", params: { table: { label: "Table 1" } }
    end

    assert_response :unprocessable_entity
  end

  test "POST /admin/tables ignore tout paramètre token envoyé par le client" do
    sign_in_as

    post "/admin/tables", params: { table: { label: "Table 8", token: "token-forge" } }

    assert_redirected_to "/admin/tables"
    assert_not_equal "token-forge", Table.last.token
  end

  # --- Édition : label et active seulement, jamais le token ---

  test "PATCH /admin/tables/:id change le libellé sans toucher au token ni à l'URL" do
    table = @restaurant.tables.create!(label: "Table 1")
    token = table.token

    sign_in_as
    patch "/admin/tables/#{table.id}", params: { table: { label: "Comptoir 1" } }

    assert_redirected_to "/admin/tables"
    table.reload
    assert_equal "Comptoir 1", table.label
    assert_equal token, table.token
  end

  test "PATCH /admin/tables/:id désactive la table sans changer le token ni l'URL" do
    table = @restaurant.tables.create!(label: "Table 1", active: true)
    token = table.token
    url = "/r/#{@restaurant.slug}/t/#{token}"

    sign_in_as
    patch "/admin/tables/#{table.id}", params: { table: { active: false } }

    assert_redirected_to "/admin/tables"
    table.reload
    assert_not table.active
    assert_equal token, table.token
    assert_equal url, table.scan_path
  end

  test "PATCH /admin/tables/:id ignore un token forgé par le client" do
    table = @restaurant.tables.create!(label: "Table 1")
    token = table.token

    sign_in_as
    patch "/admin/tables/#{table.id}", params: { table: { label: "Table 1", token: "token-forge" } }

    assert_redirected_to "/admin/tables"
    assert_equal token, table.reload.token
  end

  test "PATCH /admin/tables/:id refuse un libellé vide" do
    table = @restaurant.tables.create!(label: "Table 1")

    sign_in_as
    patch "/admin/tables/#{table.id}", params: { table: { label: "" } }

    assert_response :unprocessable_entity
    assert_equal "Table 1", table.reload.label
  end

  test "GET /admin/tables/:id/edit affiche le formulaire d'édition" do
    table = @restaurant.tables.create!(label: "Table 1", active: false)

    sign_in_as
    get "/admin/tables/#{table.id}/edit"

    assert_response :success
    assert_select "form[action='/admin/tables/#{table.id}']"
    assert_select "input[name='table[label]'][value='Table 1']"
    assert_select "input[type='checkbox'][name='table[active]']"
  end

  # --- Suppression ---

  test "DELETE /admin/tables/:id supprime une table sans commande" do
    table = @restaurant.tables.create!(label: "Table 1")
    sign_in_as

    assert_difference -> { Table.count }, -1 do
      delete "/admin/tables/#{table.id}"
    end

    assert_redirected_to "/admin/tables"
    follow_redirect!
    assert_select "p[role='status']", text: /Table 1/
  end

  test "DELETE /admin/tables/:id est refusé si la table porte une commande" do
    table = @restaurant.tables.create!(label: "Table 1")
    @restaurant.orders.create!(table: table)
    sign_in_as

    assert_no_difference -> { Table.count } do
      delete "/admin/tables/#{table.id}"
    end

    assert_redirected_to "/admin/tables"
    assert Table.exists?(table.id)
    follow_redirect!
    assert_select "[role='alert']", text: /commande/i
    assert_select "[role='alert']", count: 1, text: /commande/i
  end

  # --- Planche A4 imprimable ---

  test "GET /admin/tables/print ne contient que les tables actives avec leur URL exacte" do
    active_one = @restaurant.tables.create!(label: "Table 1", active: true)
    active_two = @restaurant.tables.create!(label: "Table 2", active: true)
    inactive = @restaurant.tables.create!(label: "Table 3", active: false)

    sign_in_as
    get "/admin/tables/print"

    assert_response :success
    assert_select "article.qr-label", count: 2
    assert_select "article.qr-label[data-table-id='#{active_one.id}']", text: /Table 1 — Scannez pour commander/
    assert_select "article.qr-label[data-table-id='#{active_two.id}']", text: /Table 2 — Scannez pour commander/
    assert_select "article.qr-label[data-table-id='#{inactive.id}']", count: 0
    assert_select "article.qr-label", text: /Kebab du Coin/
    assert_select "button.print-button", text: /Imprimer/

    expected_one = "http://www.example.com/r/#{@restaurant.slug}/t/#{active_one.token}"
    expected_two = "http://www.example.com/r/#{@restaurant.slug}/t/#{active_two.token}"
    assert_select "article.qr-label[data-table-id='#{active_one.id}']", count: 1 do |articles|
      assert_equal expected_one, articles.first["data-qr-url"]
    end
    assert_includes response.body, TableQrCode.new(expected_one).svg
    assert_includes response.body, TableQrCode.new(expected_two).svg
    assert_not_includes response.body, TableQrCode.new("http://www.example.com/r/#{@restaurant.slug}/t/#{inactive.token}").svg
  end

  test "GET /admin/tables/print rend un SVG bien formé par table active" do
    @restaurant.tables.create!(label: "Table 1", active: true)
    @restaurant.tables.create!(label: "Table 2", active: true)

    sign_in_as
    get "/admin/tables/print"

    svgs = response.body.scan(%r{<svg[^>]*>.*?</svg>}m)
    assert_equal 2, svgs.size
    svgs.each do |svg|
      document = Nokogiri::XML(svg) { |config| config.strict }
      assert_equal "svg", document.root.name
      assert_present document.root.at_xpath("svg:path", "svg" => "http://www.w3.org/2000/svg")
    end
  end

  test "GET /admin/tables/print affiche le logo si le restaurant en a un" do
    @restaurant.update!(logo_url: "https://cdn.example.com/logo.png")
    @restaurant.tables.create!(label: "Table 1", active: true)

    sign_in_as
    get "/admin/tables/print"

    assert_select "img.sheet-logo[src='https://cdn.example.com/logo.png']"
  end

  test "GET /admin/tables/print n'affiche pas d'image si le restaurant n'a pas de logo" do
    @restaurant.tables.create!(label: "Table 1", active: true)

    sign_in_as
    get "/admin/tables/print"

    assert_select "img.sheet-logo", count: 0
    assert_select "article.qr-label", count: 1
  end

  test "GET /admin/tables/print est vide (mais 200) sans table active" do
    @restaurant.tables.create!(label: "Table 1", active: false)

    sign_in_as
    get "/admin/tables/print"

    assert_response :success
    assert_select "article.qr-label", count: 0
    assert_select ".print-empty", text: /Aucune table active/
  end

  test "deux générations successives de la planche gardent exactement les mêmes tokens et SVG" do
    table = @restaurant.tables.create!(label: "Table 1", active: true)
    token = table.token

    sign_in_as
    get "/admin/tables/print"
    première_planche = response.body

    get "/admin/tables/print"

    assert_equal token, table.reload.token
    assert_equal première_planche, response.body
  end

  test "GET /admin/tables/print ne fait pas de requête par table (pas de N+1)" do
    @restaurant.tables.create!(label: "Table 1", active: true)
    sign_in_as
    une_table = count_queries { get "/admin/tables/print" }

    9.times { |i| @restaurant.tables.create!(label: "Table B#{i}", active: true) }
    dix_tables = count_queries { get "/admin/tables/print" }

    assert_response :success
    assert_equal une_table, dix_tables
  end

  private
    def assert_present(value, message = "valeur attendue non vide")
      assert value.present?, message
    end
end
