module Kitchen
  # F27 — actions staff du KDS : received → preparing → ready → served.
  # Réponse toujours HTML (ou JSON sur demande explicite) : un formulaire soumis
  # par Turbo suit la redirection 303 vers /kitchen et réaffiche board + notice,
  # sans dépendre du broadcast asynchrone. Une transition invalide (saut d'étape,
  # retour arrière, statut inconnu) répond 422 avec le board et un message visible ;
  # une commande d'un autre restaurant (ou d'un autre jour) répond 404.
  class OrderTransitionsController < BaseController
    def update
      order = current_restaurant.orders.for_day.find(params[:id])
      order.transition_to!(params[:status], actor: "staff")

      respond_to do |format|
        format.html { redirect_to kitchen_path, notice: t("bipcarte.flash.kitchen.order_transitions.updated", ticket: order.ticket_label, status: order.status_label) }
        format.json { render json: { status: order.status, status_label: order.status_label } }
      end
    rescue Order::InvalidTransition => error
      respond_to do |format|
        format.html do
          @orders = kitchen_orders
          flash.now[:alert] = error.message
          render "kitchen/index", status: :unprocessable_entity
        end
        format.json { render json: { error: error.message }, status: :unprocessable_entity }
      end
    end
  end
end
