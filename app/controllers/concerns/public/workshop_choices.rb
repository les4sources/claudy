module Public
  # Les réglages du formulaire des stages, là où il diffère des mises au vert.
  # Inclus après `RetreatChoices`, dans les contrôleurs qui en héritent.
  module WorkshopChoices
    CHOICES = [
      :type, :name, :formula, :nights, :mode, :arrival, :margin, :moment, :people, :leaders, :children, :children_ages,
      :sleepers, :campers, :lodging_id, :tiny, :linen, :linen_single, :linen_double, :hall, :evenings, :kitchen, :catering,
      :donkeys, :donkeys_day, :tour, :disc, :disc_people, :referral, :quote,
      :organization, :organizer_type, :first_name, :last_name, :email, :phone, :project, :recurring, :shuttle,
      :invoice_requested, :billing_name, :billing_vat, :billing_no_vat, :billing_address, :billing_zip,
      :billing_city, :billing_country, { months: [], setups: [] }
    ].freeze

    private

    def permitted_choices = CHOICES
    def services = Workshops
    def page_title = "Organise ton stage"
    def too_many = "Trop d'envois d'affilée. Réessaie dans quelques minutes, ou appelle Malau."
    def form_path(...) = public_workshop_path(...)
    def quotes = RetreatQuote.where(kind: "workshop")
  end
end
