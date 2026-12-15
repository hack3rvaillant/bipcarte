module Admin
  class OptionGroupsController < BaseController
    before_action :set_menu_item

    def index
      @option_groups = @menu_item.option_groups.ordered.includes(:options)
    end

    def new
      @option_group = @menu_item.option_groups.build(min_sel: 0, max_sel: 1)
    end

    def create
      @option_group = @menu_item.option_groups.build(option_group_params)
      @option_group.position = next_position(@menu_item.option_groups)

      if @option_group.save
        redirect_to option_groups_path, notice: t("bipcarte.flash.admin.option_groups.created")
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
      @option_group = @menu_item.option_groups.find(params[:id])
    end

    def update
      @option_group = @menu_item.option_groups.find(params[:id])

      if @option_group.update(option_group_params)
        redirect_to option_groups_path, notice: t("bipcarte.flash.admin.option_groups.updated")
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      @menu_item.option_groups.find(params[:id]).destroy!
      redirect_to option_groups_path, notice: t("bipcarte.flash.admin.option_groups.destroyed")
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

      def move(direction)
        @menu_item.option_groups.find(params[:id]).public_send(direction)
        redirect_to option_groups_path
      end

      def option_groups_path
        admin_menu_item_option_groups_path(@menu_item)
      end

      def option_group_params
        params.require(:option_group).permit(:name, :required, :min_sel, :max_sel)
      end
  end
end
