module Admin
  # Lien « Voir la carte client » (F30) à afficher depuis /admin/menu.
  module MenuPreviewHelper
    def client_menu_preview_link(restaurant)
      preview = ClientMenuPreview.new(restaurant)

      if preview.available?
        link_to "Voir la carte client", preview.path, target: "_blank", rel: "noopener"
      else
        safe_join([
          tag.span("Créez d'abord une table pour voir la carte client."),
          " ",
          link_to("Gérer les tables", ClientMenuPreview::TABLES_PATH)
        ])
      end
    end
  end
end
