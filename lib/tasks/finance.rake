namespace :finance do
  # L'échéancier comptable : d'abord générer ce qui manque (la règle a pu
  # changer, un nouveau mois entre dans l'horizon), puis rappeler. Idempotent :
  # chaque palier de rappel ne part qu'une fois par échéance.
  desc "Échéancier comptable : génère les échéances puis envoie les rappels (J-14, J-3, retard). Idempotent."
  task deadline_reminders: :environment do
    generated = ComplianceDeadlines::Generate.new.run!
    reminded = ComplianceDeadlines::SendReminders.new.run!

    puts "[finance:deadline_reminders] #{generated} ; #{reminded} rappel(s) envoyé(s)"
  end

  # Le récapitulatif des factures d'achat à valider, un email par membre du
  # pôle. Lundi 07:00 (cron Hatchbox, Europe/Brussels) ; rien si rien n'attend.
  desc "Récapitulatif du lundi des factures à valider (idempotent par semaine ISO ; FORCE=1 pour forcer)"
  task validation_digest: :environment do
    result = PurchaseInvoices::ValidationDigest.new(force: ENV["FORCE"].present?).run
    puts "[finance:validation_digest] #{result}"
  end

  desc "Sème les motifs de caisse avec le vocabulaire de la feuille papier (epic #243). Idempotent."
  task seed_cash_motifs: :environment do
    result = Finance::SeedCashMotifs.new.run

    puts "[finance:seed_cash_motifs] #{result}"
    puts "  Compte de trésorerie « #{Finance::SeedCashMotifs::CASH_ACCOUNT_NAME} » créé." if result.cash_account_created
    { "créés" => result.created, "conservés (déjà présents)" => result.kept }.each do |titre, lignes|
      next if lignes.empty?

      puts "  #{titre} : #{lignes.join(', ')}"
    end
    if result.missing_accounts.any?
      puts "  Comptes absents du référentiel — ajoute-les puis relance :"
      result.missing_accounts.each { |ligne| puts "    - #{ligne}" }
    end
  end

  desc "Seed d'un catalogue de départ (bar + cellier) avec son premier palier — idempotent"
  task seed_catalog: :environment do
    # Les deux articles réels servent d'exemples vivants ET de garde-fou contre
    # l'inversion des deux règles de prix, qui vont en sens opposé :
    #   bar     : sourcier = achat × 1,10, très EN DESSOUS du prix public
    #   cellier : sourcier = référence × 0,95, public = référence × 1,05
    seeds = [
      { name: "Moinette", channel: "bar", category: "Bières", unit: "piece",
        purchase: 191, reference: nil, member: 210, public: 400 },
      { name: "Chimay bleue", channel: "bar", category: "Bières", unit: "piece",
        purchase: 210, reference: nil, member: 231, public: 420 },
      { name: "Jus de pomme", channel: "bar", category: "Sans alcool", unit: "piece",
        purchase: 120, reference: nil, member: 132, public: 250 },
      { name: "Avoine bio", channel: "grocery", category: "Vracs secs", unit: "kg",
        purchase: 240, reference: 295, member: 280, public: 310 },
      { name: "Lentilles vertes", channel: "grocery", category: "Vracs secs", unit: "kg",
        purchase: 320, reference: 390, member: 371, public: 410 },
      { name: "Huile d'olive", channel: "grocery", category: "Épicerie", unit: "l",
        purchase: 950, reference: 1150, member: 1093, public: 1208 }
    ]

    created_items = 0
    created_prices = 0

    seeds.each do |seed|
      item = CatalogItem.find_or_initialize_by(name: seed[:name], channel: seed[:channel])
      if item.new_record?
        item.assign_attributes(category: seed[:category], unit: seed[:unit])
        item.save!
        created_items += 1
      end

      # Un article déjà tarifé n'est jamais retarifé : le seed pose un point de
      # départ, il ne redresse pas un prix que quelqu'un a corrigé depuis.
      next if item.catalog_prices.exists?

      item.catalog_prices.create!(
        active_from: RateVersion::ORIGIN,
        purchase_price_cents: seed[:purchase],
        reference_price_cents: seed[:reference],
        member_price_cents: seed[:member],
        public_price_cents: seed[:public],
        note: "Palier initial (seed #157)"
      )
      created_prices += 1
    end

    puts "[finance:seed_catalog] #{created_items} article(s) créé(s), " \
         "#{created_prices} palier(s) initial(aux) créé(s), " \
         "#{CatalogItem.count} article(s) au catalogue"
  end

  desc "Seed des marges sourcier par canal (bar / cellier / repas) — idempotent"
  task seed_margins: :environment do
    # Une seule notion : le prix sourcier = prix d'achat + marge. Les valeurs
    # de départ reproduisent au plus près ce qui se pratiquait :
    #   bar     10 % — exactement l'ancien « achat × 1,10 »
    #   cellier 17 % — l'avoine passait de 2,40 € d'achat à 2,80 € sourcier
    #   repas    0 % — pas de marge sur un repas, son prix est un barème
    marges = {
      "catalog.margin.bar" => [10, "Marge sourcier — Bar (%)"],
      "catalog.margin.grocery" => [17, "Marge sourcier — Cellier (%)"],
      "catalog.margin.meal" => [0, "Marge sourcier — Repas (%)"]
    }

    creees = 0
    marges.each do |key, (percent, label)|
      rate = Rate.find_or_initialize_by(key: key)
      next unless rate.new_record?

      rate.update!(amount_cents: percent, unit: "percent", label: label)
      rate.rate_versions.create!(amount_cents: percent, active_from: RateVersion::ORIGIN,
                                 note: "Marge initiale")
      creees += 1
    end

    # Les anciennes clés ne servent plus au prix sourcier. On ne les supprime
    # pas — elles restent dans l'historique des paliers déjà posés — mais leur
    # libellé le dit, pour que personne ne les édite en croyant agir.
    { "bar.member_markup" => "OBSOLÈTE — remplacée par « Marge sourcier — Bar »",
      "grocery.member_ratio" => "OBSOLÈTE — remplacée par « Marge sourcier — Cellier »" }.each do |key, label|
      rate = Rate.find_by(key: key)
      rate&.update!(label: label) unless rate&.label.to_s.start_with?("OBSOLÈTE")
    end

    puts "[finance:seed_margins] #{creees} marge(s) créée(s), #{marges.size - creees} déjà présente(s)."
    Rate.ordered.where("key LIKE 'catalog.margin.%'").each do |rate|
      puts "  #{rate.key.ljust(24)} #{rate.amount_cents} %"
    end
  end

  desc "Seed des deux comptes de charge de la cuisine et du réglage qui les désigne — idempotent"
  task seed_kitchen_accounts: :environment do
    # La rentabilité de la cuisine se lit dans la compta, pas prestation par
    # prestation (epic #269) : les courses se font par lot, pour plusieurs
    # services à la fois. Il faut donc un compte de charge où ranger le ticket.
    #
    # `600004 Petite restauration` existe déjà mais ne porte AUCUNE écriture, et
    # c'est le vocabulaire du bar, pas celui de la cuisine : on ne le réutilise
    # pas. La classe et la nature se déduisent du code — rien à forcer ici.
    crees = []
    comptes = Kitchen::Config::DEFAULT_EXPENSE_ACCOUNTS.map do |code, name|
      compte = GeneralAccount.find_or_initialize_by(code: code)
      if compte.new_record?
        compte.update!(name: name)
        crees << compte
      end
      compte
    end

    puts "[finance:seed_kitchen_accounts] #{crees.size} compte(s) créé(s), " \
         "#{comptes.size - crees.size} déjà présent(s)."
    comptes.each { |compte| puts "  #{compte.code}  #{compte.name}" }

    # Le réglage n'est prérempli qu'à la PREMIÈRE pose : une fois qu'il a été
    # édité — vidé compris — un second passage ne doit pas ressusciter un
    # périmètre que quelqu'un a retiré à la main.
    if Setting[Kitchen::Config::EXPENSE_ACCOUNTS_KEY].nil?
      Setting.set(Kitchen::Config::EXPENSE_ACCOUNTS_KEY, comptes.map(&:id).join(","))
      puts "  Réglage « Comptes de charge de la cuisine » prérempli avec ces #{comptes.size} comptes."
    else
      configures = Kitchen::Config.expense_accounts
      etat = configures.any? ? configures.map(&:code).join(", ") : "aucun compte"
      puts "  Réglage déjà posé, laissé tel quel : #{etat}."
    end
  end

  desc "Seed du forfait charges habitants — 65 €/personne à partir du 01/02/2026"
  task seed_housing_charges: :environment do
    rate = Rate.find_or_initialize_by(key: "charges.per_person_monthly")
    if rate.new_record?
      rate.update!(amount_cents: 6500, unit: "cents", label: "Charges habitants — €/personne/mois")
      # Pas de version AVANT le 01/02/2026 : les charges d'avant étaient d'un
      # autre montant, qu'on ne connaît pas. Générer un mois antérieur ne
      # résoudra donc rien et sera SIGNALÉ, plutôt que facturé au mauvais tarif.
      rate.rate_versions.create!(amount_cents: 6500, active_from: Date.new(2026, 2, 1),
                                 note: "Barème en vigueur depuis le 01/02/2026")
      puts "[finance:seed_housing_charges] barème créé : 65,00 €/personne à partir du 01/02/2026"
    else
      puts "[finance:seed_housing_charges] barème déjà présent : #{rate.amount_cents / 100.0} €"
    end

    # Un barème ne facture rien tout seul : il dit COMBIEN, la règle dit à QUI
    # et depuis quand. On pose donc aussi les deux règles standard, qui visent
    # tous les ménages habitants. Créer une règle ne débite personne — la
    # génération reste une action séparée, avec aperçu et confirmation.
    regles = [
      { label: "Charges habitants", basis: "per_person", flow: "charges",
        rate_key: "charges.per_person_monthly", starts_on: Date.new(2026, 2, 1) },
      { label: "Cagnotte habitants", basis: "per_adult", flow: "pot",
        rate_key: "pot.monthly_per_adult", split_rate_key: "pot.swing_share",
        split_label: "Balançoire — Magali", starts_on: Date.new(2026, 2, 1) }
    ]

    creees = 0
    regles.each do |attrs|
      next if RecurringCharge.unscoped.exists?(label: attrs[:label], applies_to: "resident_households")

      RecurringCharge.create!(attrs.merge(applies_to: "resident_households", active: true))
      creees += 1
    end

    puts "[finance:seed_housing_charges] #{creees} règle(s) créée(s), " \
         "#{regles.size - creees} déjà présente(s)"
    RecurringCharge.ordered.each do |charge|
      montant = charge.unit_amount_cents_on(Date.current)
      puts "  · #{charge.label.ljust(22)} #{charge.basis_label.ljust(30)} " \
           "#{montant ? format('%.2f €', montant / 100.0) : 'barème non résolu'} " \
           "· #{charge.scope_label} (#{charge.target_accounts.size} compte(s))"
    end
    puts "[finance:seed_housing_charges] Rien n'est facturé : passe par « Prévisualiser le mois » pour générer."
  end

  desc "Recalcule chaque solde depuis les écritures et le compare aux décomptes figés — exit 1 si écart"
  task verify_ledger: :environment do
    ecarts = []

    MemberAccount.unscoped.find_each do |account|
      statements = AccountStatement.unscoped
                                   .where(member_account_id: account.id)
                                   .order(:period_month).to_a
      next if statements.empty?

      # Contrôle 1 — chaque décompte doit refermer sa propre addition.
      statements.each do |statement|
        attendu = statement.opening_balance_cents + statement.debits_cents + statement.credits_cents
        next if attendu == statement.closing_balance_cents

        ecarts << "#{account.code} #{statement.period_month.strftime('%Y-%m')} : clôture figée " \
                  "#{statement.closing_balance_cents}, recalculée #{attendu}"
      end

      # Contrôle 2 — le CHAÎNAGE : l'ouverture d'un mois est la clôture du
      # précédent. C'est lui qui attrape une écriture glissée entre deux
      # décomptes déjà émis.
      statements.each_cons(2) do |precedent, suivant|
        next if suivant.opening_balance_cents == precedent.closing_balance_cents

        ecarts << "#{account.code} #{suivant.period_month.strftime('%Y-%m')} : ouverture " \
                  "#{suivant.opening_balance_cents} ≠ clôture précédente #{precedent.closing_balance_cents}"
      end

      # Contrôle 3 — le solde du compte doit égaler la clôture du dernier
      # décompte plus les écritures non encore couvertes.
      #
      # Le seuil est le DÉBUT du premier décompte, pas la fin du dernier : tout
      # ce qui précède le premier décompte est déjà plié dans son ouverture
      # (`IssueStatement#opening_from_history`), et tout ce qui suit ce seuil
      # sans être rattaché est de l'argent qui pèse sur le solde. Prendre la fin
      # du dernier décompte comme seuil rendait le rake rouge dès le premier
      # règlement reçu pendant le mois de son propre décompte — c'est-à-dire en
      # fonctionnement normal.
      premier = statements.first
      dernier = statements.last
      hors_decompte = AccountEntry.unscoped
                                  .where(member_account_id: account.id, account_statement_id: nil)
                                  .where("entry_date >= ?", premier.period_month.beginning_of_month)
                                  .sum(:amount_cents)
      attendu = dernier.closing_balance_cents + hors_decompte

      # Contrôle 4 — les DÉBITS orphelins. Une écriture positive non rattachée
      # dont la date tombe dans une période déjà décomptée ne sera jamais reprise
      # par un décompte ultérieur (`IssueStatement` sélectionne par mois) : elle
      # pèse sur le solde sans jamais apparaître sur un document. Les écritures
      # négatives, elles, sont normales là — un règlement se reçoit pendant le
      # mois de son décompte.
      AccountEntry.unscoped
                  .where(member_account_id: account.id, account_statement_id: nil)
                  .where(entry_date: premier.period_month.beginning_of_month..dernier.period_month.end_of_month)
                  .where("amount_cents > 0")
                  .find_each do |orpheline|
        ecarts << "#{account.code} : écriture orpheline dans une période déjà décomptée — " \
                  "#{orpheline.entry_date} #{orpheline.label} #{orpheline.amount_cents}"
      end

      next if attendu == account.balance_cents

      ecarts << "#{account.code} : solde courant #{account.balance_cents}, attendu #{attendu}"
    end

    if ecarts.empty?
      puts "[finance:verify_ledger] Aucun écart — #{AccountStatement.unscoped.count} décompte(s) vérifié(s)."
    else
      puts "[finance:verify_ledger] #{ecarts.size} écart(s) :"
      ecarts.each { |e| puts "  ! #{e}" }
      exit 1
    end
  end

  desc "Repose sur chaque règlement historique le poste qu'il éteint. Dry-run par défaut, APPLY=1 pour écrire."
  task backfill_settlement_flows: :environment do
    apply = ENV["APPLY"] == "1"
    report = Finance::BackfillSettlementFlows.new(dry_run: !apply).run!

    report.updated.group_by { |ligne| ligne[:flow] }.sort.each do |flow, lignes|
      puts "  #{AccountEntry::FLOW_LABELS.fetch(flow, flow).ljust(10)} #{lignes.size} règlement(s)"
    end
    report.skipped.each do |settlement|
      puts "  ! poste illisible — ##{settlement.id} « #{settlement.reference} » #{settlement.notes.to_s[0, 60]}"
    end

    puts "[finance:backfill_settlement_flows] #{report.updated.size} à reposer, " \
         "#{report.skipped.size} illisible(s), #{report.untouched} déjà rangée(s)."
    puts "[finance:backfill_settlement_flows] Rien n'a été écrit — relance avec APPLY=1." unless apply
  end

  desc "Range sur le pôle Accueil les affectations de séjour qui n'y sont pas. Dry-run par défaut, APPLY=1 pour écrire."
  task sejours_pole_accueil: :environment do
    apply = ENV["APPLY"] == "1"
    euros = ->(cents) { format("%.2f €", cents / 100.0) }
    report = Finance::MoveStayAllocationsToAccueil.new(dry_run: !apply).run!
    parts = report.allocations

    puts "=== Affectations de séjour → #{report.accueil.name} (#{apply ? 'APPLY' : 'DRY-RUN'}) ==="
    puts "Parts hors Accueil : #{parts.size} (#{euros.(parts.sum(&:amount_cents))}), " \
         "sur #{report.moved.size + report.refused.size} ligne(s) de trésorerie"
    parts.group_by { |part| part.team&.name || "sans pôle" }.sort.each do |pole, lot|
      puts "  dont #{pole} : #{lot.size} part(s), #{euros.(lot.sum(&:amount_cents))}"
    end
    comptabilisees = report.moved.count { |item| item.cash_entry.journal_entries.any? }
    puts "#{apply ? 'Déplacées' : 'À déplacer'} : #{report.moved.size} ligne(s), " \
         "dont #{comptabilisees} #{apply ? 'recomptabilisée(s)' : 'comptabilisée(s) (contre-passée puis repassée)'}"
    report.moved.each do |item|
      entry = item.cash_entry
      puts "  ##{entry.id} #{entry.entry_date} · #{euros.(item.amount_cents)} · " \
           "#{entry.counterparty_name.presence || entry.communication.to_s[0, 40]}"
    end
    puts "Refusées : #{report.refused.size}"
    report.refused.each do |item|
      puts "  ##{item.cash_entry.id} #{item.cash_entry.entry_date} · #{euros.(item.amount_cents)} · #{item.error}"
    end
    puts "Rien n'est écrit. Relancer avec APPLY=1 pour appliquer." unless apply
  end

  desc "Range le loyer dans son propre poste « Loyer » (depuis DEPUIS=2026-01-01) — dry-run par défaut, APPLY=1 pour écrire"
  task poste_loyer: :environment do
    apply = ENV["APPLY"] == "1"
    since = Date.parse(ENV["DEPUIS"].presence || "2026-01-01")
    euros = ->(cents) { format("%.2f €", cents / 100.0) }
    ligne = ->(entry) { "  ##{entry.id} #{entry.member_account.code} #{entry.entry_date} #{euros.(entry.amount_cents).rjust(10)}  #{entry.label}" }
    report = Finance::MoveRentToOwnPoste.new(since: since, dry_run: !apply, whodunnit: "poste-loyer").run!

    puts "=== Loyer → poste « Loyer », depuis le #{since} (#{apply ? 'APPLY' : 'DRY-RUN'}) ==="
    puts "Règles récurrentes : #{report.rules.size}"
    report.rules.each { |rule| puts "  ##{rule.id} #{rule.label} (#{rule.member_account&.code || rule.scope_label})" }
    puts "Lignes déplacées : #{report.moved.size}"
    report.moved.each { |entry| puts ligne.(entry) }
    puts "Lignes verrouillées (décompte émis), reclassées par une paire datée du jour : #{report.reclassed.size}"
    report.reclassed.each { |entry| puts ligne.(entry) }
    puts "Laissées en Charges : #{report.skipped.size}"
    report.skipped.each { |entry, cause| puts "#{ligne.(entry)} — #{cause}" }
    report.moved.chain(report.reclassed).group_by(&:member_account).each do |account, lot|
      puts "Net déplacé pour #{account.code} #{account.name} : #{euros.(lot.sum(&:amount_cents))}"
    end
    puts "Rien n'est écrit. Relancer avec APPLY=1 pour appliquer." unless apply
  end

  desc "Génère les charges récurrentes d'un mois — MONTH=2026-08, dry-run par défaut, APPLY=1 pour écrire"
  task generate_recurring: :environment do
    month = ENV["MONTH"].presence || Date.current.strftime("%Y-%m")
    apply = ENV["APPLY"] == "1"

    report = Finance::GenerateRecurringCharges.new(month: month, dry_run: !apply).run!

    report.created.each do |line|
      nom = (line[:account] || line[:charge].member_account)&.name.to_s
      puts "  + #{nom.ljust(28)} #{line[:label].ljust(34)} " \
           "#{format('%8.2f', line[:amount_cents] / 100.0)} €"
    end
    report.skipped.each do |line|
      puts "  ! #{line[:charge].label} — #{line[:reason]}"
    end

    puts "[finance:generate_recurring] #{month} : #{report.created.size} à créer, " \
         "#{report.existing.size} déjà présente(s), #{report.skipped.size} ignorée(s), " \
         "total #{format('%.2f', report.total_cents / 100.0)} €"
    puts "[finance:generate_recurring] Rien n'a été écrit — relance avec APPLY=1." unless apply
  end

  desc "Charges des comptes membres mois par mois — YEAR=2026, ACCOUNT=SRC-0005 pour un seul. Lecture seule."
  task audit_member_charges: :environment do
    year = (ENV["YEAR"].presence || Date.current.year).to_i
    audits = Finance::MemberChargesAudit.new(year: year, codes: ENV["ACCOUNT"]).run!

    audits.each do |audit|
      puts ""
      puts "#{audit.account.code} — #{audit.account.name}"
      puts "  report des charges d'avant #{year} : #{format('%10.2f', audit.carried_cents / 100.0)} €" unless audit.carried_cents.zero?
      puts "  mois     #{'facturé'.rjust(10)} #{'réglé'.rjust(10)} #{'écart'.rjust(10)} #{'cumulé'.rjust(10)}"
      audit.months.each do |month|
        puts "  #{month.label} #{format('%10.2f', month.billed_cents / 100.0)} " \
             "#{format('%10.2f', month.settled_cents / 100.0)} " \
             "#{format('%10.2f', month.delta_cents / 100.0)} " \
             "#{format('%10.2f', month.cumulative_cents / 100.0)}"
      end

      # L'écart CONSTANT est la signature d'un décalage d'appariement ; un écart
      # qui grandit est une dette, et ne se corrige pas de la même façon.
      run = audit.offset_run
      if run
        puts "  ⚠ écart cumulé constant à #{format('%.2f', run.amount_cents / 100.0)} € sur #{run.length} mois " \
             "(#{run.from.strftime('%Y-%m')} → #{run.to.strftime('%Y-%m')}) — signature d'un décalage d'appariement, " \
             "pas d'une dette qui grandit."
      end
    end

    flagged = audits.select(&:offset?)
    puts ""
    puts "[finance:audit_member_charges] #{year} : #{audits.size} compte(s) avec des charges, " \
         "#{flagged.size} décalage(s) probable(s)#{flagged.any? ? " — #{flagged.map { |a| a.account.code }.join(', ')}" : ''}."
    puts "[finance:audit_member_charges] Lecture seule — rien n'a été écrit."
  end

  desc "Corrige le décalage de janvier hérité de la reprise — ACCOUNTS=SRC-0001,SRC-0004, YEAR=2026, APPLY=1 pour écrire"
  task fix_january_offset: :environment do
    year = (ENV["YEAR"].presence || Date.current.year).to_i
    codes = ENV["ACCOUNTS"].to_s.split(",")
    apply = ENV["APPLY"] == "1"

    if codes.empty?
      puts "[finance:fix_january_offset] Aucun compte nommé — ACCOUNTS=SRC-0001,SRC-0004."
      next
    end

    service = Finance::FixJanuaryOffset.new(codes: codes, year: year, dry_run: !apply)
    report = service.run!

    report.planned.each do |line|
      puts "  + #{line.account.code.ljust(10)} #{line.account.name.to_s.ljust(28)} " \
           "#{format('%8.2f', line.amount_cents / 100.0)} € au #{line.received_on} — #{line.reference}"
    end
    report.existing.each do |line|
      puts "  = #{line.account.code.ljust(10)} déjà corrigé — #{line.reference}"
    end
    report.refused.each do |line|
      puts "  ! #{line.code.ljust(10)} refusé — #{line.reason}"
    end

    puts "[finance:fix_january_offset] #{year} : #{report.planned.size} correction(s) à écrire, " \
         "#{report.existing.size} déjà faite(s), #{report.refused.size} refusée(s), " \
         "total #{format('%.2f', report.total_cents / 100.0)} €"
    puts "[finance:fix_january_offset] Rien n'a été écrit — relance avec APPLY=1." unless apply
  end

  desc "Rattache les membres de ménage à la personne du même nom (epic #246). Dry-run par défaut, APPLY=1 pour écrire."
  task link_household_members_to_humans: :environment do
    apply  = ENV["APPLY"].present?
    result = Households::LinkMembersToHumans.new(dry_run: !apply).run

    puts "[finance:link_household_members_to_humans] #{result.summary}"
    { "rattachés" => result.linked, "ambigus, laissés tels quels" => result.ambiguous,
      "sans personne connue" => result.unmatched }.each do |title, rows|
      next if rows.empty?

      puts "  #{title} :"
      rows.each { |row| puts "    - #{row}" }
    end
    puts "[finance:link_household_members_to_humans] Rien n'a été écrit — relance avec APPLY=1." unless apply
  end
end
