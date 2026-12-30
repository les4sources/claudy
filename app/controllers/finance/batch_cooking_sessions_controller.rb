module Finance
  # Finances > Batch cooking (epic #246).
  #
  # L'écran de saisie de Stéphanie : le nombre de repas préparés, les PERSONNES
  # par famille, qui a cuisiné, et ce que ça fait — en une minute, depuis la
  # cuisine, sur un téléphone.
  #
  # Il demande des personnes, pas des portions (issue #307) : c'est ce que
  # Stéphanie a en tête devant ses bocaux, et lui demander la multiplication
  # revenait à lui demander de se tromper.
  #
  # Les cuisiniers sont choisis parmi les MEMBRES DE MÉNAGE (adultes et
  # enfants), pas parmi les `Human` : c'est la liste que Stéphanie a en tête. Un
  # membre sans `human_id` ne peut pas être payé : il n'a pas d'identité à qui
  # ouvrir un compte. Si une fiche porte son nom, l'écran l'annonce et
  # l'enregistrement les relie (Timéo, 2026-12-30) ; sinon il refuse et propose
  # de créer la personne, nom pré-rempli.
  #
  # Écrans React ; les données viennent de `BatchCooking::PageProps`.
  class BatchCookingSessionsController < ::InertiaController
    include AccountsReactScreen

    before_action :get_session, only: %i[edit update destroy]

    def index
      sessions = BatchCookingSession.recent_first
                                    .includes(:servings, :cooks)
                                    .limit(60)
                                    .to_a
      # Les cuisiniers à payer (epic #246, phase 2), ICI là où les sessions se
      # saisissent, et depuis le 2026-10-30 aussi dans la file « À payer »
      # (`Finance::MemberPayable`).
      render inertia: page_props.index(sessions, entries: entries_by_session(sessions), payables: Finance::MemberPayables.new,
                                                   thanked: BatchCookingSession.find_by(id: flash[:batch_cooking_thanks]))
    end

    def new
      @session = BatchCookingSession.new(cooked_on: Date.current)
      render_form
    end

    def create
      @session = BatchCookingSession.new(session_params.merge(created_by: current_user))
      save_and_record { @session.save! }
      # Le merci des convives, une seule fois : au premier affichage de la liste.
      flash[:batch_cooking_thanks] = @session.id if flash[:notice]
    end

    def edit
      render_form
    end

    def update
      save_and_record { @session.update!(session_params) }
    end

    def destroy
      # Les écritures partent AVANT la session : après, plus rien ne sait
      # lesquelles étaient les siennes, et le décompte d'un ménage garderait
      # une charge dont la session a disparu.
      supprimer_ecritures
      @session.soft_delete!(validate: false)
      redirect_to finance_batch_cooking_sessions_path, notice: "Session supprimée."
    rescue AccountEntry::Locked
      redirect_to finance_batch_cooking_sessions_path,
                  alert: "Une écriture de cette session est rattachée à un décompte émis : " \
                         "elle ne peut plus être supprimée. Passe par une contre-écriture."
    end

    private

    def page_props = BatchCooking::PageProps.new(view: helpers)

    # Écrit la session PUIS ses écritures, dans une seule transaction : une
    # session enregistrée dont les écritures ont échoué serait invisible et
    # fausse à la fois.
    def save_and_record
      rapport = nil

      ApplicationRecord.transaction do
        cuisiniers = resolve_cooks
        yield
        sync_servings
        sync_cooks(cuisiniers)
        rapport = Finance::RecordBatchCooking.new(session: @session,
                                                  whodunnit: current_user&.email).run!
      end

      redirect_to finance_batch_cooking_sessions_path,
                  notice: "Session enregistrée — #{rapport.summary}."
    rescue ServiceError, ActiveRecord::RecordInvalid => e
      # La transaction est annulée : `@session` peut porter un id qui n'existe pas.
      retour = params[:id] ? edit_finance_batch_cooking_session_path(params[:id]) : new_finance_batch_cooking_session_path
      redirect_to retour, inertia: { errors: { base: e.message } }
    end

    # Les PERSONNES par ménage, telles que le formulaire les envoie :
    # `servings[<member_account_id>] = personnes`. Une case vide ou nulle retire
    # la ligne — c'est le même geste que sur les fiches papier.
    def sync_servings
      voulues = submitted_servings

      @session.servings.each do |serving|
        people = voulues.delete(serving.member_account_id)
        people.to_i.positive? ? serving.update!(people: people) : serving.destroy!
      end

      voulues.each { |account_id, people| @session.servings.create!(member_account_id: account_id, people: people) }
      @session.reload
    end

    def sync_cooks(cuisiniers)
      voulus = cuisiniers.index_by { |cook| cook[:human_id] }

      @session.cooks.each do |cook|
        attendu = voulus.delete(cook.human_id)
        # Sans ménage, il n'est pas dans le formulaire : son absence ne dit rien.
        next if attendu.nil? && !HouseholdMember.exists?(human_id: cook.human_id)

        attendu ? cook.update!(portions: attendu[:portions]) : cook.destroy!
      end

      voulus.each_value { |attrs| @session.cooks.create!(attrs) }
      @session.reload
    end

    # Une matrice de saisie n'a pas de forme fixe — une clé par compte, une par
    # membre : `permit` ne sait rien en dire d'utile. On la lit brute, comme
    # l'encodage des fiches papier, et chaque valeur est convertie ici.
    def raw_hash(value)
      return {} if value.blank?

      value.respond_to?(:to_unsafe_h) ? value.to_unsafe_h : value.to_h
    end

    def submitted_servings
      raw_hash(params[:servings]).filter_map do |account_id, raw|
        people = raw.to_s.strip.to_i
        [account_id.to_i, people] if people.positive?
      end.to_h
    end

    # Traduit les membres de ménage cochés en cuisiniers payables, en reliant à
    # sa fiche celui qui n'avait que son nom. Un membre sans fiche arrête la saisie avec un message qui dit quoi faire —
    # jamais un formulaire qui « ne dit rien ».
    def resolve_cooks
      soumis = raw_hash(params[:cooks])
      selectionnes = soumis.select { |_id, attrs| attrs.is_a?(Hash) && attrs["selected"].to_s == "1" }
      return [] if selectionnes.empty?

      membres = HouseholdMember.where(id: selectionnes.keys.map(&:to_i)).index_by(&:id)
      membres.each_value do |membre|
        fiche = fiches.match(membre)
        membre.update!(human: fiche) if fiche
      end
      manquants = membres.values.select { |membre| membre.human_id.blank? }

      if manquants.any?
        raise ServiceError,
              "#{manquants.map(&:name).to_sentence} #{manquants.one? ? "n'existe" : "n'existent"} pas " \
              "encore comme personne, et un compte ne s'ouvre qu'à une personne. " \
              "Crée-la depuis Équipe, puis reprends la session."
      end

      selectionnes.filter_map do |id, attrs|
        membre = membres[id.to_i]
        next unless membre

        { human_id: membre.human_id, portions: portions_of(attrs["portions"]) }
      end
    end

    def fiches = @fiches ||= Households::LinkMembersToHumans.new

    def portions_of(raw)
      value = raw.to_s.strip.tr(",", ".")
      return 0 unless value.match?(/\A\d+(\.\d+)?\z/)

      BigDecimal(value)
    end

    # Ce que le formulaire propose : les comptes de ménage actifs, puis les
    # comptes personnels actifs, et les membres de ménage présents à la date de
    # la session — enfants compris, ce sont eux qui cuisinent le plus souvent.
    def render_form
      date = @session.cooked_on || Date.current
      servings = existing_servings
      members = cookable_members(date)

      render inertia: page_props.form(
        @session,
        accounts: servable_accounts(date, servings.keys), servings: servings,
        members: members, cooks: existing_cooks, matches: members.to_h { |member| [member.id, fiches.match(member)] }.compact,
        prices: { serving: Pricing::Rates.cents(Finance::RecordBatchCooking::SERVING_RATE_KEY, on: date),
                  cook: Pricing::Rates.cents(Finance::RecordBatchCooking::COOK_RATE_KEY, on: date) }
      )
    end

    # Une personne sans ménage (Manon, 2026-09-28) mange aussi : son compte
    # personnel vient sous les ménages. Celui d'un membre de ménage n'y a pas sa
    # place — sa famille est servie sur le compte du ménage, et chaque cuisinier
    # reçoit un compte personnel à son premier paiement, qui encombrerait la
    # liste. Un compte déjà servi par cette session reste toujours proposé, même
    # désactivé depuis (Manon) : absent du formulaire, il serait retiré de la
    # session à l'enregistrement.
    def servable_accounts(date, served_ids)
      in_a_household = HouseholdMember.active_on(date).where.not(human_id: nil).select(:human_id)
      people = MemberAccount.actives.where(kind: "human")
                            .where.not(human_id: in_a_household)
                            .or(MemberAccount.where(kind: "human", id: served_ids))
      households = MemberAccount.actives.where(kind: "household")
                                .or(MemberAccount.where(kind: "household", id: served_ids))

      households.includes(:household).ordered.to_a + people.ordered.to_a
    end

    # Les membres présents à la date de la session, et ses cuisiniers même s'ils
    # n'étaient pas (ou plus) du ménage ce jour-là : sinon enregistrer les retire.
    def cookable_members(date)
      present = HouseholdMember.active_on(date).includes(:household).ordered.to_a
      absents = @session.cooks.map(&:human_id) - present.map(&:human_id)
      present + HouseholdMember.where(human_id: absents).includes(:household).ordered.to_a.uniq(&:human_id)
    end

    def existing_servings
      @session.servings.each_with_object({}) { |serving, memo| memo[serving.member_account_id] = serving.people }
    end

    # Indexé par membre de ménage, pas par humain : c'est ce que le formulaire
    # coche.
    def existing_cooks
      par_humain = @session.cooks.each_with_object({}) { |cook, memo| memo[cook.human_id] = cook.portions }
      return {} if par_humain.empty?

      HouseholdMember.where(human_id: par_humain.keys)
                     .each_with_object({}) { |membre, memo| memo[membre.id] = par_humain[membre.human_id] }
    end

    # Les totaux de la liste, en UNE requête plutôt qu'une par session.
    def entries_by_session(sessions)
      return {} if sessions.empty?

      cles = sessions.map { |seance| "#{Finance::RecordBatchCooking::KEY_PREFIX}:#{seance.id}:%" }
      condition = cles.map { "idempotency_key LIKE ?" }.join(" OR ")

      AccountEntry.unscoped.where(condition, *cles).group_by do |entry|
        entry.idempotency_key.split(":")[1].to_i
      end
    end

    def supprimer_ecritures
      AccountEntry.unscoped
                  .where("idempotency_key LIKE ?", "#{Finance::RecordBatchCooking::KEY_PREFIX}:#{@session.id}:%")
                  .each(&:destroy!)
    end

    def get_session
      @session = BatchCookingSession.find(params[:id])
    end

    def session_params
      params.require(:batch_cooking_session).permit(:cooked_on, :notes, :meals_count)
    end
  end
end
