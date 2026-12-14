require "components/component_test_case"

module Ui
  class StatusPillComponentTest < ComponentTestCase
    test "chaque statut affiche son libellé texte et sa couleur" do
      { received: [ "Reçue", "bg-info-soft" ],
        preparing: [ "En préparation", "bg-warning-soft" ],
        ready: [ "Prête", "bg-success-soft" ],
        served: [ "Servie", "bg-surface-strong" ] }.each do |status, (label, css_class)|
        render_inline(StatusPillComponent.new(status: status))

        assert_selector "span.#{css_class}", text: label
        assert_selector "span.size-2", count: 1
      end
    end

    test "statut inconnu : libellé brut et ton neutre" do
      render_inline(StatusPillComponent.new(status: :cancelled))

      assert_selector "span.bg-surface-strong", text: "cancelled"
    end

    test "taille sm" do
      render_inline(StatusPillComponent.new(status: :preparing, size: :sm))

      assert_selector "span.text-xs"
    end
  end
end
