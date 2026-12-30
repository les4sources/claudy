module BatchCooking
  # Le batch cooking (`finance/batch_cooking_sessions/*`) : les sessions, ce qui
  # est dû aux cuisiniers, et la saisie d'une session.
  class PageProps
    def initialize(view:)
      @view = view
    end

    # `entries` : les écritures de chaque session, `{ id => [AccountEntry] }`.
    # `thanked` : la session qui vient d'être créée.
    def index(sessions, entries:, payables:, thanked: nil)
      humans = cooks_by_id(sessions)
      {
        sessions: sessions.map { |session| session_props(session, entries.fetch(session.id, []), humans) },
        payables: payables.rows.map { |row| payable_props(row) },
        payables_cents: payables.total_cents,
        thanks: (Thanks.new(thanked).to_h if thanked),
        urls: { new: view.new_finance_batch_cooking_session_path, unallocated: view.finance_unallocated_cash_entries_path }
      }
    end

    # `servings` : personnes par compte ; `cooks` : portions par membre de ménage ;
    # `matches` : la fiche au nom d'un membre qui n'est pas encore relié.
    def form(session, accounts:, members:, servings:, cooks:, prices:, matches: {})
      {
        session: { cooked_on: session.cooked_on&.iso8601.to_s, meals_count: (session.meals_count || 5).to_s, notes: session.notes.to_s },
        title: (title(session) if session.persisted?),
        accounts: accounts.map { |account| { id: account.id, name: account.name, people: servings[account.id].to_s } },
        members: members.map { |member| member_props(member, cooks, matches[member.id]) },
        # Nuls quand aucun barème ne couvre la date.
        serving_price_cents: prices[:serving],
        cook_price_cents: prices[:cook],
        urls: { index: view.finance_batch_cooking_sessions_path, update: (view.finance_batch_cooking_session_path(session) if session.persisted?) }
      }
    end

    private

    attr_reader :view

    def session_props(session, entries, humans)
      billed, due = entries.map(&:amount_cents).partition(&:positive?).map(&:sum)
      {
        id: session.id, date: long_date(session.cooked_on), notes: session.notes.presence, meals: session.meals_count, portions: session.total_portions,
        households: session.servings.size, cooks: cook_props(session, humans), billed_cents: billed, due_cents: -due,
        edit_url: view.edit_finance_batch_cooking_session_path(session), url: view.finance_batch_cooking_session_path(session)
      }
    end

    # Sans les scopes de `Human` : une personne partie a quand même cuisiné ce
    # jour-là.
    def cooks_by_id(sessions)
      Human.unscoped.where(id: sessions.flat_map { |session| session.cooks.map(&:human_id) }).index_by(&:id)
    end

    # La plus grande part d'abord, puis par nom.
    def cook_props(session, humans)
      session.cooks.sort_by { |cook| [-cook.portions, humans.fetch(cook.human_id).name] }
             .map { |cook| AvatarProps.for(humans.fetch(cook.human_id)) }
    end

    def payable_props(row)
      {
        id: row.member_account.id, name: row.member_account.name, url: view.finance_account_path(row.member_account), iban: row.iban.presence,
        holder: (row.iban_holder if row.payable? && row.iban_holder != row.member_account.name),
        fill_url: (view.edit_human_path(row.human) if row.human && !row.payable?),
        communication: row.communication, due_cents: row.due_cents
      }
    end

    # Un membre sans personne ne peut pas être payé : `link_to` nomme la fiche à
    # laquelle l'enregistrement le reliera ; sans elle, `create_url` et
    # `household_url` disent quoi faire.
    def member_props(member, cooks, match)
      missing = member.human_id.blank? && match.nil?
      portions = cooks[member.id]
      {
        id: member.id, name: member.name, child: member.kind == "child", household: member.household&.name, selected: cooks.key?(member.id),
        portions: portions ? view.number_with_precision(portions, precision: 3, strip_insignificant_zeros: true) : "",
        link_to: match&.name,
        create_url: (view.new_human_path(name: member.name) if missing),
        household_url: (view.edit_finance_household_path(member.household) if missing && member.household)
      }
    end

    def title(session) = "Batch cooking du #{long_date(session.cooked_on)}"
    def long_date(date) = I18n.l(date, format: "%-d %B %Y")
  end
end
