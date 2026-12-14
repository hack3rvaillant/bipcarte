require "test_helper"

class ApplicationMailerTest < ActionMailer::TestCase
  test "expéditeur et layout par défaut" do
    assert_equal "from@example.com", ApplicationMailer.default[:from]
    assert_equal "mailer", ApplicationMailer._layout
  end
end
