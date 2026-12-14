class HomeController < ApplicationController
  allow_unauthenticated_access
  layout "landing"

  before_action :set_demo_request

  def index
  end

  private
    def set_demo_request
      @demo_request = DemoRequest.new
    end
end
