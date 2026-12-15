module Admin
  # Lien « Voir la carte client » (F30) à afficher depuis /admin/menu.
  module MenuPreviewHelper
    def client_menu_preview_link(restaurant, link_classes: nil)
      preview = ClientMenuPreview.new(restaurant)
      classes = link_classes || Ui::ButtonComponent.button_classes(variant: :secondary, size: :sm)

      if preview.available?
        link_to I18n.t("bipcarte.helpers.menu_preview.view_client_menu"), preview.path,
                target: "_blank", rel: "noopener", class: classes
      else
        safe_join([
          tag.span(I18n.t("bipcarte.helpers.menu_preview.no_table"), class: "text-sm text-ink-soft"),
          " ",
          link_to(I18n.t("bipcarte.helpers.menu_preview.manage_tables"), ClientMenuPreview::TABLES_PATH, class: classes)
        ])
      end
    end
  end
end
