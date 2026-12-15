module Kitchen
  # Un tour de commande dans la carte KDS — ex-partial kitchen/orders/_card (COM-68 lot B).
  class OrderRoundComponent < ViewComponent::Base
    attr_reader :round

    def initialize(round:)
      @round = round
    end
  end
end
