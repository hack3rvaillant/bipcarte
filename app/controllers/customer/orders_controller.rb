module Customer
  class OrdersController < ApplicationController
    allow_unauthenticated_access

    def show
      @slug = params[:slug]
      @order_id = params[:order_id]
      # Le numéro affiché est la référence journalière du ticket (Order#ticket_label),
      # jamais l'id technique de la commande. Aucun numéro inventé si la commande
      # n'existe pas (branchement temps réel : T-10 / COM-24).
      @order = Restaurant.find_by(slug: @slug)&.orders&.find_by(id: @order_id)
    end
  end
end
