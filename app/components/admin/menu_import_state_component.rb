module Admin
  # État d'un import de carte (ex-partial admin/menu_imports/_import_state).
  # Le rendu suit le statut : attente + polling, échec, brouillon éditable,
  # abandonné ou publié.
  class MenuImportStateComponent < ViewComponent::Base
    attr_reader :menu_import

    def initialize(menu_import:)
      @menu_import = menu_import
    end
  end
end
