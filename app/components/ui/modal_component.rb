module Ui
  # Modale centrée (<dialog> natif) — équivalent du partial shared/ui/_modal (COM-47).
  class ModalComponent < ViewComponent::Base
    attr_reader :modal_id, :title, :description, :open, :inline, :size, :classes

    def initialize(id: "modal", title: nil, description: nil, open: false, inline: false,
                   size: :md, classes: nil)
      @modal_id = id
      @title = title
      @description = description
      @open = open
      @inline = inline
      @size = size.to_sym
      @classes = classes
    end

    def position_class
      inline ? "bip-modal--inline" : "fixed inset-0 m-auto"
    end

    def width_class
      size == :sm ? "max-w-sm" : "max-w-lg"
    end
  end
end
