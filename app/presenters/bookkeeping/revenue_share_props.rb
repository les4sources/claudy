module Bookkeeping
  # Les partages de revenus : les accords, la fiche de l'un d'eux, et ses
  # relevés.
  class RevenueShareProps < BaseProps
    STATUSES = { "draft" => "wait", "issued" => "todo", "paid" => "ok" }.freeze
    FIELDS = %i[lodging_id beneficiary_name beneficiary_email beneficiary_iban beneficiary_third_party_id share_percent period starts_on ends_on].freeze

    def index(agreements)
      {
        agreements: agreements.map do |agreement|
          summary(agreement).merge(
            id: agreement.id, active: agreement.active, statements: agreement.revenue_share_statements.size,
            starts_on: long_date(agreement.starts_on), ends_on: long_date(agreement.ends_on),
            urls: { show: view.finance_revenue_share_agreement_path(agreement), edit: view.edit_finance_revenue_share_agreement_path(agreement),
                    toggle: view.public_send(:"#{agreement.active ? 'deactivate' : 'reactivate'}_finance_revenue_share_agreement_path", agreement) }
          )
        end,
        urls: { new: view.new_finance_revenue_share_agreement_path }
      }
    end

    def agreement(agreement)
      period = agreement.next_period_to_report
      {
        agreement: summary(agreement),
        next_period: period && { label: agreement.period_label_for(period.first), dates: dates(period.first, period.last), from: period.first.iso8601 },
        statements: agreement.revenue_share_statements.recent_first.map do |statement|
          { id: statement.id, period: statement.period_label, dates: dates(statement.period_from, statement.period_to), base_cents: statement.base_cents,
            share_cents: statement.share_cents, status: status(statement), url: view.finance_revenue_share_statement_path(statement) }
        end,
        urls: { index: view.finance_revenue_share_agreements_path, edit: view.edit_finance_revenue_share_agreement_path(agreement),
                generate: view.finance_revenue_share_agreement_statements_path(agreement) }
      }
    end

    def form(agreement)
      index = view.finance_revenue_share_agreements_path
      {
        title: agreement.persisted? ? agreement.lodging&.name.to_s : "Nouvel accord",
        agreement: FIELDS.index_with { |name| field(agreement.public_send(name)) }.merge(active: agreement.active),
        choices: { lodgings: records(Lodging.order(:name)), periods: choices(RevenueShareAgreement::PERIOD_LABELS),
                   third_parties: records(ThirdParty.actives.ordered.to_a | [agreement.beneficiary_third_party].compact) },
        urls: { index: index, update: (view.finance_revenue_share_agreement_path(agreement) if agreement.persisted?) }
      }
    end

    def statement(statement)
      agreement = statement.revenue_share_agreement
      path = view.finance_revenue_share_statement_path(statement)
      {
        statement: {
          lodging: lodging(agreement), period: statement.period_label, dates: dates(statement.period_from, statement.period_to), reference: statement.reference,
          stage: statement.status, status: status(statement), base_cents: statement.base_cents, share_cents: statement.share_cents,
          share_percent: agreement.share_percent, beneficiary: agreement.beneficiary_name,
          issued_on: long_date(statement.issued_at&.to_date), sent: statement.sent_at.present?, paid_on: long_date(statement.paid_on)
        },
        lines: statement.revenue_share_statement_lines.chronological.map do |line|
          { id: line.id, dates: dates(line.from_date, line.to_date), label: line.label, kind: line.kind_label, adjustment: line.adjustment?, cents: line.amount_cents }
        end,
        excluded: excluded(statement, agreement),
        urls: { index: view.finance_revenue_share_agreements_path, agreement: view.finance_revenue_share_agreement_path(agreement), self: path,
                issue: view.issue_finance_revenue_share_statement_path(statement), mark_paid: view.mark_paid_finance_revenue_share_statement_path(statement),
                public_page: (view.public_revenue_share_statement_path(statement.token) unless statement.draft?) }
      }
    end

    private

    def status(statement) = { kind: STATUSES.fetch(statement.status), label: statement.status_label }

    def lodging(agreement) = agreement.lodging&.name || "Hébergement supprimé"

    def dates(from, to) = from && [long_date(from), long_date(to)].compact.join(" → ")

    def summary(agreement)
      { lodging: lodging(agreement), beneficiary: agreement.beneficiary_name, email: agreement.beneficiary_email.presence, iban: agreement.iban_masked,
        share_percent: agreement.share_percent, period: agreement.period_label }
    end

    # Les écartées ne se recalculent que sur un brouillon : émis, le document
    # est figé et la période a bougé depuis.
    def excluded(statement, agreement)
      return [] unless statement.draft?

      RevenueShares::Selection.new(agreement: agreement, period_from: statement.period_from, period_to: statement.period_to, except_statement: statement).excluded.map do |item|
        booking = item.booking
        name = booking.group_name.presence || [booking.firstname, booking.lastname].compact_blank.join(" ").presence || "Réservation ##{booking.id}"
        { id: booking.id, dates: dates(booking.from_date, booking.to_date), name: name, reason: item.reason, cents: booking.price_cents.to_i }
      end
    end
  end
end
