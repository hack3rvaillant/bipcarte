module Ui
  # Flash Rails (notice / alert) — équivalent du partial shared/ui/_flash (COM-47).
  class FlashComponent < ViewComponent::Base
    # Sentinelle pour distinguer un argument non fourni d'un `notice: nil` explicite
    # (qui masque flash[:notice], comme `local_assigns.key?(:notice)` du partial).
    UNSET = Object.new
    private_constant :UNSET

    attr_reader :notice, :alert, :notice_id, :alert_id

    def initialize(flash: {}, notice: UNSET, alert: UNSET, notice_id: nil, alert_id: nil)
      @notice = notice.equal?(UNSET) ? flash[:notice] : notice
      @alert = alert.equal?(UNSET) ? flash[:alert] : alert
      @notice_id = notice_id
      @alert_id = alert_id
    end

    def any?
      notice.present? || alert.present?
    end
  end
end
