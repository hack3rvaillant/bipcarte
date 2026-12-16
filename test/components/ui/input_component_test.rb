require "components/component_test_case"

module Ui
  class InputComponentTest < ComponentTestCase
    test "label, id dérivé du name et valeur" do
      render_inline(InputComponent.new(name: "dish_name", label: "Nom du plat", value: "Kebab galette"))

      assert_selector "label[for='dish-name']", text: "Nom du plat"
      assert_selector "input#dish-name[name='dish_name'][type='text'][value='Kebab galette']"
      assert_selector "input.min-h-11.placeholder\\:text-ink-soft"
    end

    test "échappe le label injecté" do
      payload = "<script>alert(1)</script>"
      render_inline(InputComponent.new(name: "dish", label: payload))

      assert_no_selector "script"
      assert_includes rendered_content, "&lt;script&gt;alert(1)&lt;/script&gt;"
    end

    test "requis ajoute l'étoile et aria-required" do
      render_inline(InputComponent.new(name: "price", label: "Prix", required: true))

      assert_selector "label span.text-danger[aria-hidden='true']", text: "*"
      assert_selector "input[required][aria-required='true']"
    end

    test "hint et error reliés par aria-describedby" do
      render_inline(InputComponent.new(name: "price", label: "Prix", hint: "Deux décimales.", error: "Prix invalide."))

      assert_selector "input[aria-invalid='true'][aria-describedby='price-hint price-error'].border-danger"
      assert_selector "p#price-hint", text: "Deux décimales."
      assert_selector "p#price-error.text-danger", text: "Prix invalide."
    end

    test "autofocus et aria-describedby externe" do
      render_inline(InputComponent.new(name: "email", type: "email", label: "E-mail", autofocus: true,
                                       describedby: "login-error", hint: "Votre e-mail."))

      assert_selector "input#email[type='email'][autofocus][aria-describedby='email-hint login-error']"
    end

    test "disabled et options de saisie" do
      render_inline(InputComponent.new(name: "slug", type: "email", disabled: true, inputmode: "decimal",
                                       autocomplete: "email", maxlength: 40, placeholder: "ex@bipcarte.fr",
                                       classes: "extra", data: { controller: "x" }))

      assert_selector "input.opacity-60.cursor-not-allowed.extra[disabled][type='email'][inputmode='decimal'][autocomplete='email'][maxlength='40'][placeholder='ex@bipcarte.fr'][data-controller='x']"
    end

    test "champ numérique avec bornes min et max" do
      render_inline(InputComponent.new(name: "option_group[min_sel]", id: "option_group_min_sel", label: "Minimum",
                                       type: "number", min: 0, max: 5, value: 1, inputmode: "numeric"))

      assert_selector "label[for='option_group_min_sel']", text: "Minimum"
      assert_selector "input#option_group_min_sel[type='number'][min='0'][max='5'][value='1'][inputmode='numeric']"
    end

    test "attribut min pour les champs numériques" do
      render_inline(InputComponent.new(name: "kcal", label: "Calories (kcal)", type: "number", min: 0))

      assert_selector "input[name='kcal'][type='number'][min='0']"
    end
  end
end
