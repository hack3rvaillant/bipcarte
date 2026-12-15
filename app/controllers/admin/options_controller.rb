module Admin
  class OptionsController < BaseController
    before_action :set_menu_item
    before_action :set_option_group

    def new
      @option = @option_group.options.build(price_delta_cents: 0)
    end

    def create
      @option = @option_group.options.build(option_params)
      @option.position = next_position(@option_group.options)

      if @option.save
        redirect_to @groups_path, notice: t("bipcarte.flash.admin.options.created")
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
      @option = @option_group.options.find(params[:id])
    end

    def update
      @option = @option_group.options.find(params[:id])

      if @option.update(option_params)
        redirect_to @groups_path, notice: t("bipcarte.flash.admin.options.updated")
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      @option_group.options.find(params[:id]).destroy!
      redirect_to @groups_path, notice: t("bipcarte.flash.admin.options.destroyed")
    end

    def move_up
      move(:move_up!)
    end

    def move_down
      move(:move_down!)
    end

    private
      def set_menu_item
        @menu_item = current_restaurant.menu_items.find(params[:menu_item_id])
      end

      def set_option_group
        @option_group = @menu_item.option_groups.find(params[:option_group_id])
        @groups_path = admin_menu_item_option_groups_path(@menu_item)
      end

      def move(direction)
        @option_group.options.find(params[:id]).public_send(direction)
        redirect_to @groups_path
      end

      def option_params
        params.require(:option).permit(:name, :price_delta_euros)
      end
  end
end
