require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Epic #244, phase 3 — le relevé de rémunération d'un porteur, et son paiement.
#
# Une prestation tenue portait sa rémunération figée depuis la phase 1 ; rien ne
# la payait. L'invariant qui tient tout : une prestation n'est relevée qu'UNE
# fois — sinon on paie deux fois le même travail.
RSpec.describe "Porteurs — relevé de rémunération (epic #244, phase 3)", type: :request do
  include Devise::Test::IntegrationHelpers
  include FinanceBuilders

  let(:user) { User.create!(email: "compta-porteurs@les4sources.be", password: "password123") }
  let!(:entity) { LegalEntity.find_by(name: "Fondation Les 4 Sources") || build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:fiscal_year) { build_fiscal_year(entity) }
  let!(:bank_general) { build_general_account(code: "550000", name: "Banque") }
  let!(:fee_account) { build_general_account(code: "616000", name: "Rémunérations d'intervenants", klass: 6, nature: "expense") }
  let!(:supplier_account) { build_general_account(code: "440000", name: "Fournisseurs", klass: 4, nature: "liability") }
  let!(:cash_account) { build_cash_account(entity, bank_general) }

  let!(:team) { Team.create!(name: "Transmission") }
  let!(:carrier) { Human.create!(name: "Sébastien", email: "seb@les4sources.be") }
  let!(:experience) { Experience.create!(name: "Initiation vannerie", human: carrier, team: team, duration_hours: 2) }
  let(:customer) { Customer.create!(email: "client-porteur@example.com", first_name: "Léa", customer_type: "individual") }
  let(:stay) do
    Stay.create!(customer: customer, status: "confirmed",
                 arrival_date: Date.current - 40, departure_date: Date.current - 38)
  end

  before { sign_in user }

  def slot(on:, exp: experience)
    ExperienceAvailability.create!(experience: exp, available_on: on, starts_at: "10:00", duration_minutes: 120)
  end

  # Une prestation TENUE : confirmée, passée, verdict posé, rémunération figée.
  def held_booking(on: Date.current - 30, exp: experience)
    booking = ExperienceBooking.create!(experience_availability: slot(on: on, exp: exp), stay: stay,
                                        participants: 2, status: "confirmed")
    booking.update_columns(outcome: "held", outcome_recorded_at: Time.current)
    booking.reload
  end

  describe "la sélection" do
    it "ne retient que le tenu, jamais le déjà relevé" do
      tenue = held_booking
      autre = held_booking(on: Date.current - 20)
      ExperienceBooking.create!(experience_availability: slot(on: Date.current - 10), stay: stay,
                                participants: 1, status: "confirmed")

      selection = CarrierStatements::Selection.new(human: carrier)
      expect(selection.bookings).to match_array([tenue, autre])

      CarrierStatements::Generate.new(human: carrier, period_from: Date.current - 60, period_to: Date.current).run!
      expect(CarrierStatements::Selection.new(human: carrier).bookings).to be_empty
    end

    it "borne la période quand on lui en donne une" do
      vieille = held_booking(on: Date.current - 300)
      recente = held_booking(on: Date.current - 10)

      selection = CarrierStatements::Selection.new(human: carrier, period_from: Date.current - 30, period_to: Date.current)
      expect(selection.bookings).to eq([recente])
      expect(selection.bookings).not_to include(vieille)
    end
  end

  describe "générer" do
    it "produit un brouillon avec ses lignes et son total" do
      held_booking
      held_booking(on: Date.current - 20)

      service = CarrierStatements::Generate.new(human: carrier, period_from: Date.current - 60, period_to: Date.current)
      statement = service.run!

      expect(statement).to be_draft
      expect(statement.carrier_statement_lines.count).to eq(2)
      expect(statement.total_fee_cents).to eq(statement.carrier_statement_lines.sum(:fee_cents))
      expect(statement.total_fee_cents).to be_positive
      expect(statement.token).to be_present
      expect(statement.posted_at).to be_nil
    end

    it "refuse quand il n'y a rien à relever" do
      service = CarrierStatements::Generate.new(human: carrier, period_from: Date.current - 60, period_to: Date.current)
      expect(service.run).to be(false)
      expect(service.error_message).to include("Aucune prestation tenue")
    end

    it "refuse un deuxième brouillon" do
      held_booking
      CarrierStatements::Generate.new(human: carrier, period_from: Date.current - 60, period_to: Date.current).run!

      held_booking(on: Date.current - 5)
      service = CarrierStatements::Generate.new(human: carrier, period_from: Date.current - 60, period_to: Date.current)
      expect(service.run).to be(false)
      expect(service.error_message).to include("déjà un relevé en brouillon")
    end

    it "vise le trimestre civil précédent par défaut" do
      from, to = CarrierStatements::Generate.default_period(Date.new(2026, 5, 12))
      expect(from).to eq(Date.new(2026, 1, 1))
      expect(to).to eq(Date.new(2026, 3, 31))
    end

    it "ne relève jamais deux fois la même prestation" do
      tenue = held_booking
      statement = CarrierStatements::Generate.new(human: carrier, period_from: Date.current - 60, period_to: Date.current).run!

      doublon = CarrierStatementLine.new(carrier_statement: statement, experience_booking: tenue, fee_cents: 100)
      expect(doublon).not_to be_valid
      expect(doublon.errors[:experience_booking_id].join).to include("déjà relevée")
    end
  end

  # Michael, 2026-12-29 : la SRL facture 40 €/h à la Fondation et doit 30 €/h à
  # la personne, sur son compte gérant. Le total du relevé reste ce qu'elle facture.
  describe "la part de la personne payée via une société" do
    let(:srl) { ThirdParty.create!(name: "SPRL Domaine d'Ahinvaux", kind: "supplier", email: "srl@example.com") }

    def generate
      CarrierStatements::Generate.new(human: carrier, period_from: Date.current - 60, period_to: Date.current).run!
    end

    it "est de 30 €/h quand la société en facture 40" do
      carrier.update!(carrier_payee: srl)
      held_booking
      statement = generate

      expect(statement.total_fee_cents).to eq(8_000)
      expect(statement.person_share_cents).to eq(6_000)
    end

    it "suit un montant corrigé et le tarif réglé dans les Paramètres" do
      carrier.update!(carrier_payee: srl)
      booking = held_booking
      statement = generate
      booking.update!(carrier_fee_cents: 6_000)
      expect(statement.reload.person_share_cents).to eq(4_500)

      Rate.create!(key: "activity.carrier_person_hourly", amount_cents: 2_000, label: "Porteur via société")
      Pricing::Rates.reset!
      expect(CarrierStatement.find(statement.id).person_share_cents).to eq(3_000)
    end

    it "n'existe pas pour une personne payée en direct" do
      held_booking
      expect(generate.person_share_cents).to be_nil
    end

    it "se lit sur la fiche et sur la page du relevé" do
      carrier.update!(carrier_payee: srl)
      held_booking
      statement = generate
      get finance_carrier_statement_path(statement)
      expect(inertia.props[:statement]["personShareCents"]).to eq(6_000)

      post issue_finance_carrier_statement_path(statement)
      get public_carrier_statement_path(statement.reload.token)
      expect(response.body).to include("Dont part de Sébastien")
    end
  end

  describe "émettre" do
    let(:statement) do
      held_booking
      held_booking(on: Date.current - 20)
      CarrierStatements::Generate.new(human: carrier, period_from: Date.current - 60, period_to: Date.current).run!
    end

    it "fige le total, passe l'écriture et envoie le mail" do
      ActionMailer::Base.deliveries.clear

      post issue_finance_carrier_statement_path(statement)

      statement.reload
      expect(statement).to be_issued
      expect(statement.issued_at).to be_present
      expect(statement.posted_at).to be_present
      expect(statement.sent_at).to be_present
      expect(ActionMailer::Base.deliveries.last.to).to eq([carrier.email])

      entry = JournalEntry.unscoped.find_by(source: statement, journal: "purchases")
      expect(entry).to be_present

      charge = entry.journal_lines.select { |l| l.debit_cents.to_i.positive? }
      expect(charge.map { |l| l.general_account.code }.uniq).to eq(["616000"])
      expect(charge.map(&:team).uniq).to eq([team])
      expect(charge.sum(&:debit_cents)).to eq(statement.total_fee_cents)

      credit = entry.journal_lines.select { |l| l.credit_cents.to_i.positive? }
      expect(credit.size).to eq(1)
      expect(credit.first.general_account.code).to eq("440000")
      expect(credit.first.third_party.name).to eq("Sébastien")
    end

    it "ventile la charge par pôle" do
      autre_team = Team.create!(name: "Accueil")
      autre_exp = Experience.create!(name: "Balade contée", human: carrier, team: autre_team, duration_hours: 1)
      held_booking(on: Date.current - 25)
      held_booking(on: Date.current - 15, exp: autre_exp)

      fresh = CarrierStatements::Generate.new(human: carrier, period_from: Date.current - 60, period_to: Date.current).run!
      CarrierStatements::Issue.new(statement: fresh).run!

      entry = JournalEntry.unscoped.find_by(source: fresh, journal: "purchases")
      charges = entry.journal_lines.select { |l| l.debit_cents.to_i.positive? }
      expect(charges.map { |l| l.team&.name }).to match_array(["Transmission", "Accueil"])
    end

    it "est idempotente : ré-émettre ne repasse ni écriture ni mail" do
      CarrierStatements::Issue.new(statement: statement).run!
      ActionMailer::Base.deliveries.clear

      CarrierStatements::Issue.new(statement: statement.reload).run!

      expect(JournalEntry.unscoped.where(source: statement, journal: "purchases").count).to eq(1)
      expect(ActionMailer::Base.deliveries).to be_empty
    end

    it "s'adresse au tiers qui paie le porteur, et met la dette à son nom" do
      srl = ThirdParty.create!(name: "SPRL Domaine d'Ahinvaux", code: "DOMAINEDAH", kind: "supplier",
                               email: "srl@example.com")
      carrier.update!(carrier_payee: srl)
      ActionMailer::Base.deliveries.clear

      CarrierStatements::Issue.new(statement: statement).run!

      expect(statement.reload.third_party).to eq(srl)
      expect(statement.payable_third_party).to eq(srl)
      mail = ActionMailer::Base.deliveries.last
      expect(mail.to).to eq(["srl@example.com"])
      expect(mail.body.encoded).to include(" de S")
      credit = JournalEntry.unscoped.find_by(source: statement, journal: "purchases")
                           .journal_lines.find { |l| l.credit_cents.to_i.positive? }
      expect(credit.third_party).to eq(srl)
    end

    it "n'échoue pas quand le porteur n'a pas d'email" do
      carrier.update!(email: nil)
      CarrierStatements::Issue.new(statement: statement).run!

      expect(statement.reload).to be_issued
      expect(statement.sent_at).to be_nil
    end
  end

  describe "l'immuabilité" do
    let(:booking) { held_booking }
    let!(:statement) do
      booking
      CarrierStatements::Generate.new(human: carrier, period_from: Date.current - 60, period_to: Date.current).run!
    end

    it "fige le verdict d'une prestation relevée" do
      booking.outcome = "no_show"
      expect(booking).not_to be_valid
      expect(booking.errors[:outcome].join).to include("contre-passation")
    end

    it "refuse de supprimer un relevé émis" do
      CarrierStatements::Issue.new(statement: statement).run!

      delete finance_carrier_statement_path(statement)
      follow_redirect!
      expect(inertia.flash[:alert]).to include("contre-passation")
      expect(CarrierStatement.find_by(id: statement.id)).to be_present
    end

    it "laisse supprimer un brouillon, et rend ses prestations disponibles" do
      delete finance_carrier_statement_path(statement)

      expect(CarrierStatement.find_by(id: statement.id)).to be_nil
      expect(CarrierStatements::Selection.new(human: carrier).bookings).to include(booking)
    end
  end

  describe "« À payer » et le rapprochement" do
    let(:statement) do
      held_booking
      CarrierStatements::Generate.new(human: carrier, period_from: Date.current - 60, period_to: Date.current).run!
    end

    it "n'y met pas un brouillon" do
      statement
      get finance_payables_path
      expect(inertia.props[:rows].to_json).not_to include(statement.reference)
    end

    it "y met un relevé émis, avec sa référence en communication" do
      CarrierStatements::Issue.new(statement: statement).run!

      get finance_payables_path
      expect(inertia.props[:rows].to_json).to include(statement.reference, "Sébastien")
    end

    it "le solde par rapprochement, et le défait si on retire l'affectation" do
      CarrierStatements::Issue.new(statement: statement).run!

      entry = build_cash_entry(cash_account, amount_cents: -statement.total_fee_cents, label: "Virement Sébastien")
      allocation = entry.cash_allocations.create!(general_account: supplier_account,
                                                  amount_cents: -statement.total_fee_cents,
                                                  legal_entity: entity, document: statement)

      expect(statement.reload).to be_paid
      expect(statement.paid_on).to eq(entry.entry_date)

      allocation.destroy!
      expect(statement.reload).to be_issued
      expect(statement.paid_on).to be_nil
    end
  end

  # Un porteur payé sur facture (Manon, octobre 2026) : le relevé se solde par
  # les virements déjà partis, en un ou plusieurs, sans être payé deux fois.
  describe "payer un relevé depuis une ligne bancaire" do
    let(:statement) do
      held_booking
      held_booking(on: Date.current - 20)
      s = CarrierStatements::Generate.new(human: carrier, period_from: Date.current - 60, period_to: Date.current).run!
      CarrierStatements::Issue.new(statement: s).run!
      s.reload
    end

    def virement(cents, communication: nil)
      build_cash_entry(cash_account, amount_cents: -cents, label: "Virement Sébastien", entry_date: Date.current).tap do |e|
        e.update_columns(communication: communication) if communication
      end
    end

    it "affecte la ligne sur le 440000, au tiers de l'écriture du relevé, et la comptabilise" do
      entry = virement(statement.total_fee_cents)
      Finance::RecordCarrierStatementPayment.new(carrier_statement: statement, cash_entry: entry).run!

      allocation = entry.reload.cash_allocations.sole
      expect(allocation.general_account).to eq(supplier_account)
      expect(allocation.document).to eq(statement)
      expect(allocation.third_party).to eq(ThirdParty.find_by(human: carrier))
      expect(allocation.legal_entity).to eq(entity)
      expect(entry).to be_posted
      expect(statement.reload).to be_paid
    end

    it "se solde en deux virements, et reste dû entre les deux" do
      moitie = statement.total_fee_cents / 2
      Finance::RecordCarrierStatementPayment.new(carrier_statement: statement, cash_entry: virement(moitie)).run!
      expect(statement.reload).to be_issued
      expect(statement.remaining_cents).to eq(statement.total_fee_cents - moitie)

      Finance::RecordCarrierStatementPayment.new(carrier_statement: statement,
                                                 cash_entry: virement(statement.total_fee_cents - moitie)).run!
      expect(statement.reload).to be_paid

      get finance_payables_path
      expect(inertia.props[:rows].to_json).not_to include(statement.reference)
    end

    it "refuse un brouillon, une ligne entrante et un surpaiement" do
      statement
      held_booking(on: Date.current - 5)
      brouillon = CarrierStatements::Generate.new(human: carrier, period_from: Date.current - 10, period_to: Date.current).run!
      expect { Finance::RecordCarrierStatementPayment.new(carrier_statement: brouillon, cash_entry: virement(100)).run! }
        .to raise_error(Finance::RecordCarrierStatementPayment::NotPayable)

      entrante = build_cash_entry(cash_account, amount_cents: 1_000, label: "Remboursement")
      expect { Finance::RecordCarrierStatementPayment.new(carrier_statement: statement, cash_entry: entrante).run! }
        .to raise_error(Finance::RecordCarrierStatementPayment::WrongDirection)

      expect do
        Finance::RecordCarrierStatementPayment.new(carrier_statement: statement, cash_entry: virement(statement.total_fee_cents + 100),
                                                   amount_cents: statement.total_fee_cents + 100).run!
      end.to raise_error(Finance::RecordCarrierStatementPayment::TooMuch)
    end

    it "propose le relevé dans la file quand la communication porte sa référence" do
      entry = virement(4_200, communication: "Paiement #{statement.reference}")
      matches = Finance::MatchCarrierStatements.new.for_entry(entry)
      expect(matches.map(&:statement)).to eq([statement])
      expect(matches.first.confidence).to eq(Finance::MatchCarrierStatements::REFERENCE_CONFIDENCE)

      get finance_unallocated_cash_entries_path
      expect(response.body).to include("Payer ce relevé")

      post pay_carrier_statement_finance_cash_entry_path(entry, carrier_statement_id: statement.id)
      expect(entry.reload.cash_allocations.sole.document).to eq(statement)
    end

    it "se rapproche depuis la page du relevé, ligne choisie à la main" do
      entry = virement(statement.total_fee_cents)

      get finance_carrier_statement_path(statement)
      expect(inertia.props[:candidates].sole["label"]).to include("Virement Sébastien")

      post pay_finance_carrier_statement_path(statement), params: { cash_entry_id: entry.id }
      expect(response).to redirect_to(finance_carrier_statement_path(statement))
      expect(statement.reload).to be_paid

      get finance_carrier_statement_path(statement)
      expect(inertia.props[:payments].sole).to include("cents" => statement.total_fee_cents)
      expect(inertia.props[:candidates]).to eq([])
    end
  end

  # Le porteur payé via un tiers depuis l'émission (Steph, octobre 2026 : payée
  # via la SPRL comme Olivier, Seb et Magali). La dette était au nom du porteur.
  describe "repasser au nom du tiers qui paie le porteur" do
    let(:srl) { ThirdParty.create!(name: "SPRL Domaine d'Ahinvaux", code: "DOMAINEDAH", kind: "supplier") }
    # Émis AVANT que la fiche du porteur ne change : c'est tout le cas.
    let!(:statement) do
      held_booking
      s = CarrierStatements::Generate.new(human: carrier, period_from: Date.current - 60, period_to: Date.current).run!
      CarrierStatements::Issue.new(statement: s).run!
      s.reload
    end

    def credit_line(entry) = entry.journal_lines.find { |l| l.credit_cents.to_i.positive? }

    it "n'a rien à faire tant que la fiche du porteur ne change pas" do
      expect(CarrierStatements::Repost.new(statement: statement)).not_to be_needed
      expect {
        CarrierStatements::Repost.new(statement: statement).run!
      }.to raise_error(CarrierStatements::Repost::Refused, /déjà adressé/)
    end

    it "contre-passe l'écriture et la repasse avec la dette au nom du tiers, sans email" do
      old_entry = JournalEntry.find_by(source: statement, journal: "purchases")
      carrier.update!(carrier_payee: srl)
      ActionMailer::Base.deliveries.clear

      service = CarrierStatements::Repost.new(statement: statement.reload)
      expect(service).to be_needed
      repasse = service.run!

      mirror = JournalEntry.find_by(reversal_of_id: old_entry.id)
      dette_annulee = mirror.journal_lines.find { |l| l.general_account == supplier_account }
      expect(dette_annulee.debit_cents).to eq(statement.total_fee_cents)
      expect(dette_annulee.third_party).to eq(ThirdParty.find_by(human: carrier))
      expect(old_entry.reload.source).to be_nil

      entry = JournalEntry.find_by(source: repasse, journal: "purchases")
      expect(entry).not_to eq(old_entry)
      expect(entry.legal_entity).to eq(entity)
      expect(credit_line(entry).third_party).to eq(srl)
      expect(credit_line(entry).credit_cents).to eq(statement.total_fee_cents)
      expect(entry.journal_lines.select { |l| l.debit_cents.to_i.positive? }.map(&:team)).to eq([team])

      expect(repasse.third_party).to eq(srl)
      expect(repasse.payable_third_party).to eq(srl)
      expect(repasse).to be_issued
      expect(ActionMailer::Base.deliveries).to be_empty
      expect(CarrierStatements::Repost.new(statement: repasse)).not_to be_needed
    end

    it "laisse ensuite payer la SPRL, lettrée sur le même tiers" do
      carrier.update!(carrier_payee: srl)
      repasse = CarrierStatements::Repost.new(statement: statement).run!
      ligne = build_cash_entry(cash_account, amount_cents: -repasse.total_fee_cents, label: "SPRL", entry_date: Date.current)

      Finance::RecordCarrierStatementPayment.new(carrier_statement: repasse, cash_entry: ligne).run!

      expect(ligne.reload.cash_allocations.sole.third_party).to eq(srl)
      expect(repasse.reload).to be_paid
    end

    it "refuse quand un virement est déjà rapproché" do
      ligne = build_cash_entry(cash_account, amount_cents: -1_000, label: "Acompte", entry_date: Date.current)
      Finance::RecordCarrierStatementPayment.new(carrier_statement: statement, cash_entry: ligne, amount_cents: 1_000).run!
      carrier.update!(carrier_payee: srl)

      expect {
        CarrierStatements::Repost.new(statement: statement.reload).run!
      }.to raise_error(CarrierStatements::Repost::Refused, /virement/)
    end

    it "se fait depuis la page du relevé" do
      carrier.update!(carrier_payee: srl)

      get finance_carrier_statement_path(statement)
      expect(inertia.props[:repost]).to include("to" => "SPRL Domaine d'Ahinvaux")

      post repost_finance_carrier_statement_path(statement)

      expect(response).to redirect_to(finance_carrier_statement_path(statement))
      expect(statement.reload.third_party).to eq(srl)
      follow_redirect!
      expect(inertia.props[:statement]["payee"]).to eq("SPRL Domaine d'Ahinvaux")
      expect(inertia.props[:repost]).to be_nil
    end
  end

  # Michael, 2026-11-12 : relevé #8 d'Olivier émis avec des rémunérations
  # fausses et des lignes en trop, et aucun écran pour le corriger.
  describe "rouvrir un relevé émis pour le corriger" do
    let!(:premiere) { held_booking(on: Date.current - 30) }
    let!(:seconde) { held_booking(on: Date.current - 20) }
    let!(:statement) do
      s = CarrierStatements::Generate.new(human: carrier, period_from: Date.current - 60, period_to: Date.current).run!
      CarrierStatements::Issue.new(statement: s).run!
      s.reload
    end

    it "contre-passe l'écriture et remet le relevé en brouillon, sans email" do
      old_entry = JournalEntry.find_by(source: statement, journal: "purchases")
      ActionMailer::Base.deliveries.clear

      rouvert = CarrierStatements::Reopen.new(statement: statement, reason: "lignes en double").run!

      expect(rouvert).to be_draft
      expect(rouvert.issued_at).to be_nil
      expect(rouvert.posted_at).to be_nil
      expect(rouvert.sent_at).to be_nil
      mirror = JournalEntry.find_by(reversal_of_id: old_entry.id)
      expect(mirror.label).to include("rouvert pour correction : lignes en double")
      dette = mirror.journal_lines.find { |l| l.general_account == supplier_account }
      expect(dette.debit_cents).to eq(statement.total_fee_cents)
      expect(old_entry.reload.source).to be_nil
      expect(ActionMailer::Base.deliveries).to be_empty
      expect(CarrierStatement.awaiting_payment).not_to include(rouvert)
    end

    it "laisse corriger et retirer des lignes, puis réémettre avec une nouvelle écriture" do
      old_entry = JournalEntry.find_by(source: statement, journal: "purchases")
      CarrierStatements::Reopen.new(statement: statement).run!

      premiere.reload.update!(carrier_fee: "40")
      ligne = statement.carrier_statement_lines.find_by(experience_booking: premiere)
      expect(ligne.reload.fee_cents).to eq(4_000)
      expect(statement.reload.total_fee_cents).to eq(4_000 + seconde.carrier_fee_cents)

      CarrierStatements::RemoveLine.new(line: statement.carrier_statement_lines.find_by(experience_booking: seconde), pay: false).run!
      expect(statement.reload.total_fee_cents).to eq(4_000)
      expect(seconde.reload.carrier_fee_cents).to eq(0)

      ActionMailer::Base.deliveries.clear
      CarrierStatements::Issue.new(statement: statement.reload).run!

      entry = JournalEntry.find_by(source: statement, journal: "purchases")
      expect(entry).not_to eq(old_entry)
      expect(entry.journal_lines.find { |l| l.general_account == supplier_account }.credit_cents).to eq(4_000)
      expect(statement.reload).to be_issued
      expect(ActionMailer::Base.deliveries.last.to).to eq([carrier.email])
    end

    it "« Reporter » renvoie la prestation au prochain relevé, « Ne pas payer » l'en écarte" do
      CarrierStatements::Reopen.new(statement: statement).run!

      CarrierStatements::RemoveLine.new(line: statement.carrier_statement_lines.find_by(experience_booking: premiere)).run!
      CarrierStatements::RemoveLine.new(line: statement.carrier_statement_lines.find_by(experience_booking: seconde), pay: false).run!

      expect(CarrierStatements::Selection.new(human: carrier).bookings).to eq([premiere])
    end

    it "garde la rémunération figée tant que le relevé est émis" do
      premiere.reload.carrier_fee = "10"
      expect(premiere).not_to be_valid
      expect(premiere.errors[:base].join).to include("Rouvre le relevé")

      expect {
        CarrierStatements::RemoveLine.new(line: statement.carrier_statement_lines.first).run!
      }.to raise_error(CarrierStatements::RemoveLine::Refused, /rouvre-le/)
    end

    it "refuse quand un virement est déjà rapproché" do
      ligne = build_cash_entry(cash_account, amount_cents: -1_000, label: "Acompte", entry_date: Date.current)
      Finance::RecordCarrierStatementPayment.new(carrier_statement: statement, cash_entry: ligne, amount_cents: 1_000).run!

      service = CarrierStatements::Reopen.new(statement: statement.reload)
      expect(service).not_to be_possible
      expect { service.run! }.to raise_error(CarrierStatements::Reopen::Refused, /virement/)
    end

    it "refuse quand le porteur a déjà un autre brouillon" do
      held_booking(on: Date.current - 5)
      CarrierStatements::Generate.new(human: carrier, period_from: Date.current - 10, period_to: Date.current).run!

      expect {
        CarrierStatements::Reopen.new(statement: statement).run!
      }.to raise_error(CarrierStatements::Reopen::Refused, /déjà un relevé en brouillon/)
    end

    it "se fait depuis la page du relevé : rouvrir, corriger, retirer" do
      get finance_carrier_statement_path(statement)
      expect(inertia.props[:reopen]).to include("refusal" => nil)

      post reopen_finance_carrier_statement_path(statement), params: { reason: "rémunérations fausses" }
      expect(response).to redirect_to(finance_carrier_statement_path(statement))
      expect(statement.reload).to be_draft

      get finance_carrier_statement_path(statement)
      expect(inertia.props[:statement]["stage"]).to eq("draft")
      expect(inertia.props[:reopen]).to be_nil

      ligne = statement.carrier_statement_lines.find_by(experience_booking: premiere)
      patch finance_carrier_statement_line_path(statement, ligne), params: { fee: "55,50" }
      expect(ligne.reload.fee_cents).to eq(5_550)
      expect(premiere.reload.carrier_fee_cents).to eq(5_550)

      patch finance_carrier_statement_line_path(statement, ligne), params: { fee: "beaucoup" }
      follow_redirect!
      expect(inertia.flash[:alert]).to include("Montant illisible")

      autre = statement.carrier_statement_lines.find_by(experience_booking: seconde)
      delete finance_carrier_statement_line_path(statement, autre, pay: 0)
      expect(statement.reload.carrier_statement_lines.count).to eq(1)
      expect(statement.total_fee_cents).to eq(5_550)
    end
  end

  describe "les écrans" do
    it "liste les porteurs et ce qu'on leur doit" do
      held_booking
      get finance_carrier_statements_path

      expect_inertia.to render_component("finance/carrier_statements/index")
      expect(inertia.props[:carriers].sole["name"]).to include("Sébastien")
      expect(inertia.props[:carriers].sole["pending"].sole).to include("activity" => "Initiation vannerie")
    end

    it "affiche un relevé et son détail" do
      held_booking
      statement = CarrierStatements::Generate.new(human: carrier, period_from: Date.current - 60, period_to: Date.current).run!

      get finance_carrier_statement_path(statement)
      expect_inertia.to render_component("finance/carrier_statements/show")
      expect(inertia.props[:lines].sole["label"]).to include("Initiation vannerie")
      expect(inertia.props[:statement]).to include("reference" => statement.reference, "stage" => "draft")
    end

    it "ouvre la page à jeton sans connexion" do
      held_booking
      statement = CarrierStatements::Generate.new(human: carrier, period_from: Date.current - 60, period_to: Date.current).run!
      CarrierStatements::Issue.new(statement: statement).run!

      sign_out user
      get public_carrier_statement_path(statement.token)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Sébastien")
      expect(response.body).to include(statement.reference)
    end

    it "renvoie une page d'erreur lisible sur un jeton inconnu" do
      sign_out user
      get public_carrier_statement_path("nimportequoi")

      expect(response).to have_http_status(:not_found)
      expect(response.body).to include("plus valable")
    end
  end

  # Michael, 2026-12-29 : relevé #22 d'Olivier, dont les activités sont une
  # partie de la facture 2026-013 que la SPRL avait déjà envoyée.
  describe "déjà facturé par le tiers qui paie le porteur" do
    let(:srl) { ThirdParty.create!(name: "SPRL Domaine d'Ahinvaux", code: "DOMAINEDAH", kind: "supplier", email: "srl@example.com") }
    let(:statement) do
      carrier.update!(carrier_payee: srl)
      held_booking
      CarrierStatements::Generate.new(human: carrier, period_from: Date.current - 60, period_to: Date.current).run!
    end

    def facture(cents: 551_987, third_party: srl, number: "2026-013", **attributes)
      PurchaseInvoice.create!(legal_entity: entity, third_party: third_party, number: number, issued_on: Date.current,
                              total_cents: cents, status: "to_process", **attributes)
    end

    def lier(invoice) = CarrierStatements::LinkInvoice.new(statement: statement.reload, purchase_invoice: invoice).run!

    it "contre-passe l'écriture d'un relevé émis et le sort de « À payer », sans email" do
      invoice = facture
      CarrierStatements::Issue.new(statement: statement).run!
      ancienne = JournalEntry.find_by(source: statement, journal: "purchases")
      ActionMailer::Base.deliveries.clear

      post link_invoice_finance_carrier_statement_path(statement), params: { purchase_invoice_id: invoice.id }

      expect(statement.reload).to be_invoiced
      expect(statement.purchase_invoice).to eq(invoice)
      expect(statement.posted_at).to be_nil
      expect(JournalEntry.find_by(source: statement)).to be_nil
      lignes = [ancienne, JournalEntry.find_by!(reversal_of_id: ancienne.id)].flat_map(&:journal_lines)
      expect(lignes.group_by(&:general_account).values).to all(satisfy { |g| g.sum(&:debit_cents) == g.sum(&:credit_cents) })
      expect(ActionMailer::Base.deliveries).to be_empty

      get finance_payables_path
      expect(inertia.props[:rows].to_json).not_to include(statement.reference)

      get finance_carrier_statement_path(statement)
      expect(inertia.props[:invoicing]["linked"]["label"]).to include("2026-013")
      expect(inertia.props[:statement]["status"]["label"]).to eq("Déjà facturé")

      get public_carrier_statement_path(statement.token)
      expect(response.body).to include("2026-013", "rien à verser en plus")
    end

    it "lie un brouillon sans jamais l'écrire au grand livre, et libère la place d'un nouveau brouillon" do
      expect { lier(facture) }.not_to change(JournalEntry, :count)
      expect(statement.reload).to be_invoiced

      held_booking(on: Date.current - 5)
      suivant = CarrierStatements::Generate.new(human: carrier, period_from: Date.current - 60, period_to: Date.current).run!
      expect(suivant.carrier_statement_lines.count).to eq(1)
    end

    it "se défait : rouvert, il redevient un brouillon détaché de la facture" do
      lier(facture)

      post reopen_finance_carrier_statement_path(statement)

      expect(statement.reload).to be_draft
      expect(statement.purchase_invoice).to be_nil
    end

    it "ne s'émet pas et ne se paie pas : c'est la facture qui se paie" do
      lier(facture)
      expect { CarrierStatements::Issue.new(statement: statement.reload).run! }.to raise_error(CarrierStatements::Issue::AlreadyInvoiced)

      ligne = build_cash_entry(cash_account, amount_cents: -1_000, label: "SPRL", entry_date: Date.current)
      expect {
        Finance::RecordCarrierStatementPayment.new(carrier_statement: statement, cash_entry: ligne).run!
      }.to raise_error(Finance::RecordCarrierStatementPayment::NotPayable, /2026-013/)
    end

    it "refuse la facture d'un autre, une facture trop petite, et un relevé déjà rapproché" do
      autre = ThirdParty.create!(name: "Autre", code: "AUTRE", kind: "supplier")
      expect { lier(facture(third_party: autre)) }.to raise_error(CarrierStatements::LinkInvoice::Refused, /ne vient pas de/)
      expect { lier(facture(cents: 100, number: "petite")) }.to raise_error(CarrierStatements::LinkInvoice::Refused, /plus petite/)

      CarrierStatements::Issue.new(statement: statement.reload).run!
      ligne = build_cash_entry(cash_account, amount_cents: -1_000, label: "SPRL", entry_date: Date.current)
      Finance::RecordCarrierStatementPayment.new(carrier_statement: statement, cash_entry: ligne, amount_cents: 1_000).run!
      expect { lier(facture) }.to raise_error(CarrierStatements::LinkInvoice::Refused, /virement/)
    end

    it "ne couvre pas plus de relevés que le montant de la facture" do
      invoice = facture(cents: statement.total_fee_cents)
      lier(invoice)
      held_booking(on: Date.current - 5)
      second = CarrierStatements::Generate.new(human: carrier, period_from: Date.current - 60, period_to: Date.current).run!

      expect(CarrierStatements::LinkInvoice.new(statement: second, purchase_invoice: invoice).refusal).to include("plus petite")
    end

    it "suit sa facture dans l'année des porteurs : dû, puis payé" do
      invoice = facture
      lier(invoice)
      expect(Reports::CarrierYear.statement_state(statement.reload)).to eq("issued")

      invoice.update_columns(status: "paid")
      expect(Reports::CarrierYear.statement_state(statement.reload)).to eq("paid")
    end
  end
end
