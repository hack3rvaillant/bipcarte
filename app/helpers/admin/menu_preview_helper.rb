module Admin
  # Lien « Voir la carte client » (F30) à afficher depuis /admin/menu.
  module MenuPreviewHelper
    def client_menu_preview_link(restaurant)
      preview = ClientMenuPreview.new(restaurant)

      if preview.available?
        link_to I18n.t("bipcarte.helpers.menu_preview.view_client_menu"), preview.path, target: "_blank", rel: "noopener"
      else
        safe_join([
          tag.span(I18n.t("bipcarte.helpers.menu_preview.no_table")),
          " ",
          link_to(I18n.t("bipcarte.helpers.menu_preview.manage_tables"), ClientMenuPreview::TABLES_PATH)
        ])
      end
    end
  end
end
