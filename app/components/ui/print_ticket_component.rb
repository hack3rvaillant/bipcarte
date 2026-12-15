module Ui
  # Ticket cuisine 80 mm (F23) — équivalent du partial shared/ui/_print_ticket_80mm (COM-47).
  class PrintTicketComponent < ViewComponent::Base
    attr_reader :order_number, :table_label, :round_label, :station, :lines

    def initialize(order_number: "042",
                   table_label: I18n.t("bipcarte.ui.print_ticket.default_table"),
                   round_label: I18n.t("bipcarte.ui.print_ticket.default_round"),
                   station: I18n.t("bipcarte.ui.print_ticket.default_station"), lines: [])
      @order_number = order_number
      @table_label = table_label
      @round_label = round_label
      @station = station
      @lines = lines
    end
  end
end
