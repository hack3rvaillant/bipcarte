require "test_helper"

class KitchenBaseControllerTest < ActiveSupport::TestCase
  test "sans session utilisateur, le périmètre cuisine lève RecordNotFound (404)" do
    Current.reset
    controller = Kitchen::BaseController.new

    assert_raises(ActiveRecord::RecordNotFound) { controller.send(:set_current_restaurant) }
  ensure
    Current.reset
  end
end
