module Ui
  # Squelette de chargement (COM-67) : lignes et vignette animées en CSS,
  # neutralisées par prefers-reduced-motion. Annoncé via role="status".
  class SkeletonComponent < ViewComponent::Base
    attr_reader :lines, :photo, :label

    def initialize(lines: 2, photo: false, label: I18n.t("bipcarte.ui.skeleton.label"))
      @lines = lines.to_i.clamp(1, 8)
      @photo = photo
      @label = label
    end
  end
end
