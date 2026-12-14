require "test_helper"

# Tests de rendu des partials du design system (app/views/shared/ui/).
# Objectif : vérifier le HTML réellement produit (attributs, contenu, échappement),
# pas seulement l'existence des fichiers.
class SharedUiPartialsTest < ActionView::TestCase
  def fragment(html)
    Nokogiri::HTML::DocumentFragment.parse(html)
  end

  # --- _input ---------------------------------------------------------------
  test "_input rend type, name, id et classe sur l'élément input" do
    html = render partial: "shared/ui/input", locals: { name: "dish_name", label: "Nom du plat" }
    node = fragment(html).at_css("input")

    assert node, "un <input> doit être rendu"
    assert_equal "text", node["type"]
    assert_equal "dish_name", node["name"]
    assert_equal "dish-name", node["id"]
    assert_includes node["class"], "min-h-11"
    assert_equal "dish-name", fragment(html).at_css("label")["for"]
    refute_includes html, "{type:"
    assert_includes node["class"], "placeholder:text-ink-soft"
  end

  test "_input en erreur expose aria-invalid et aria-describedby" do
    html = render partial: "shared/ui/input",
                  locals: { name: "dish_name", hint: "Obligatoire", error: "Champ requis" }
    node = fragment(html).at_css("input")

    assert_equal "true", node["aria-invalid"]
    assert_equal "dish-name-hint dish-name-error", node["aria-describedby"]
    assert_includes fragment(html).to_html, "Champ requis"
  end

  test "_input disabled rend l'attribut disabled et value" do
    html = render partial: "shared/ui/input",
                  locals: { name: "dish_name", value: "Pizza", disabled: true }
    node = fragment(html).at_css("input")

    assert node.key?("disabled")
    assert_equal "Pizza", node["value"]
  end

  # --- _textarea ------------------------------------------------------------
  test "_textarea rend name, id, rows et contenu échappé, placeholder AA" do
    html = render partial: "shared/ui/textarea",
                  locals: { name: "note", label: "Note", value: "<b>sans piment</b>", rows: 4 }
    node = fragment(html).at_css("textarea")

    assert_equal "note", node["name"]
    assert_equal "note", node["id"]
    assert_equal "4", node["rows"]
    assert_includes node["class"], "placeholder:text-ink-soft"
    refute_includes html, "<b>sans piment</b>"
    assert_includes html, "&lt;b&gt;sans piment&lt;/b&gt;"
  end

  # --- _checkbox / _switch --------------------------------------------------
  test "_checkbox rend une case à cocher avec name, id et value" do
    html = render partial: "shared/ui/checkbox",
                  locals: { name: "accept_terms", label: "J'accepte", checked: true, value: "1" }
    node = fragment(html).at_css("input")

    assert_equal "checkbox", node["type"]
    assert_equal "accept_terms", node["name"]
    assert_equal "accept-terms", node["id"]
    assert_equal "1", node["value"]
    assert node.key?("checked")
    assert_equal "accept-terms", fragment(html).at_css("label")["for"]
    refute_includes html, "{type:"
  end

  test "_switch rend une case à cocher native avec name et id" do
    html = render partial: "shared/ui/switch", locals: { name: "sold_out", label: "Épuisé" }
    node = fragment(html).at_css("input")

    assert_equal "checkbox", node["type"]
    assert_equal "sold_out", node["name"]
    assert_equal "sold-out", node["id"]
    assert_includes node["class"], "peer sr-only"
    refute_includes html, "{type:"
  end

  # --- _quantity_stepper ----------------------------------------------------
  test "_quantity_stepper rend un input number et les boutons ± actifs" do
    html = render partial: "shared/ui/quantity_stepper", locals: { name: "qty", value: 2, min: 1, max: 5 }
    doc = fragment(html)
    input = doc.at_css("input[type='number']")
    buttons = doc.css("button")

    assert_equal "qty", input["name"]
    assert_equal "qty", input["id"]
    assert_equal "2", input["value"]
    assert_equal "1", input["min"]
    assert_equal "5", input["max"]
    assert_equal 2, buttons.size
    assert_equal "−", buttons[0].text
    assert_equal "+", buttons[1].text
    refute buttons[0].key?("disabled")
    refute buttons[1].key?("disabled")
    refute_includes html, "{type:"
  end

  test "_quantity_stepper désactive les boutons aux bornes" do
    bas = fragment(render partial: "shared/ui/quantity_stepper", locals: { value: 0, min: 0, max: 3 })
    assert bas.css("button")[0].key?("disabled"), "« − » disabled à min"
    refute bas.css("button")[1].key?("disabled")

    haut = fragment(render partial: "shared/ui/quantity_stepper", locals: { value: 3, min: 0, max: 3 })
    refute haut.css("button")[0].key?("disabled")
    assert haut.css("button")[1].key?("disabled"), "« + » disabled à max"
  end

  # --- _bottom_sheet / _modal ----------------------------------------------
  test "_bottom_sheet sans open n'expose pas l'attribut open" do
    html = render partial: "shared/ui/bottom_sheet", locals: { id: "sheet-1", title: "Options" }
    dialog = fragment(html).at_css("dialog")

    assert_equal "sheet-1", dialog["id"]
    refute dialog.key?("open")
  end

  test "_bottom_sheet avec open: true expose l'attribut HTML open" do
    html = render partial: "shared/ui/bottom_sheet",
                  locals: { id: "sheet-1", title: "Options", open: true, inline: true }
    dialog = fragment(html).at_css("dialog")

    assert dialog.key?("open"), "l'attribut open doit être présent"
    assert_includes dialog["class"], "bottom-sheet--inline"
    refute_includes dialog["class"].to_s.split, "open"
  end

  test "_bottom_sheet sans titre garde le bouton Fermer" do
    html = render partial: "shared/ui/bottom_sheet", locals: { id: "sheet-2", open: true }
    button = fragment(html).at_css("button[aria-label='Fermer']")

    assert button, "le bouton Fermer doit être rendu même sans titre"
  end

  test "_modal avec open: true expose l'attribut HTML open" do
    html = render partial: "shared/ui/modal", locals: { id: "modal-1", title: "Confirmer", open: true }
    dialog = fragment(html).at_css("dialog")

    assert dialog.key?("open")
    assert_equal "modal-1", dialog["id"]
  end

  test "_modal sans open n'expose pas l'attribut open" do
    dialog = fragment(render partial: "shared/ui/modal", locals: { id: "modal-1", title: "Confirmer" }).at_css("dialog")

    refute dialog.key?("open")
  end

  # --- _button --------------------------------------------------------------
  test "_button avec href rend un lien" do
    node = fragment(render partial: "shared/ui/button", locals: { label: "Voir", href: "/menu" }).at_css("a")

    assert node
    assert_equal "/menu", node["href"]
    assert_includes node.text, "Voir"
  end

  test "_button loading rend un bouton disabled aria-busy sans href" do
    html = render partial: "shared/ui/button",
                  locals: { label: "Envoi", href: "/orders", loading: true }
    doc = fragment(html)
    button = doc.at_css("button")

    assert button, "loading doit rendre un <button>"
    refute doc.at_css("a"), "pas de lien quand loading"
    assert button.key?("disabled")
    assert_equal "true", button["aria-busy"]
    assert_includes button.text, "Envoi"
  end

  test "_button disabled rend l'attribut disabled et aria-disabled" do
    node = fragment(render partial: "shared/ui/button", locals: { label: "Valider", disabled: true }).at_css("button")

    assert node.key?("disabled")
    assert_equal "true", node["aria-disabled"]
  end

  # --- _status_pill / _price / _order_number -------------------------------
  test "_status_pill rend les 4 libellés français" do
    { received: "Reçue", preparing: "En préparation", ready: "Prête", served: "Servie" }.each do |status, label|
      html = render partial: "shared/ui/status_pill", locals: { status: status }
      assert_includes html, label, "statut #{status} → #{label}"
    end
  end

  test "_price formate en euros avec centimes" do
    html = render partial: "shared/ui/price", locals: { amount: 10.90, ttc: true }

    assert_includes html, "10,90 €"
    assert_includes html, "TTC"
  end

  test "_order_number complète le numéro sur 3 chiffres" do
    assert_includes render(partial: "shared/ui/order_number", locals: { number: 42 }), "#042"
    assert_includes render(partial: "shared/ui/order_number", locals: { number: "042" }), "#042"
  end

  # --- échappement ----------------------------------------------------------
  test "les labels de partials sont échappés" do
    payload = "<script>alert(1)</script>"
    html = render partial: "shared/ui/input", locals: { name: "dish", label: payload }

    refute_includes html, payload
    assert_includes html, "&lt;script&gt;alert(1)&lt;/script&gt;"
  end

  test "_button échappe son label" do
    html = render partial: "shared/ui/button", locals: { label: "<img src=x onerror=alert(1)>" }

    refute_includes html, "<img src=x"
    assert_includes html, "&lt;img src=x onerror=alert(1)&gt;"
  end
end
