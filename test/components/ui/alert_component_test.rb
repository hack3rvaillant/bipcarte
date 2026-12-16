require "components/component_test_case"

module Ui
  class AlertComponentTest < ComponentTestCase
    test "info a le rôle status" do
      render_inline(AlertComponent.new(variant: :info, title: "Information", message: "Commande reçue."))

      assert_selector "[role='status'].bg-info-soft"
      assert_selector "p.font-bold", text: "Information"
      assert_selector "p.font-normal", text: "Commande reçue."
    end

    test "warning et danger ont le rôle alert" do
      render_inline(AlertComponent.new(variant: :warning, message: "À régler au comptoir"))
      assert_selector "[role='alert'].bg-warning-soft"

      render_inline(AlertComponent.new(variant: :danger, message: "Erreur"))
      assert_selector "[role='alert'].bg-danger-soft"
    end

    test "success et contenu en bloc" do
      render_inline(AlertComponent.new(variant: :success, classes: "mb-4")) do
        "Commande envoyée"
      end

      assert_selector "[role='status'].bg-success-soft.mb-4", text: "Commande envoyée"
    end

    test "id optionnel exposé pour aria-describedby" do
      render_inline(AlertComponent.new(variant: :danger, message: "Erreur", id: "login-error"))

      assert_selector "div#login-error[role='alert']", text: "Erreur"
    end

    test "sans id, aucun attribut id rendu" do
      render_inline(AlertComponent.new(variant: :success, message: "ok"))

      assert_selector "div[role='status']", text: "ok"
      assert_no_selector "[id]"
    end
  end
end
