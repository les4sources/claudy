module Shell
  # La coquille de l'écran React (`components/shell`) : barre latérale, onglets
  # du téléphone, barres de section, menu du compte. Partagée avec toutes les
  # pages par `InertiaShared`. Les listes viennent d'`InterfaceHelper` et de
  # `SubnavHelper`, qui lisent l'écran courant : `view` doit donc être une vue
  # prise au moment du rendu, quand le contrôleur a posé ses drapeaux.
  class Props
    def initialize(view:)
      @view = view
      @user = view.current_user
    end

    def to_h
      {
        home_url: view.today_or_home_path,
        title: view.interface_page_title,
        full_screen: view.interface_full_screen?,
        groups: view.interface_nav_groups.map { |label, entries| { label: label, entries: entries.map { |entry| entry_props(entry) } } },
        footer: view.interface_nav_footer.map { |entry| entry_props(entry) },
        tab_keys: InterfaceHelper::TAB_KEYS,
        subnavs: view.interface_subnavs,
        account: account,
        search_url: (view.command_search_path if view.section_readable?(:everyone)),
        # La messagerie (bulle en bas à droite, `components/messages`).
        messenger: Chat::Directory.member?(user)
      }
    end

    private

    attr_reader :view, :user

    def entry_props(entry)
      { key: entry[:key], label: entry[:label], icon: entry[:icon], url: entry[:path], count: entry[:count],
        current: view.interface_current?(entry[:key]) }
    end

    # Le tableau de bord et les notes de frais du membre n'ont pas d'entrée dans
    # la barre latérale (Michael 2026-12-09) : ils vivent dans le menu du compte.
    def account
      member = view.section_readable?(:everyone)
      {
        person: AvatarProps.for(user.linked_human, name: user.display_name),
        roles: user.access_roles.map { |role| Access.label(role) }.join(" · ").presence || "Compte",
        dashboard_url: member ? view.dashboard_path : view.today_or_home_path,
        links: [
          ({ label: "Mon tableau de bord", icon: :grid, url: view.dashboard_path } if member),
          ({ label: "Mes notes de frais", icon: :receipt, url: view.my_expense_reports_path } if member && user.human_id.present?)
        ].compact,
        sign_out_url: view.destroy_user_session_path
      }
    end
  end
end
