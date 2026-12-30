module Bookkeeping
  # Le formulaire du PV annuel : la réunion, préremplie avec ce que la
  # structure a gardé du PV précédent.
  class AnnualMinutesProps < BaseProps
    # Telle qu'à la Banque-Carrefour des Entreprises, quand la Fondation n'a
    # encore préparé aucun PV dans Claudy.
    FOUNDATION = {
      "place" => "au siège de la fondation", "seat" => Retreats::QuotePdf::ISSUER[:address].join(", "),
      "company_number" => "#{Retreats::QuotePdf::ISSUER[:company_number].delete_prefix('BE ')} (RPM Liège, division Namur)"
    }.freeze

    def initialize(fiscal_year, view:)
      super(view: view)
      @year = fiscal_year
      @entity = fiscal_year.legal_entity
      @rules = Accounting::AnnualMinutes.rules(@entity)
    end

    def to_h
      deadline = Accounting::AnnualMinutes.deadline(@year)
      {
        year_id: @year.id.to_s, year_label: @year.label, entity_name: @entity.name,
        rules: { of_meeting: @rules.of_meeting, member_label: @rules.member_label, members: @rules.members, notice_days: @rules.notice_days,
                 shares: @rules.shares, remembers_people: @rules.remembers_people },
        deadline: { date: deadline.iso8601, label: long_date(deadline) },
        warnings: Accounting::AnnualAccounts.new(@year).warnings,
        existing: Accounting::AnnualMinutes::Prepare.existing(@year).map do |file|
          { id: file.id, name: file.name, date: long_date(file.created_at.to_date), url: view.documents_file_path(file) }
        end,
        attendances: choices(Accounting::AnnualMinutes::Meeting::ATTENDANCES),
        meeting: meeting,
        urls: { create: view.finance_annual_minutes_path, accounts: view.finance_annual_accounts_path(fiscal_year_id: @year.id) }
      }
    end

    private

    def meeting
      kept = defaults
      people = Array(kept["people"]).map { |person| { name: person["name"].to_s, attendance: "", represented_by: "", shares: person["shares"].to_s } }
      { held_on: "", convened_on: "", started_at: "", place: field(kept["place"]), chair: field(kept["chair"]), secretary: field(kept["secretary"]),
        seat: field(kept["seat"]), company_number: field(kept["company_number"]), people: people }
    end

    def defaults
      return @entity.minutes_defaults if @entity.minutes_defaults.present?
      return FOUNDATION if @entity.form == "foundation"

      { "company_number" => @entity.vat_number }
    end
  end
end
