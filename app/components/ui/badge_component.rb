module Ui
  # Badge générique — équivalent du partial shared/ui/_badge (COM-47).
  class BadgeComponent < ViewComponent::Base
    TONES = {
      neutral: "bg-surface-strong text-ink-soft",
      primary: "bg-primary-soft text-primary-strong",
      success: "bg-success-soft text-success",
      warning: "bg-warning-soft text-warning",
      danger: "bg-danger-soft text-danger",
      info: "bg-info-soft text-info"
    }.freeze
    DOT_TONES = {
      neutral: "bg-ink-soft", primary: "bg-primary", success: "bg-success",
      warning: "bg-warning", danger: "bg-danger", info: "bg-info"
    }.freeze

    attr_reader :label, :tone, :size, :dot, :classes

    def initialize(label:, tone: :neutral, size: :md, dot: false, classes: nil)
      @label = label
      @tone = tone.to_sym
      @size = size.to_sym
      @dot = dot
      @classes = classes
    end

    def tone_class
      TONES.fetch(tone, TONES[:neutral])
    end

    def dot_class
      DOT_TONES.fetch(tone, DOT_TONES[:neutral])
    end

    def size_class
      size == :sm ? "px-2 py-0.5 text-xs" : "px-2.5 py-1 text-sm"
    end
  end
end
