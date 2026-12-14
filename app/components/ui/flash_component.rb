module Ui
  # Flash Rails (notice / alert) — équivalent du partial shared/ui/_flash (COM-47).
  class FlashComponent < ViewComponent::Base
    attr_reader :notice, :alert

    def initialize(flash: {}, notice: nil, alert: nil)
      @notice = notice.nil? ? flash[:notice] : notice
      @alert = alert.nil? ? flash[:alert] : alert
    end

    def any?
      notice.present? || alert.present?
    end
  end
end
