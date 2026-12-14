require "test_helper"

class ApplicationJobTest < ActiveSupport::TestCase
  test "les jobs héritent de la configuration commune" do
    assert_operator ApplicationJob, :<, ActiveJob::Base
  end
end
