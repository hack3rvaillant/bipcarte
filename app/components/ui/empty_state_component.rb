module Ui
  # État vide — équivalent du partial shared/ui/_empty_state (COM-47).
  class EmptyStateComponent < ViewComponent::Base
    attr_reader :title, :description, :icon, :action_label, :action_href, :classes

    def initialize(title: I18n.t("bipcarte.ui.empty_state.default_title"), description: nil, icon: "🍽️",
                   action_label: nil, action_href: nil, classes: nil)
      @title = title
      @description = description
      @icon = icon
      @action_label = action_label
      @action_href = action_href
      @classes = classes
    end

    def action?
      action_label.present? && action_href.present?
    end
  end
end
