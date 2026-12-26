module Bookkeeping
  # Les listes du formulaire d'affectation, chargées une fois pour la page :
  # comptes, pôles, entités, événements, artisans.
  class AllocationChoices < BaseProps
    attr_reader :settings, :consignors

    def initialize(view:, settings: ShopSetting.current)
      super(view: view)
      @settings = settings
      @consignors = Consignor.ordered.to_a
    end

    # `accounts` et `entities` élargis par la modification d'une ventilation,
    # qui garde ce que la ligne porte déjà, même désactivé depuis.
    def to_h(accounts: GeneralAccount.actives, entities: LegalEntity.actives)
      {
        accounts: records(accounts.ordered, :to_s),
        teams: records(Team.ordered),
        entities: records(entities.ordered),
        events: recent_events.map { |event| { value: event.id.to_s, label: "#{event.name}, #{long_date(event.starts_at.to_date)}" } },
        consignors: records(consignors),
        # Un encaissement affecté à ce compte demande à quel artisan il revient.
        craft_account_id: settings.revenue_account(:craft)&.id&.to_s
      }
    end

    # Ce que la ligne apporte au formulaire : l'entité de son compte, et
    # l'artisan que dit le mot-clé de la communication.
    def line(entry)
      transfer = transfer_for(entry)
      craft = transfer.eligible?
      { entity_id: field(entry.cash_account.legal_entity_id), craft: craft,
        consignor_id: craft ? field(entry.consignor_id || transfer.suggested_consignor&.id) : "",
        allocate_url: view.finance_cash_entry_allocations_path(entry) }
    end

    def craft_allocation?(entry, account_id) = transfer_for(entry).craft_allocation?(account_id)

    private

    def transfer_for(entry) = Shop::ConsignorTransfer.new(cash_entry: entry, settings: settings, consignors: consignors)

    # Les événements proposables au rattachement d'une recette (epic #245) :
    # dix-huit mois en arrière et l'avenir. Au-delà, on ne retrouve plus rien.
    def recent_events = Event.where("starts_at >= ?", 18.months.ago).order(starts_at: :desc)
  end
end
