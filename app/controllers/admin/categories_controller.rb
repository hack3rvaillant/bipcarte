module Admin
  class CategoriesController < BaseController
    before_action :set_category, only: %i[edit update destroy move_up move_down]

    def new
      @category = current_restaurant.categories.new
    end

    def create
      @category = current_restaurant.categories.new(category_params)
      @category.position = next_position

      if @category.save
        redirect_to admin_menu_path, notice: t("bipcarte.flash.admin.categories.created", name: @category.name)
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
    end

    def update
      if @category.update(category_params)
        redirect_to admin_menu_path, notice: t("bipcarte.flash.admin.categories.updated", name: @category.name)
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      if @category.destroy
        redirect_to admin_menu_path, notice: t("bipcarte.flash.admin.categories.destroyed")
      else
        redirect_to admin_menu_path, alert: t("bipcarte.flash.admin.categories.destroy_blocked")
      end
    end

    def move_up
      @category.move_up!
      redirect_to admin_menu_path
    end

    def move_down
      @category.move_down!
      redirect_to admin_menu_path
    end

    private
      def set_category
        @category = current_restaurant.categories.find(params[:id])
      end

      def category_params
        params.require(:category).permit(:name)
      end

      def next_position
        (current_restaurant.categories.maximum(:position) || -1) + 1
      end
  end
end
