module Admin
  class MenuItemsController < BaseController
    before_action :set_menu_item, only: %i[edit update destroy destroy_photo toggle_available move_up move_down]

    def new
      @categories = current_restaurant.categories.ordered
      @menu_item = current_restaurant.menu_items.new(station: "cuisine", available: true)
      @menu_item.category = current_restaurant.categories.find(params[:category_id]) if params[:category_id].present?
    end

    def create
      @menu_item = current_restaurant.menu_items.new(menu_item_params)
      category_id = menu_item_params[:category_id]

      if category_id.blank?
        @menu_item.valid?
        @menu_item.errors.add(:category, t("bipcarte.flash.admin.menu_items.category_required"))
        @categories = current_restaurant.categories.ordered
        render :new, status: :unprocessable_entity
        return
      end

      @menu_item.category = current_restaurant.categories.find(category_id)
      @menu_item.position = next_position(@menu_item.category)

      if @menu_item.save
        redirect_to admin_menu_path, notice: t("bipcarte.flash.admin.menu_items.created", name: @menu_item.name)
      else
        @categories = current_restaurant.categories.ordered
        render :new, status: :unprocessable_entity
      end
    end

    def edit
      @categories = current_restaurant.categories.ordered
    end

    def update
      if @menu_item.update(menu_item_update_params)
        redirect_to admin_menu_path, notice: t("bipcarte.flash.admin.menu_items.updated", name: @menu_item.name)
      else
        @categories = current_restaurant.categories.ordered
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      if @menu_item.destroy
        redirect_to admin_menu_path, notice: t("bipcarte.flash.admin.menu_items.destroyed")
      else
        redirect_to admin_menu_path, alert: t("bipcarte.flash.admin.menu_items.destroy_blocked")
      end
    end

    def destroy_photo
      @menu_item.photo.purge if @menu_item.photo.attached?
      redirect_to admin_menu_path, notice: t("bipcarte.flash.admin.menu_items.photo_destroyed")
    end

    def toggle_available
      if params.key?(:available)
        disponible = requested_availability
        # Valeur invalide : on ne touche pas à l'état du plat (pas de re-bascule surprise).
        if disponible.nil?
          redirect_to admin_menu_path, alert: t("bipcarte.flash.admin.menu_items.invalid_availability")
          return
        end
        # Bascule explicite idempotente (F28) : un double clic sur « Marquer épuisé »
        # laisse le plat épuisé, sans re-bascule incohérente.
        @menu_item.update!(available: disponible)
      else
        @menu_item.update!(available: !@menu_item.available)
      end
      redirect_to admin_menu_path,
                  notice: @menu_item.available ? t("bipcarte.flash.admin.menu_items.available") : t("bipcarte.flash.admin.menu_items.unavailable")
    end

    def move_up
      @menu_item.move_up!
      redirect_to admin_menu_path
    end

    def move_down
      @menu_item.move_down!
      redirect_to admin_menu_path
    end

    private
      def set_menu_item
        @menu_item = current_restaurant.menu_items.find(params[:id])
      end

      # État cible fourni par l'admin : allowlist stricte (`true|false|1|0`).
      # nil = valeur absente ou invalide (l'appelant distingue les deux via params.key?).
      def requested_availability
        case params[:available]
        when "true", "1" then true
        when "false", "0" then false
        end
      end

      def menu_item_params
        params.require(:menu_item).permit(:category_id, :name, :description, :price_euros, :kcal,
                                          :station, :available, :photo, labels: [], allergens: [])
      end

      def menu_item_update_params
        menu_item_params.except(:category_id)
      end

      def next_position(category)
        (category.menu_items.maximum(:position) || -1) + 1
      end
  end
end
