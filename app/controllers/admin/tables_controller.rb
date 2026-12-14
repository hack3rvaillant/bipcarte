module Admin
  class TablesController < ApplicationController
    layout "admin"

    before_action :set_table, only: %i[edit update destroy]

    def index
      @tables = current_restaurant.tables.includes(:restaurant).order(:label)
    end

    def new
      @table = current_restaurant.tables.build
    end

    def create
      @table = current_restaurant.tables.build(table_params)

      if @table.save
        redirect_to admin_tables_path, notice: "Table « #{@table.label} » créée."
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
    end

    def update
      if @table.update(table_params)
        redirect_to admin_tables_path, notice: "Table « #{@table.label} » mise à jour."
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      if @table.destroy
        redirect_to admin_tables_path, notice: "Table « #{@table.label} » supprimée."
      else
        redirect_to admin_tables_path,
          alert: "Suppression impossible : la table « #{@table.label} » a des commandes. " \
                 "Désactivez-la pour retirer son QR de la planche."
      end
    end

    # Planche A4 imprimable (F32) : une étiquette par table active, QR en SVG inline.
    def print
      @restaurant = current_restaurant
      @tables = @restaurant.tables.active.includes(:restaurant).order(:label)
      @qr_codes = @tables.to_h { |table| [ table.id, TableQrCode.new(qr_url_for(table)).svg ] }
    end

    # URL absolue encodée dans le QR : #{request.base_url}/r/#{slug}/t/#{token}
    def qr_url_for(table)
      "#{request.base_url}#{table.scan_path}"
    end
    helper_method :qr_url_for

    private

    # SEAM mono-établissement (MVP : un restaurant = un compte gérant).
    # À rattacher au compte admin quand COM-9 (`Current`) sera mergé.
    def current_restaurant
      @current_restaurant ||= Restaurant.order(:id).first!
    end

    def set_table
      @table = current_restaurant.tables.find(params[:id])
    end

    # Le token n'est volontairement pas permis : il est généré au modèle et jamais modifiable.
    def table_params
      params.require(:table).permit(:label, :active)
    end
  end
end
