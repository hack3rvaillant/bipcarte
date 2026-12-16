module Admin
  # Onglet actif de la navigation gérant, déduit du chemin courant.
  module NavigationHelper
    def admin_nav_active?(section)
      case section
      when :dashboard then request.path == admin_root_path
      when :menu then request.path.start_with?(admin_menu_path, admin_categories_path)
      when :tables then request.path.start_with?(admin_tables_path)
      when :tester then request.path == admin_tester_path
      when :onboarding then request.path == admin_onboarding_path
      when :account then request.path == admin_account_path
      end
    end
  end
end
