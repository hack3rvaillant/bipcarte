class Current < ActiveSupport::CurrentAttributes
  attribute :session, :restaurant

  delegate :user, to: :session, allow_nil: true
end
