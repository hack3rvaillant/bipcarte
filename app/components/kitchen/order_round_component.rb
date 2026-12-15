module Kitchen
  # Un tour de commande dans la carte KDS — ex-partial kitchen/orders/_card (COM-68 lot B).
  class OrderRoundComponent < ViewComponent::Base
    attr_reader :round, :read_only

    def initialize(round:, read_only: false)
      @round = round
      @read_only = read_only
    end

    def read_only?
      read_only
    end
  end
end
