require_relative "finance_builders"

# Deux exercices d'une petite fondation et d'une SRL assujettie à la TVA, avec
# de quoi remplir chaque écran de la Comptabilité : un exercice clôturé et son
# à-nouveau, des tiers, des pôles, une banque avec son relevé, une caisse et son
# comptage, une immobilisation, Stripe, le dépôt-vente et un séjour à encaisser.
# Le jour est le 22 décembre 2026.
module BooksScenario
  include FinanceBuilders

  TODAY = Date.new(2026, 12, 22)

  def build_books
    build_plan
    build_year_2025
    build_year_2026
    build_treasury
    build_stripe
    build_srl
    build_consignment
  end

  attr_reader :foundation, :srl, :year_2025, :year_2026, :accounts, :bank, :cash, :statement, :fournisseur, :cuisine

  private

  def build_plan
    @foundation = build_legal_entity(name: "Fondation Les 4 Sources")
    @srl = LegalEntity.create!(name: "Domaine SRL", form: "srl", vat_regime: "subject")
    @accounts = {
      reporte: ["140000", "Résultat reporté", 1, "liability"], mobilier: ["240000", "Mobilier", 2, "asset"],
      amorti: ["240009", "Amortissements sur mobilier", 2, "asset"], clients: ["400000", "Clients", 4, "asset"],
      fournisseurs: ["440000", "Fournisseurs", 4, "liability"], tva_deductible: ["411000", "TVA à récupérer", 4, "asset"],
      tva_due: ["451000", "TVA à payer", 4, "liability"], banque: ["550000", "Triodos", 5, "asset"], stripe: ["551000", "Stripe", 5, "asset"],
      caisse: ["570000", "Caisse", 5, "asset"], achats: ["601000", "Achats", 6, "expense"], energie: ["612000", "Énergie", 6, "expense"],
      dotations: ["630200", "Dotations aux amortissements", 6, "expense"], hebergement: ["700100", "Hébergements", 7, "revenue"],
      bar: ["700300", "Bar", 7, "revenue"]
    }.transform_values { |code, name, klass, nature| build_general_account(code: code, name: name, klass: klass, nature: nature) }
    @cuisine = Team.create!(name: "Cuisine")
    @fournisseur = ThirdParty.create!(code: "ENE", name: "Énergie verte", kind: "supplier")
    @client = ThirdParty.create!(code: "CLI", name: "Client belge", kind: "customer", vat_number: "BE0403170701")
  end

  def post(entity, date, label, debit, credit, cents, journal: "misc", team: nil, party: nil)
    lines = [[debit, :debit_cents], [credit, :credit_cents]].map do |name, side|
      account = accounts.fetch(name)
      { account: account, side => cents, team: (team if account.klass >= 6), third_party: (party if account.code.start_with?("40", "44")) }.compact
    end
    Accounting::PostDocument.new(legal_entity: entity, journal: journal, entry_date: date, label: label, lines: lines).run!
  end

  def build_year_2025
    @year_2025 = build_fiscal_year(foundation, year: 2025)
    @asset = FixedAsset.create!(name: "Poêle de masse", legal_entity: foundation, general_account: accounts[:mobilier], depreciation_account: accounts[:amorti],
                                expense_account: accounts[:dotations], acquired_on: Date.new(2024, 1, 1), acquisition_cents: 120_000,
                                useful_life_years: 5, prior_depreciation_cents: 24_000)
    post(foundation, Date.new(2025, 1, 10), "Apport", :banque, :reporte, 250_000)
    post(foundation, Date.new(2025, 2, 1), "Poêle", :mobilier, :fournisseurs, 120_000, party: fournisseur)
    post(foundation, Date.new(2025, 2, 1), "Amortissement repris", :reporte, :amorti, 24_000)
    post(foundation, Date.new(2025, 7, 14), "Séjours de l'été", :banque, :hebergement, 310_000)
    post(foundation, Date.new(2025, 9, 2), "Électricité", :energie, :banque, 45_050)
    Accounting::PostDepreciations.new(fiscal_year: year_2025).run!
    Accounting::CloseFiscalYear.new(fiscal_year: year_2025).run!
  end

  def build_year_2026
    @year_2026 = foundation.fiscal_years.reload.find { |year| year.starts_on.year == 2026 }
    12.times { |n| post(foundation, Date.new(2026, 1, 2) + (n * 15), "Recette du bar", :caisse, :bar, 1_000 + n, team: cuisine) }
    post(foundation, Date.new(2026, 3, 3), "Facture d'énergie", :energie, :fournisseurs, 60_000, journal: "purchases", party: fournisseur)
    post(foundation, Date.new(2026, 3, 20), "Acompte énergie", :fournisseurs, :banque, 75_000, journal: "bank", party: fournisseur)
    post(foundation, Date.new(2026, 4, 1), "Achat sans tiers", :achats, :fournisseurs, 8_000, team: cuisine)
    post(foundation, Date.new(2026, 8, 1), "Séjour facturé", :clients, :hebergement, 90_000, journal: "sales", party: @client)
    reversed = post(foundation, Date.new(2026, 5, 5), "Erreur", :achats, :banque, 5_000)
    Accounting::ReverseEntry.new(journal_entry: reversed, entry_date: Date.new(2026, 5, 6)).run!
  end

  def build_treasury
    @bank = build_cash_account(foundation, accounts[:banque], name: "Triodos")
    @cash = build_cash_account(foundation, accounts[:caisse], name: "Caisse du domaine", kind: "cash")
    import = CodaImport.create!(filename: "decembre.cod", sha256: SecureRandom.hex(32), content: "x")
    @statement = CodaStatement.create!(coda_import: import, cash_account: bank, sequence_number: "012", period_year: 2026,
                                       old_balance_cents: 400_000, new_balance_cents: 452_000, new_balance_date: Date.new(2026, 12, 10))
    build_cash_entry(bank, amount_cents: 60_000, entry_date: Date.new(2026, 12, 8), label: "Virement Dupont").update!(external_ref: "CODA-S#{statement.id}-1")
    build_cash_entry(bank, amount_cents: -8_000, entry_date: Date.new(2026, 12, 9), label: "Boulangerie").update!(external_ref: "CODA-S#{statement.id}-2")
    build_cash_entry(bank, amount_cents: 12_500, entry_date: Date.new(2026, 12, 15), label: "Virement Martin")
    build_cash_entry(cash, amount_cents: 5_000, entry_date: Date.new(2026, 12, 3), label: "Bar du jeudi")
    build_cash_entry(cash, amount_cents: -1_500, entry_date: Date.new(2026, 12, 4), label: "Pain")
    expected = Finance::CashSheet.accounting_balance(cash_account: cash, up_to: Date.new(2026, 12, 5))
    CashCount.create!(cash_account: cash, counted_on: Date.new(2026, 12, 5), status: "validated", validated_at: Time.current,
                      expected_cents: expected, counted_cents: expected - 200, difference_cents: -200, resolution: "unexplained", comment: "Rendu trop vite")
    customer = Customer.create!(first_name: "Jeanne", last_name: "Dupont", email: "jeanne@example.test")
    { 12 => 60_000, -40 => 20_000 }.each do |days, total|
      Stay.create!(customer: customer, arrival_date: TODAY + days, departure_date: TODAY + days + 2, total_amount_cents: total,
                   payment_status: "pending", status: "confirmed")
    end
    Payment.create!(stay: Stay.last, amount_cents: 5_000, payment_method: "bank_transfer", status: "paid")
    Liability.create!(label: "Litige toiture", kind: "dispute", legal_entity: foundation, claimed_cents: 900_000, retained_cents: 700_000, expected_on: TODAY + 20)
  end

  def build_stripe
    stripe = CashAccount.create!(name: "Stripe", kind: "stripe", legal_entity: foundation, general_account: accounts[:stripe], stripe_account_key: "claudy")
    2.times do |n|
      payout = StripePayout.create!(account_key: "claudy", cash_account: stripe, stripe_id: "po_#{n}", amount_cents: 126_600, arrival_date: Date.new(2026, 11, 5 + n))
      StripeBalanceTransaction.create!(stripe_payout: payout, account_key: "claudy", stripe_id: "txn_#{n}", kind: "charge", category: "lodging",
                                       gross_cents: 130_000, fee_cents: 3_100, net_cents: 126_900, occurred_at: Time.zone.local(2026, 11, 3))
      StripeBalanceTransaction.create!(stripe_payout: payout, account_key: "claudy", stripe_id: "fee_#{n}", kind: "stripe_fee",
                                       gross_cents: -300, fee_cents: 0, net_cents: -300, occurred_at: Time.zone.local(2026, 11, 3))
    end
    StripeFeeInvoice.create!(account_key: "claudy", period_month: Date.new(2026, 11, 1), declared_fee_cents: 7_000)
  end

  def build_srl
    build_fiscal_year(srl, year: 2026)
    sale = [{ account: accounts[:clients], third_party: @client, debit_cents: 121_000 }, { account: accounts[:hebergement], credit_cents: 100_000 },
            { account: accounts[:tva_due], credit_cents: 21_000 }]
    purchase = [{ account: accounts[:achats], debit_cents: 10_000 }, { account: accounts[:tva_deductible], debit_cents: 2_100 },
                { account: accounts[:fournisseurs], third_party: fournisseur, credit_cents: 12_100 }]
    { "sales" => sale, "purchases" => purchase }.each do |journal, lines|
      Accounting::PostDocument.new(legal_entity: srl, journal: journal, entry_date: Date.new(2026, 11, 3), label: "Pièce de novembre", lines: lines).run!
    end
    post(srl, Date.new(2026, 11, 20), "Carburant payé par carte", :achats, :banque, 4_000, journal: "bank")
    post(srl, Date.new(2026, 11, 21), "Recette sans facture", :banque, :bar, 3_000, journal: "bank")
    post(srl, Date.new(2026, 10, 20), "TVA du trimestre d'avant", :tva_due, :banque, 1_000, journal: "bank")
  end

  def build_consignment
    eline = Consignor.create!(name: "Eline", email: "eline@example.test", settlement_mode: "invoice", commission_percent: 20, starts_on: Date.new(2026, 1, 1))
    [10, 11].each do |month|
      report = ConsignmentReport.create!(consignor: eline, period_month: Date.new(2026, month, 1), status: "declared", declared_at: Time.zone.local(2026, month, 28))
      report.consignment_report_lines.create!(label: "Savon", quantity: month, unit_price_cents: 650)
    end
  end
end
