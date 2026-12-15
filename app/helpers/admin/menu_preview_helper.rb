module Admin
  # Lien « Voir la carte client » (F30) à afficher depuis /admin/menu.
  module MenuPreviewHelper
    def client_menu_preview_link(restaurant, link_classes: nil)
      preview = ClientMenuPreview.new(restaurant)
      classes = link_classes || Ui::ButtonComponent.button_classes(variant: :secondary, size: :sm)

      if preview.available?
        link_to "Voir la carte client", preview.path, target: "_blank", rel: "noopener", class: classes
      else
        safe_join([
          tag.span("Créez d'abord une table pour voir la carte client.", class: "text-sm text-ink-soft"),
          " ",
          link_to("Gérer les tables", ClientMenuPreview::TABLES_PATH, class: classes)
        ])
      end
    end
  end
end
