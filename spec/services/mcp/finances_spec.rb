require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Les outils des finances (Michael, 2026-10-05) : la file « À affecter », les
# rapprochements, les factures d'achat, les notes de frais, la caisse, les
# décomptes et le batch cooking — aperçu d'abord, accord ensuite.
RSpec.describe Mcp::Server, "finances" do
  include FinanceBuilders

  let!(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:fiscal_year) { build_fiscal_year(entity, year: Date.current.year) }
  let!(:banque) { build_general_account(code: "550000", name: "Banque") }
  let!(:caisse_generale) { build_general_account(code: "570000", name: "Caisse") }
  let!(:fournisseurs) { build_general_account(code: "440000", name: "Fournisseurs", klass: 4, nature: "liability") }
  let!(:clients) { build_general_account(code: "400000", name: "Clients", klass: 4) }
  let!(:energie) { build_general_account(code: "612000", name: "Énergie", klass: 6, nature: "expense") }
  let!(:fournitures) { build_general_account(code: "604000", name: "Fournitures", klass: 6, nature: "expense") }
  let!(:bar) { build_general_account(code: "700300", name: "Bar et cellier", klass: 7, nature: "revenue") }
  let!(:compte_bancaire) { build_cash_account(entity, banque, name: "Belfius") }
  let!(:caisse) { build_cash_account(entity, caisse_generale, name: "Caisse du domaine", kind: "cash") }
  let!(:technique) { Team.create!(name: "Pôle Technique") }

  let!(:chloe) { Human.create!(name: "Chloé", email: "chloe@example.com") }
  let(:user) { User.create!(email: "chloe@example.com", password: "secret123456", human: chloe) }
  let(:server) { described_class.new(user: user) }
  let(:jour) { Date.current }

  def outil(name, arguments, serveur: server)
    serveur.handle({ "jsonrpc" => "2.0", "id" => 1, "method" => "tools/call",
                     "params" => { "name" => name, "arguments" => arguments } })[:result]
  end

  def texte(result) = result[:content].first[:text]

  def confirme(name, arguments, serveur: server)
    apercu = outil(name, arguments, serveur: serveur)
    expect(apercu[:isError]).to be(false), texte(apercu)
    resultat = outil(name, arguments.merge("confirmation" => texte(apercu)[/confirmation: "([^"]+)"/, 1]), serveur: serveur)
    expect(resultat[:isError]).to be(false), texte(resultat)
    resultat
  end

  def ligne(cents, label: "Virement", **attrs)
    build_cash_entry(compte_bancaire, amount_cents: cents, entry_date: jour, label: label).tap { |e| e.update!(attrs) if attrs.any? }
  end

  it "lit le budget en brouillon, l'enregistre puis corrige une ligne" do
    technique # le pôle existe
    annee = jour.year + 1
    avant = texte(outil("budget", { "annee" => annee }))
    expect(avant).to include("Budget #{annee} de Fondation Les 4 Sources (BROUILLON")

    apercu = texte(outil("modifier_budget", { "annee" => annee, "motif" => "budget #{annee}",
                                                "lignes" => [{ "pole" => "Technique", "compte" => "612000", "montant" => "1 800" }] }))
    expect(apercu).to include("APERÇU", "Pôle Technique · 612000 Énergie : rien → 1800,00 €")
    expect(BudgetLine.count).to eq(0)

    confirme("modifier_budget", { "annee" => annee, "motif" => "budget #{annee}",
                                  "lignes" => [{ "pole" => "Technique", "compte" => "612000", "montant" => "1 800" }] })
    expect(BudgetLine.sole).to have_attributes(team: technique, general_account: energie, amount_cents: 180_000)
    expect(texte(outil("budget", { "annee" => annee }))).to include("612000 Énergie (charge) : réel 0,00 € · prévu 1800,00 €")

    refus = outil("modifier_budget", { "annee" => annee, "lignes" => [{ "compte" => "550000", "montant" => "10" }] })
    expect(texte(refus)).to include("n'est pas un compte de charges ou de produits")
  end

  it "enregistre la taxe d'Yvoir comme litige, la montre dans À payer et la trésorerie, puis la solde" do
    ThirdParty.create!(name: "Commune d'Yvoir", kind: "supplier")
    arguments = { "libelle" => "Taxe communale d'hébergement 2021-2025", "nature" => "litige", "creancier" => "Yvoir",
                  "reclame" => "12000", "bas" => "6000", "haut" => "12000", "date_probable" => (jour + 60).iso8601,
                  "motif" => "courrier de la commune" }

    apercu = texte(outil("enregistrer_dette_litige", arguments))
    expect(apercu).to include("APERÇU", "retenu 12000,00 €", "fourchette 6000,00 € – 12000,00 €")
    expect(Liability.count).to eq(0)

    confirme("enregistrer_dette_litige", arguments)
    taxe = Liability.last
    expect(taxe).to have_attributes(kind: "dispute", retained_cents: 1_200_000, legal_entity: entity)
    expect(texte(outil("a_payer", {}))).to include("Dettes et litiges sans facture", "Dette ##{taxe.id}")
    ligne(50_000)
    expect(texte(outil("tresorerie", {}))).to include("Dont dettes et litiges sans facture : 12000,00 €", "Peut-on dépenser ?")

    confirme("enregistrer_dette_litige", { "dette" => taxe.id, "statut" => "soldee", "motif" => "payée" })
    expect(taxe.reload.status).to eq("settled")
  end

  it "affecte une ligne en deux parts, la comptabilise, puis annule la passation" do
    entry = ligne(15_000, counterparty_name: "Les Amis du Four")
    expect(texte(outil("lignes_tresorerie", {}))).to include("Ligne ##{entry.id}", "Les Amis du Four", "à affecter")

    apercu = texte(outil("affecter_ligne", { "ligne" => entry.id, "parts" => [
                                             { "compte" => "700300", "montant" => "100", "pole" => "technique" },
                                             { "compte" => "604000", "montant" => "50" }
                                           ] }))
    expect(apercu).to include("100,00 € → 700300", "Après : ligne entièrement affectée et comptabilisée")
    expect(entry.reload.cash_allocations).to be_empty

    confirme("affecter_ligne", { "ligne" => entry.id, "parts" => [{ "compte" => "700300", "montant" => "100", "pole" => "technique" },
                                                                   { "compte" => "604000", "montant" => "50" }] })
    expect(entry.reload).to be_posted
    expect(entry.cash_allocations.map(&:amount_cents)).to contain_exactly(10_000, 5_000)
    expect(PaperTrail::Version.where(item: entry.cash_allocations.first).last.whodunnit).to start_with("claude:chloe@example.com")

    expect(outil("geste_ligne_tresorerie", { "ligne" => entry.id, "geste" => "annuler_passation" })[:isError]).to be(true)
    confirme("geste_ligne_tresorerie", { "ligne" => entry.id, "geste" => "annuler_passation", "motif" => "mauvais pôle" })
    expect(entry.reload).not_to be_posted
    confirme("geste_ligne_tresorerie", { "ligne" => entry.id, "geste" => "retirer_affectation",
                                         "affectation" => entry.cash_allocations.first.id })
    expect(entry.reload.cash_allocations.size).to eq(1)
  end

  # Séjour #1572 (Michael, 2026-10-30) : une chambre à 0 €, 70 € imposés,
  # 74 € reçus. 70 € vont au séjour, les 4 € restants au bar.
  it "ventile une partie de la ligne sur un séjour au prix imposé, puis le reste au bar" do
    hebergement = build_general_account(code: "700000", name: "Hébergement", klass: 7, nature: "revenue")
    RevenueMapping.create!(category: "lodging", general_account: hebergement)
    client = Customer.create!(first_name: "Anne-France", last_name: "Degeye", email: "af@example.org")
    stay = Stay.create!(customer: client, arrival_date: jour, departure_date: jour + 1, price_override_cents: 7_000)
    chambre = Booking.create!(firstname: "Anne-France", adults: 2, from_date: jour, to_date: jour + 1)
    chambre.update_column(:price_cents, 0)
    StayItem.create!(stay: stay, bookable: chambre)
    allow(Stays::DraftReconstructor).to receive(:priced).and_return(:draft)
    allow(PricingModel).to receive(:quote).and_return(
      instance_double(PricingModel::Quote, lodging_only_cents: 0, extra_lodging_cents: 0, spaces_cents: 0, meals_cents: 0, camping_cents: 0,
                                           van_cents: 0, terrace_cents: 0, hamac_cents: 0, experiences_cents: 0)
    )
    entry = ligne(7_400, label: "Bar cafe et nuit 2 personnes")

    confirme("rapprocher_ligne", { "ligne" => entry.id, "avec" => "sejour", "sejour" => stay.id, "montant" => "70" })
    expect(entry.reload.cash_allocations.map { |a| [a.general_account, a.amount_cents, a.document] })
      .to eq([[hebergement, 7_000, stay]])
    expect(entry.remaining_cents).to eq(400)
    expect(entry).not_to be_posted

    confirme("affecter_ligne", { "ligne" => entry.id, "parts" => [{ "compte" => "700300", "montant" => "4" }] })
    expect(entry.reload).to be_posted
  end

  it "refuse des parts qui dépassent la ligne" do
    entry = ligne(5_000)
    resultat = outil("affecter_ligne", { "ligne" => entry.id, "parts" => [{ "compte" => "700300", "montant" => "40" },
                                                                         { "compte" => "604000", "montant" => "20" }] })
    expect(resultat[:isError]).to be(true)
    expect(texte(resultat)).to include("il ne reste que 50,00 €")
  end

  it "montre la suggestion d'une règle dans la fiche, puis l'accepte" do
    AllocationRule.create!(label: "Énergie", general_account: energie, legal_entity: entity, team: technique,
                           position: 1, counterparty_name_contains: "ENGIE")
    entry = ligne(-12_000, label: "Facture énergie", counterparty_name: "ENGIE")

    fiche = texte(outil("fiche_ligne_tresorerie", { "ligne" => entry.id }))
    expect(fiche).to include("Suggestion #", "612000 Énergie", "accepter_suggestion")

    confirme("geste_ligne_tresorerie", { "ligne" => entry.id, "geste" => "accepter_suggestion" })
    expect(entry.reload).to be_posted
    expect(entry.cash_allocations.sole).to have_attributes(general_account_id: energie.id, team_id: technique.id)
  end

  it "crée une règle, dit combien de lignes la reçoivent, puis accepte son lot" do
    premiere = ligne(400, label: "Bar", communication: "Bar 001Dupont")
    seconde = ligne(700, label: "Bar", communication: "BAR soirée")
    ligne(-5_000, label: "Bar", communication: "Bar — fournisseur")
    jev = AllocationSuggestion.create!(cash_entry: seconde, general_account: fournitures, legal_entity: entity,
                                       amount_cents: 700, confidence: 85, source: "jev", rationale: "Jev : au hasard")
    arguments = { "libelle" => "Bar", "compte" => "700300", "communication_contient" => "bar", "sens" => "entree",
                  "compte_tresorerie" => "Belfius", "motif" => "file 2026" }

    apercu = texte(outil("enregistrer_regle_affectation", arguments))
    expect(apercu).to include("APERÇU", "2 ligne(s)", "11,00 €", "1 proposition(s) de Jev", "Ligne ##{premiere.id}")
    expect(AllocationRule.count).to eq(0)
    expect(jev.reload.deleted_at).to be_nil

    confirme("enregistrer_regle_affectation", arguments)
    regle = AllocationRule.sole
    expect(regle).to have_attributes(direction: "incoming", communication_contains: "bar", legal_entity_id: entity.id,
                                     cash_account_id: compte_bancaire.id)
    expect(AllocationSuggestion.pending.where(allocation_rule: regle).pluck(:cash_entry_id)).to contain_exactly(premiere.id, seconde.id)
    expect(texte(outil("regles_affectation", {}))).to include("Règle ##{regle.id} « Bar »", "2 suggestion(s) en attente")

    lot = { "regle" => regle.id, "sauf" => ["##{seconde.id}"], "motif" => "bar 2026" }
    expect(texte(outil("accepter_suggestions", lot))).to include("Accepter 1 suggestion(s)", "700300 Bar et cellier : 1",
                                                                 "Laissées hors du lot : 1 ligne(s).")
    confirme("accepter_suggestions", lot)
    expect(premiere.reload).to be_posted
    expect(seconde.reload).not_to be_posted
    expect(regle.reload.accepted_count).to eq(1)
  end

  it "accepte un lot de Jev borné à un compte, jamais toutes sources confondues" do
    sure = ligne(900, label: "Tisanes")
    douteuse = ligne(300, label: "Tisanes")
    [[sure, 97], [douteuse, 82]].each do |entry, confiance|
      AllocationSuggestion.create!(cash_entry: entry, general_account: bar, legal_entity: entity, amount_cents: entry.amount_cents,
                                   confidence: confiance, source: "jev", rationale: "Jev : lignes semblables")
    end

    expect(texte(outil("regles_affectation", {}))).to include("700300 Bar et cellier : 2 (1 à 95 %+", "Jev")
    expect(outil("accepter_suggestions", {})[:isError]).to be(true)

    confirme("accepter_suggestions", { "jev_compte" => "700300" })
    expect(sure.reload).to be_posted
    expect(douteuse.reload).not_to be_posted
  end

  it "encode une facture d'achat, l'envoie au paiement et la paie depuis la banque" do
    antargaz = ThirdParty.create!(name: "Antargaz", kind: "supplier")
    confirme("enregistrer_facture_achat", { "fournisseur" => "antargaz", "numero" => "F-1", "total" => "120",
                                            "lignes" => [{ "compte" => "612000", "montant" => "120", "pole" => "Technique" }] })
    facture = PurchaseInvoice.last
    expect(facture).to have_attributes(third_party: antargaz, legal_entity: entity, total_cents: 12_000, status: "to_process")

    confirme("geste_facture_achat", { "facture" => facture.id, "geste" => "soumettre" })
    expect(facture.reload).to be_to_pay

    entry = ligne(-12_000, label: "Virement Antargaz")
    expect(texte(outil("fiche_ligne_tresorerie", { "ligne" => entry.id }))).to include("avec: facture_achat, facture: #{facture.id}")
    confirme("rapprocher_ligne", { "ligne" => entry.id, "avec" => "facture_achat", "facture" => facture.id })
    expect(facture.reload).to be_paid
    expect(entry.reload).to be_posted
  end

  # Michael, 2026-11-05 : VOO #26 doublon de #11, et #10 payée par une
  # domiciliation que la règle « Orange Belgium » avait mise au 440000 seule.
  it "défait un doublon « à payer » et relie la facture à une sortie passée au 440000 sans elle" do
    voo = ThirdParty.create!(name: "Voo", kind: "supplier")
    factures = Array.new(2) do |i|
      f = PurchaseInvoice.create!(legal_entity: entity, third_party: voo, number: (i.zero? ? "411281108745" : nil),
                                  issued_on: jour, total_cents: 1_815, payment_reference: "+++453/7084/34944+++")
      f.purchase_invoice_lines.create!(general_account: energie, amount_cents: 1_815)
      PurchaseInvoices::Advance.new(purchase_invoice: f).submit!
    end
    originale, doublon = factures

    expect(texte(outil("factures_achat", { "facture" => doublon.id }))).to include("Doublon probable de : ##{originale.id}")
    expect(outil("geste_facture_achat", { "facture" => doublon.id, "geste" => "defaire_passation" })[:isError]).to be(true)
    confirme("geste_facture_achat", { "facture" => doublon.id, "geste" => "defaire_passation",
                                      "motif" => "Doublon de la facture ##{originale.id}" })
    expect(doublon.reload).to have_attributes(status: "disputed", posted_at: nil)

    entry = ligne(-1_815, label: "ORANGE BELGIUM", communication: "101 453708434944")
    entry.cash_allocations.create!(general_account: fournisseurs, amount_cents: -1_815, legal_entity: entity)
    Accounting::PostCashEntry.new(cash_entry: entry.reload).run!

    expect(texte(outil("factures_achat", { "facture" => originale.id }))).to include("Déjà payée ?", "ligne ##{entry.id}")
    expect(outil("rapprocher_ligne", { "ligne" => entry.id, "avec" => "facture_achat", "facture" => originale.id })[:content].first[:text])
      .to include("relier_paiement")
    confirme("geste_facture_achat", { "facture" => originale.id, "geste" => "relier_paiement", "ligne" => entry.id })
    expect(originale.reload).to be_paid
    expect(entry.reload).to be_posted
  end

  it "envoie en validation au pôle et refuse de valider à qui n'en est pas" do
    seb = Human.create!(name: "Seb", email: "seb@example.com")
    technique.team_memberships.create!(human: seb)
    fournisseur = ThirdParty.create!(name: "Brico", kind: "supplier")
    facture = PurchaseInvoice.create!(legal_entity: entity, third_party: fournisseur, issued_on: jour, total_cents: 3_000,
                                      requires_validation: true, validation_team: technique)
    facture.purchase_invoice_lines.create!(general_account: fournitures, amount_cents: 3_000)

    expect(texte(outil("geste_facture_achat", { "facture" => facture.id, "geste" => "soumettre" })))
      .to include("récapitulatif", "seb@example.com")
    # Plus d'email à l'envoi : le pôle la reçoit dans le récapitulatif du lundi.
    expect do
      confirme("geste_facture_achat", { "facture" => facture.id, "geste" => "soumettre" })
    end.not_to(change { ActionMailer::Base.deliveries.size })
    expect(facture.reload).to be_to_validate

    expect(outil("geste_facture_achat", { "facture" => facture.id, "geste" => "valider" })[:isError]).to be(true)
    confirme("geste_facture_achat", { "facture" => facture.id, "geste" => "rouvrir" })
    confirme("geste_facture_achat", { "facture" => facture.id, "geste" => "contester", "motif" => "pas notre commande" })
    expect(facture.reload).to have_attributes(status: "disputed", dispute_reason: "pas notre commande")
  end

  it "passe une facture payée en magasin sur la note de frais du membre, sans la comptabiliser" do
    fournisseur = ThirdParty.create!(name: "AliFar", kind: "supplier")
    facture = PurchaseInvoice.create!(legal_entity: entity, third_party: fournisseur, issued_on: jour, total_cents: 2_400)
    facture.purchase_invoice_lines.create!(general_account: fournitures, team: technique, amount_cents: 2_400)

    sans_membre = outil("geste_facture_achat", { "facture" => facture.id, "geste" => "payee_par_membre" })
    expect(sans_membre[:isError]).to be(true)

    apercu = texte(outil("geste_facture_achat", { "facture" => facture.id, "geste" => "payee_par_membre", "membre" => "moi" }))
    expect(apercu).to include("NOUVELLE note de frais de Chloé")
    confirme("geste_facture_achat", { "facture" => facture.id, "geste" => "payee_par_membre", "membre" => "moi" })

    expect(facture.reload).to be_member_paid
    note = ExpenseReport.last
    expect(note).to have_attributes(human: chloe, total_cents: 2_400)
    expect(note.expense_lines.sole).to have_attributes(purchase_invoice_id: facture.id, general_account_id: fournitures.id)
    expect(texte(outil("factures_achat", { "facture" => facture.id }))).to include("Remboursée par", "Chloé")
    expect(outil("geste_facture_achat", { "facture" => facture.id, "geste" => "soumettre" })[:isError]).to be(true)

    confirme("geste_facture_achat", { "facture" => facture.id, "geste" => "rouvrir" })
    expect(facture.reload).to be_to_process
  end

  it "encode une note de frais, la traite et la rembourse en caisse" do
    confirme("enregistrer_note_de_frais", { "membre" => "moi", "lignes" => [
                                              { "date" => jour.iso8601, "libelle" => "Visserie", "montant" => "87,40" }
                                            ] })
    note = ExpenseReport.last
    expect(note).to have_attributes(human: chloe, status: "recorded", total_cents: 8_740)
    ligne = note.expense_lines.sole
    expect(ligne).to have_attributes(general_account_id: nil, receipt_on_paper: true)

    # Le compte s'attribue au traitement, pas à la saisie (Michael, 2026-10-18).
    refus = outil("geste_note_de_frais", { "note" => note.id, "geste" => "traiter" })
    expect(texte(refus)).to include("Attribue un compte de charge", "Visserie")

    confirme("geste_note_de_frais", { "note" => note.id, "geste" => "traiter",
                                      "comptes" => [{ "ligne" => ligne.id, "compte" => "604000", "pole" => "technique" }] })
    expect(note.reload).to be_processing
    expect(ligne.reload).to have_attributes(general_account: GeneralAccount.find_by(code: "604000"), team: technique)
    expect(texte(outil("a_payer", {}))).to include(note.payable_label, "87,40 €")

    expect do
      confirme("geste_note_de_frais", { "note" => note.reference, "geste" => "payer_en_especes" })
    end.to change { ActionMailer::Base.deliveries.size }.by_at_least(1)
    expect(note.reload).to be_paid
    expect(texte(outil("feuille_de_caisse", {}))).to include(note.reload.reference, "-87,40 €")
  end

  it "saisit une ligne de caisse par son motif, puis la retire" do
    CashMotif.create!(label: "Bar", direction: "in", general_account: bar, legal_entity: entity, position: 1)
    confirme("ligne_caisse", { "geste" => "ajouter", "motif_caisse" => "bar", "libelle" => "Recette du soir", "montant" => "42" })
    entry = caisse.cash_entries.last
    expect(entry).to have_attributes(amount_cents: 4_200, status: "allocated")
    expect(entry).to be_posted

    expect(outil("ligne_caisse", { "geste" => "retirer", "ligne" => entry.id })[:isError]).to be(true)
    confirme("ligne_caisse", { "geste" => "retirer", "ligne" => entry.id, "motif" => "saisie en double" })
    expect(entry.reload).to have_attributes(status: "excluded", excluded_reason: "saisie en double")
  end

  it "encaisse le règlement d'un habitant depuis une ligne entrante" do
    compte = MemberAccount.for_human!(Human.create!(name: "Bénédicte Lambert"))
    compte.account_entries.create!(entry_date: jour, kind: "recurring", flow: "charges", label: "Frais mensuels", amount_cents: 7_500)
    entry = ligne(7_500, label: "Virement Béné", communication: "Charges")

    expect(texte(outil("fiche_ligne_tresorerie", { "ligne" => entry.id }))).to include("avec: reglement_membre, compte: ##{compte.id}")
    confirme("rapprocher_ligne", { "ligne" => entry.id, "avec" => "reglement_membre", "compte" => "##{compte.id}" })
    expect(compte.reload.balance_cents).to eq(0)
    expect(entry.reload).to be_posted
  end

  it "relie un virement dont le règlement est déjà au grand livre, sans le compter deux fois" do
    compte = MemberAccount.for_human!(Human.create!(name: "Gaëlle de Fays"))
    compte.account_entries.create!(entry_date: jour, kind: "recurring", flow: "bar", label: "Bar de mars", amount_cents: 4_200)
    compte.account_entries.create!(entry_date: jour, kind: "settlement", flow: "bar", label: "Règlement bar (reprise)", amount_cents: -4_200)
    entry = ligne(4_200, label: "Virement Gaëlle")

    apercu = texte(outil("rapprocher_ligne", { "ligne" => entry.id, "avec" => "reglement_deja_encode", "compte" => "##{compte.id}" }))
    expect(apercu).to include("Règlement bar (reprise)")
    expect { confirme("rapprocher_ligne", { "ligne" => entry.id, "avec" => "reglement_deja_encode", "compte" => "##{compte.id}" }) }
      .not_to(change { compte.account_entries.count })

    expect(compte.reload.balance_cents).to eq(0)
    expect(entry.reload).to be_posted
    expect(entry.cash_allocations.sole).to have_attributes(general_account: clients, document: compte, amount_cents: 4_200)
  end

  it "prévient quand aucun règlement de ce montant n'est au grand livre" do
    compte = MemberAccount.for_human!(Human.create!(name: "Manon Lefebvre"))
    entry = ligne(1_000, label: "Virement Manon")

    apercu = texte(outil("rapprocher_ligne", { "ligne" => entry.id, "avec" => "reglement_deja_encode", "compte" => "##{compte.id}" }))
    expect(apercu).to include("aucun règlement de 10,00 €")
  end

  it "génère les charges du mois, émet le décompte et l'envoie" do
    menage = Household.create!(name: "Chevêche", kind: "resident", moved_in_on: Date.new(2023, 1, 1))
    compte = MemberAccount.create!(kind: "household", household: menage, name: "Chevêche", contact_email: "cheveche@example.com")
    RecurringCharge.create!(member_account: compte, label: "Forfait dôme", basis: "flat", amount_cents: 5_000,
                            flow: "dome", starts_on: Date.new(2023, 1, 1))
    mois = jour.prev_month.strftime("%Y-%m") # un décompte s'émet une fois le mois terminé

    expect(texte(outil("generer_charges_recurrentes", { "mois" => mois }))).to include("1 écriture(s) à créer", "Forfait dôme")
    confirme("generer_charges_recurrentes", { "mois" => mois })
    expect(compte.reload.balance_cents).to eq(5_000)

    expect(texte(outil("decomptes", { "mois" => mois }))).to include("Chevêche · solde 50,00 €")
    confirme("decompte", { "geste" => "emettre", "mois" => mois, "comptes" => ["##{compte.id}"] })
    statement = AccountStatement.last
    expect(statement).to have_attributes(member_account: compte, closing_balance_cents: 5_000, status: "issued")

    expect(texte(outil("decompte", { "geste" => "envoyer", "decomptes" => [statement.id] }))).to include("cheveche@example.com")
    expect do
      confirme("decompte", { "geste" => "envoyer", "decomptes" => [statement.id] })
    end.to change { ActionMailer::Base.deliveries.size }.by(1)
    expect(statement.reload.status).to eq("sent")
  end

  it "régénère un décompte émis trop tôt, puis refuse une fois envoyé" do
    menage = Household.create!(name: "Chevêche", kind: "resident", moved_in_on: Date.new(2023, 1, 1))
    compte = MemberAccount.create!(kind: "household", household: menage, name: "Chevêche", contact_email: "cheveche@example.com")
    mois = jour.prev_month.beginning_of_month
    compte.account_entries.create!(entry_date: mois + 7, amount_cents: 10_000, label: "Batch cooking")
    statement = Finance::IssueStatement.new(member_account: compte, month: mois).run!
    compte.account_entries.create!(entry_date: mois.end_of_month, amount_cents: 2_500, flow: "bar", label: "Bar")

    expect(texte(outil("decomptes", { "mois" => mois.strftime("%Y-%m") }))).to include("GRAND LIVRE 125,00 €", "à régénérer")
    apercu = texte(outil("decompte", { "geste" => "regenerer", "decomptes" => [statement.id] }))
    expect(apercu).to include("nouveau solde 125,00 €")
    expect(statement.reload.deleted_at).to be_nil

    confirme("decompte", { "geste" => "regenerer", "decomptes" => [statement.id] })
    nouveau = AccountStatement.for_month(mois).sole
    expect(nouveau.closing_balance_cents).to eq(12_500)
    expect(nouveau.id).not_to eq(statement.id)

    nouveau.update!(status: "sent", sent_at: Time.current)
    expect(texte(outil("decompte", { "geste" => "annuler", "decomptes" => [nouveau.id] }))).to include("REFUSÉ", "déjà été envoyé")
  end

  it "enregistre une session de batch cooking et la supprime" do
    { "meal.batchcooking.per_person" => 500, "meal.batchcooking.cook_volunteering" => 350 }.each do |cle, cents|
      Rate.find_or_create_by!(key: cle) { |r| r.amount_cents = cents }.rate_versions.create!(amount_cents: cents, active_from: RateVersion::ORIGIN)
    end
    Pricing::Rates.reset!
    menage = Household.create!(name: "Merle", kind: "resident")
    compte = MemberAccount.create!(kind: "household", household: menage, name: "Merle")
    steph = Human.create!(name: "Stéphanie")

    confirme("enregistrer_batch_cooking", { "date" => jour.iso8601, "repas" => 2, "servis" => { "##{compte.id}" => 3 },
                                            "cuisiniers" => { "Stéphanie" => nil } })
    session = BatchCookingSession.last
    expect(compte.reload.balance_cents).to eq(3 * 2 * 500)
    expect(MemberAccount.for_human!(steph).balance_cents).to eq(-3 * 350)
    expect(texte(outil("batch_cooking", {}))).to include("Session ##{session.id}", "Merle × 3")

    confirme("enregistrer_batch_cooking", { "session" => session.id, "supprimer" => true, "motif" => "saisie de test" })
    expect(compte.reload.balance_cents).to eq(0)
  end

  it "refuse d'arrêter un mois qui a encore des points bloquants" do
    resultat = outil("arreter_mois", { "mois" => jour.prev_month.strftime("%Y-%m") })
    expect(resultat[:isError]).to be(true)
    expect(texte(resultat)).to include("point(s) à traiter")
    expect(texte(outil("arrete_du_mois", {}))).to include("✗")
  end

  it "reste fermé à un porteur d'activité" do
    porteur = User.create!(email: "porteur@example.com", password: "secret123456", restricted_to_experiences: true)
    expect(outil("tresorerie", {}, serveur: described_class.new(user: porteur))[:isError]).to be(true)
  end

  it "lit la trésorerie et le référentiel" do
    ligne(20_000)
    expect(texte(outil("tresorerie", {}))).to include("Belfius", "À affecter : 1 ligne(s)")
    expect(texte(outil("referentiel_comptable", { "quoi" => "comptes", "classe" => 6 }))).to include("612000 Énergie")
  end
end
