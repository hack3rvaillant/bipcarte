module Admin
  # Import de carte (F31) : upload photo/PDF → job d'extraction → brouillon
  # relu/corrigé → publication explicite. Aucune publication automatique.
  class MenuImportsController < BaseController
    before_action :set_menu_import, only: %i[show update publish abandon]

    def new
      @menu_import = current_restaurant.menu_imports.new
    end

    def create
      outcome = RateLimit::MenuImportLimiter.new(current_restaurant).reserve do
        MenuImportFileValidator.validate!(params[:file])

        import = current_restaurant.menu_imports.new(status: "pending")
        import.file.attach(params[:file])
        import.save
        import
      end

      if outcome.fail_closed?
        RateLimit::Responder.service_unavailable(self, retry_after: outcome.retry_after)
      elsif outcome.rate_limited?
        @menu_import = current_restaurant.menu_imports.new
        flash.now[:alert] = rate_limit_message(outcome.reason)
        RateLimit::Responder.html_429(self, retry_after: outcome.retry_after, template: :new)
      else
        @menu_import = outcome.import
        if @menu_import.persisted?
          MenuImportJob.perform_later(@menu_import)
          redirect_to admin_menu_import_path(@menu_import), notice: t("bipcarte.flash.admin.menu_imports.analysis_launched")
        else
          render :new, status: :unprocessable_entity
        end
      end
    rescue MenuImportFileValidator::InvalidFile => e
      @menu_import = current_restaurant.menu_imports.new
      flash.now[:alert] = e.message
      render :new, status: :unprocessable_entity
    end

    def show
    end

    def update
      unless @menu_import.draft?
        redirect_to admin_menu_import_path(@menu_import), alert: t("bipcarte.flash.admin.menu_imports.draft_not_editable")
        return
      end

      @menu_import.update!(draft: edited_draft)
      redirect_to admin_menu_import_path(@menu_import), notice: t("bipcarte.flash.admin.menu_imports.draft_saved")
    rescue InvalidDraft => e
      flash.now[:alert] = e.message
      render :show, status: :unprocessable_entity
    end

    def publish
      if @menu_import.publish!
        redirect_to admin_menu_path, notice: t("bipcarte.flash.admin.menu_imports.published")
      else
        redirect_to admin_menu_import_path(@menu_import),
                    alert: @menu_import.errors.full_messages.to_sentence.presence || t("bipcarte.flash.admin.menu_imports.publish_failed")
      end
    end

    def abandon
      if @menu_import.abandon!
        redirect_to admin_menu_path, notice: t("bipcarte.flash.admin.menu_imports.abandoned")
      else
        redirect_to admin_menu_import_path(@menu_import),
                    alert: t("bipcarte.flash.admin.menu_imports.cannot_abandon")
      end
    end

    private

      class InvalidDraft < StandardError; end

      def set_menu_import
        @menu_import = current_restaurant.menu_imports.find(params[:id])
      end

      def rate_limit_message(reason)
        if reason == :in_flight
          t("bipcarte.rate_limit.menu_import.in_flight")
        else
          t("bipcarte.rate_limit.menu_import.hourly")
        end
      end

      def form_params
        params.fetch(:menu_import, {}).permit(
          categories: [ :name, :_destroy, { items: [ :uid, :name, :description, :price_euros, :station, :_destroy ] } ]
        )
      end

      # Reconstruit le brouillon depuis le formulaire de relecture (lignes
      # supprimées retirées, plat ajouté pris en compte, prix revalidé).
      def edited_draft
        previous = previous_items_by_uid
        categories = rows(form_params[:categories]).filter_map do |category|
          next if removed?(category)

          name = category[:name].to_s.strip
          next if name.blank?

          items = rows(category[:items]).filter_map { |item| edited_item(item, previous) }
          { "name" => name, "items" => items }
        end

        if categories.empty? || categories.all? { |c| c["items"].empty? }
          raise InvalidDraft, t("bipcarte.flash.admin.menu_imports.invalid_draft_empty")
        end

        { "categories" => categories }
      end

      def edited_item(item, previous)
        return if removed?(item)

        name = item[:name].to_s.strip
        return if name.blank?

        price_cents = MenuItem.euros_to_cents(item[:price_euros])
        if item[:price_euros].to_s.strip.blank? || price_cents.nil?
          raise InvalidDraft, t("bipcarte.flash.admin.menu_imports.invalid_price", name: name)
        end

        station = item[:station].presence_in(MenuItem::STATIONS) || "cuisine"
        uid = item[:uid].to_s.presence || SecureRandom.hex(4)
        {
          "uid" => uid,
          "name" => name,
          "description" => item[:description].to_s.strip,
          "price_cents" => price_cents,
          "station" => station,
          "options" => previous.dig(uid, "options") || []
        }
      end

      def rows(input)
        input.respond_to?(:values) ? input.values : []
      end

      def removed?(row)
        row[:_destroy].to_s == "1"
      end

      def previous_items_by_uid
        result = {}
        Array(@menu_import.draft["categories"]).each do |category|
          Array(category["items"]).each do |item|
            result[item["uid"].to_s] = item if item["uid"].present?
          end
        end
        result
      end
  end
end
