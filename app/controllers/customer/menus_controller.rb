module Customer
  class MenusController < ApplicationController
    def show
      @slug = params[:slug]
      @token = params[:token]
    end
  end
end
