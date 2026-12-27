require "rails_helper"
require Rails.root.join("spec/support/finance_builders")
require Rails.root.join("spec/support/queue_helpers")

# Epic #288, phase 4 — chercher et filtrer dans la file « À affecter ». On ne
# classe pas dix mille lignes dans l'ordre d'arrivée : on les classe par lots
# qui se ressemblent.
RSpec.describe "Comptabilité — À affecter, recherche et filtres", type: :request do
  include Devise::Test::IntegrationHelpers
  include FinanceBuilders
  include QueueHelpers

  let(:user) { User.create!(email: "compta@les4sources.be", password: "password123") }
  let(:entity) { build_legal_entity }
  let!(:fiscal_year) { build_fiscal_year(entity) }
  let!(:revenue) { build_general_account(code: "700000", name: "Hébergement", klass: 7, nature: "revenue") }
  let!(:bank) { build_cash_account(entity, build_general_account(code: "550000", name: "Banque")) }
  let!(:bar) do
    build_cash_entry(bank, amount_cents: 2_450, label: "Ligne bar").tap do |e|
      e.update!(communication: "Bar Épicerie juin", counterparty_name: "Hélène Dupont")
    end
  end
  let!(:loyer) do
    build_cash_entry(bank, amount_cents: -80_000, label: "Ligne loyer").tap do |e|
      e.update!(communication: "Loyer juin", counterparty_name: "Propriétaire SA")
    end
  end

  before { sign_in user }

  it "réduit la liste et le compteur à la recherche, sans casse ni accents" do
    get finance_unallocated_cash_entries_path(q: "EPICERIE")

    expect(titres_de_file).to eq(["Bar Épicerie juin"])
    expect(inertia.props[:counts]).to eq("pending" => 2, "filtered" => 1)
  end

  it "montre chaque filtre actif, retirable seul" do
    get finance_unallocated_cash_entries_path(q: "juin", sens: "out")

    expect(titres_de_file).to eq(["Loyer juin"])
    # Retirer le sens garde la recherche, et inversement.
    expect(inertia.props[:filter]["chips"].to_h { |chip| [chip["label"], chip["removeHref"]] })
      .to eq("« juin »" => finance_unallocated_cash_entries_path(sens: "out"),
             "Sorties" => finance_unallocated_cash_entries_path(q: "juin"))
  end

  it "filtre par période et par montant" do
    loyer.update!(entry_date: Date.new(2026, 5, 2))

    get finance_unallocated_cash_entries_path(from: "2026-06-01", to: "2026-06-30")
    expect(inertia.props[:filter]["chips"].map { |chip| chip["label"] }).to include(/Depuis le 1er juin 2026/, /au 30 juin 2026/)
    expect(titres_de_file).to eq(["Bar Épicerie juin"])

    get finance_unallocated_cash_entries_path(min: "100")
    expect(titres_de_file).to eq(["Loyer juin"])
  end

  it "distingue une vue filtrée vide d'une file vide" do
    get finance_unallocated_cash_entries_path(q: "zzzintrouvable", sens: "in")

    expect(lignes_de_file).to be_empty
    expect(inertia.props[:counts]).to eq("pending" => 2, "filtered" => 0)
  end

  it "garde les filtres dans les liens de pagination" do
    (Finance::UnallocatedQueue::PAR_PAGE + 1).times do |n|
      build_cash_entry(bank, amount_cents: 1_000 + n).update!(communication: "Bar soirée #{n}")
    end

    get finance_unallocated_cash_entries_path(q: "bar")

    expect(inertia.props[:page]).to include("count" => 2, "baseUrl" => "#{finance_unallocated_cash_entries_path}?q=bar&page=")
  end

  it "borne le calcul des suggestions aux lignes affichées, même filtrées" do
    (Finance::UnallocatedQueue::PAR_PAGE + 5).times do |n|
      build_cash_entry(bank, amount_cents: 1_000 + n).update!(communication: "Bar soirée #{n}")
    end

    expect { get finance_unallocated_cash_entries_path(q: "bar") }
      .to change { AllocationSuggestion.count }.by_at_most(Finance::UnallocatedQueue::PAR_PAGE)
  end

  # Affecter depuis une vue filtrée : la ligne sort, et le compteur compte ce
  # qui reste DANS la vue, pas toute la file.
  it "compte ce qui reste dans la vue filtrée après une affectation" do
    post finance_cash_entry_allocations_path(bar),
         params: { from_unallocated: "1",
                   cash_allocation: { general_account_id: revenue.id, legal_entity_id: entity.id, amount: "24,50" } },
         headers: venant_de(finance_unallocated_cash_entries_path(q: "epicerie", page: 1))

    expect(ligne_touchee).to eq("id" => bar.id, "error" => nil, "line" => nil)
    expect(inertia.props[:counts]).to eq("pending" => 1, "filtered" => 0)
  end
end
