module Households
  # Les ménages : la liste, la fiche et le formulaire (`finance/households/*`).
  class PageProps
    def initialize(view:)
      @view = view
    end

    # `households` : membres préchargés, on compte en Ruby.
    def index(households)
      {
        households: households.map do |household|
          identity(household).merge(moved_in_on: long_date(household.moved_in_on), moved_out_on: long_date(household.moved_out_on))
        end,
        urls: { new: view.new_finance_household_path, accounts: view.finance_accounts_path }
      }
    end

    def show(household)
      {
        household: identity(household).merge(moved_in_on: long_date(household.moved_in_on), moved_out_on: long_date(household.moved_out_on),
                                             notes: household.notes.presence),
        members: household.household_members.sort_by { |member| [member.kind, member.name] }.map do |member|
          { id: member.id, name: member.name, kind: member.kind_label, started_on: long_date(member.started_on), ended_on: long_date(member.ended_on) }
        end,
        accounts: household.member_accounts.ordered.map do |account|
          { id: account.id, name: account.name, balance_cents: account.balance_cents, url: view.finance_account_path(account) }
        end,
        urls: { index: view.finance_households_path, accounts: view.finance_accounts_path, edit: view.edit_finance_household_path(household),
                new_account: view.new_finance_account_path }
      }
    end

    def form(household)
      {
        household: {
          name: household.name.to_s, kind: household.kind, moved_in_on: iso(household.moved_in_on), moved_out_on: iso(household.moved_out_on),
          notes: household.notes.to_s,
          members: household.household_members.select(&:persisted?).sort_by { |member| [member.kind, member.name] }.map do |member|
            { id: member.id, name: member.name, kind: member.kind, human_id: member.human_id.to_s,
              started_on: iso(member.started_on), ended_on: iso(member.ended_on) }
          end
        },
        humans: humans(household),
        title: household.name_was,
        today: Date.current.iso8601,
        kinds: options(Household::KIND_LABELS),
        member_kinds: options(HouseholdMember::KIND_LABELS),
        urls: { index: view.finance_households_path, accounts: view.finance_accounts_path,
                show: (view.finance_household_path(household) if household.persisted?) }
      }
    end

    private

    attr_reader :view

    def identity(household)
      present = household.household_members.select { |member| member.active_on?(Date.current) }
      { id: household.id, name: household.name, kind: household.kind_label, adults: present.count { |member| member.kind == "adult" },
        children: present.count { |member| member.kind == "child" }, url: view.finance_household_path(household) }
    end

    # Les fiches de l'équipe à relier, avec celles déjà reliées même inactives.
    def humans(household)
      linked = household.household_members.filter_map(&:human_id)
      Human.including_inactive.where(status: "active").or(Human.including_inactive.where(id: linked)).reorder(:name).map do |human|
        { value: human.id.to_s, label: human.name }
      end
    end

    def options(labels) = labels.map { |value, label| { value: value, label: label } }
    def iso(date) = date&.iso8601.to_s
    def long_date(date) = date && I18n.l(date, format: "%-d %B %Y")
  end
end
