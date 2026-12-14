module Admin
  class MenusController < BaseController
    # Carte du restaurant courant : catégories ordonnées et, dans chacune,
    # plats ordonnés avec leur photo — tout préchargé (pas de N+1).
    def show
      @categories = current_restaurant.categories.ordered
        .includes(menu_items: { photo_attachment: :blob }).to_a
    end
  end
end
