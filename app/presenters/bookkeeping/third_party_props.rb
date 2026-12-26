module Bookkeeping
  # Les tiers : à qui on doit, qui nous doit. L'IBAN n'est entier que dans le
  # formulaire de son tiers ; partout ailleurs, ses quatre derniers caractères.
  class ThirdPartyProps < BaseProps
    FIELDS = %i[name kind iban vat_number email human_id customer_id notes].freeze

    def index(third_parties, filters)
      {
        third_parties: third_parties.map { |third_party| row(third_party) },
        filters: { q: filters[:q].to_s, kind: filters[:kind].to_s, active: filters[:active].to_s },
        kinds: choices(ThirdParty::KIND_LABELS),
        urls: { index: view.finance_third_parties_path, new: view.new_finance_third_party_path }
      }
    end

    def form(third_party)
      {
        third_party: FIELDS.index_with { |name| field(third_party.public_send(name)) }.merge(active: third_party.active),
        title: third_party.name_was,
        code: (third_party.code if third_party.persisted?),
        kinds: choices(ThirdParty::KIND_LABELS),
        humans: records(Human.order(:name)),
        customers: records(Customer.order(:last_name, :first_name)),
        urls: { index: view.finance_third_parties_path, update: (view.finance_third_party_path(third_party) if third_party.persisted?) }
      }
    end

    private

    def row(third_party)
      {
        id: third_party.id, name: third_party.name, code: third_party.code, kind: third_party.kind_label,
        iban: third_party.iban_masked, vat_number: third_party.vat_number.presence, email: third_party.email.presence,
        linked_to: linked_to(third_party), active: third_party.active,
        urls: { edit: view.edit_finance_third_party_path(third_party),
                toggle: third_party.active ? view.deactivate_finance_third_party_path(third_party) : view.reactivate_finance_third_party_path(third_party) }
      }
    end

    def linked_to(third_party)
      return "Membre : #{third_party.human.name}" if third_party.human

      "Client : #{third_party.customer.name}" if third_party.customer
    end
  end
end
