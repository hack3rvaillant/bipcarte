module Staff
  # Panier serveur de l'écran /staff (F26) : ajout d'une ligne, quantités ± et retrait.
  # Toute la validation métier (plats, options, min/max, note) est déléguée à StaffCart
  # qui réutilise CartLine — aucune logique dupliquée.
  class CartItemsController < BaseController
    def create
      cart = current_cart
      option_ids = parse_option_ids(line_params[:options])

      if option_ids == :invalid
        flash[:alert] = t("bipcarte.flash.staff.cart_items.invalid_options")
      elsif cart.add(
        menu_item_id: parse_integer(line_params[:menu_item_id]),
        qty: parse_integer(line_params[:qty]),
        option_ids: option_ids,
        note: line_params[:note].to_s
      )
        flash.delete(:alert)
      else
        flash[:alert] = cart.error
      end

      redirect_to staff_path, status: :see_other
    end

    def increment
      current_cart.increment(item_index)
      redirect_to staff_path, status: :see_other
    end

    def decrement
      current_cart.decrement(item_index)
      redirect_to staff_path, status: :see_other
    end

    def destroy
      current_cart.remove(item_index)
      redirect_to staff_path, status: :see_other
    end

    private
      def current_cart
        StaffCart.new(current_restaurant, session)
      end

      def line_params
        raw = params[:line]
        return {} unless raw.respond_to?(:to_unsafe_h) || raw.is_a?(Hash)

        raw.respond_to?(:to_unsafe_h) ? raw.to_unsafe_h : raw
      end

      def item_index
        Integer(params[:id], exception: false)
      end

      def parse_integer(value)
        value = value.to_s
        value.match?(/\A\d+\z/) ? value.to_i : nil
      end

      # Les champs de formulaire sont des chaînes : on convertit strictement les ids
      # d'options numériques, et on rejette le reste (jamais de coercition silencieuse).
      def parse_option_ids(options)
        return [] if options.blank?

        raw = options.respond_to?(:to_unsafe_h) ? options.to_unsafe_h : options
        return :invalid unless raw.is_a?(Hash)

        values = raw.each_value.flat_map { |value| Array(value) }.reject(&:blank?)
        return :invalid unless values.all? { |value| value.to_s.match?(/\A\d+\z/) }

        values.map { |value| value.to_s.to_i }.uniq
      end
  end
end
