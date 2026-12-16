require "components/component_test_case"

module Ui
  class FlashComponentTest < ComponentTestCase
    test "notice et alert explicites" do
      render_inline(FlashComponent.new(notice: "Carte mise à jour.", alert: "Erreur d'enregistrement."))

      assert_selector "[role='status'].bg-success-soft", text: "Carte mise à jour."
      assert_selector "[role='alert'].bg-danger-soft", text: "Erreur d'enregistrement."
    end

    test "lit flash[:notice] et flash[:alert] depuis un hash" do
      render_inline(FlashComponent.new(flash: { notice: "Enregistré." }))

      assert_selector "[role='status']", text: "Enregistré."
      assert_no_selector "[role='alert']"
    end

    test "notice: nil explicite masque flash[:notice]" do
      render_inline(FlashComponent.new(flash: { notice: "Ancien message." }, notice: nil))

      assert_no_selector "div"
    end

    test "ne rend rien si vide" do
      render_inline(FlashComponent.new(flash: {}))

      assert_no_selector "div"
    end

    test "identifiants optionnels notice_id et alert_id" do
      render_inline(FlashComponent.new(notice: "OK", alert: "Erreur", notice_id: "flash-notice", alert_id: "login-error"))

      assert_selector "div#flash-notice[role='status']", text: "OK"
      assert_selector "div#login-error[role='alert']", text: "Erreur"
    end

    test "sans identifiants, aucun attribut id rendu" do
      render_inline(FlashComponent.new(notice: "OK", alert: "Erreur"))

      assert_selector "[role='status']", text: "OK"
      assert_selector "[role='alert']", text: "Erreur"
      assert_no_selector "[id]"
    end
  end
end
