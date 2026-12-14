module Ui
  # Flash Rails (notice / alert) — équivalent du partial shared/ui/_flash (COM-47).
  class FlashComponent < ViewComponent::Base
    # Sentinelle pour distinguer un argument non fourni d'un `notice: nil` explicite
    # (qui masque flash[:notice], comme `local_assigns.key?(:notice)` du partial).
    UNSET = Object.new
    private_constant :UNSET

    attr_reader :notice, :alert

    def initialize(flash: {}, notice: UNSET, alert: UNSET)
      @notice = notice.equal?(UNSET) ? flash[:notice] : notice
      @alert = alert.equal?(UNSET) ? flash[:alert] : alert
    end

    def any?
      notice.present? || alert.present?
    end
  end
end
