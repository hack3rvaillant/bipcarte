# Diffuse une commande vers /kitchen, le suivi client et /display (Solid Queue).
# Les erreurs de diffusion sont retentées un nombre borné de fois puis abandonnées
# avec un log : le changement de statut est déjà commité et ne dépend pas du broadcast.
class OrderBroadcastJob < ApplicationJob
  queue_as :default

  MAX_ATTEMPTS = 3

  retry_on StandardError,
           attempts: MAX_ATTEMPTS,
           wait: :polynomially_longer do |job, error|
    Rails.logger.error(
      "[OrderBroadcastJob] order=#{job.arguments.first} broadcast failed after #{MAX_ATTEMPTS} attempts: " \
      "#{error.class}: #{error.message}"
    )
  end

  discard_on ActiveRecord::RecordNotFound

  def perform(order_id)
    order = Order.includes(:table, :restaurant, order_rounds: { order_items: :menu_item }).find(order_id)
    OrderBroadcast.new(order).call
  end
end
