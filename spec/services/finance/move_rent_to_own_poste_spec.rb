require "rails_helper"

# Michael, 2026-12-06 : le loyer de Béné doit pouvoir s'affecter à un poste
# « Loyer », pas à « Charges » où il était rangé.
RSpec.describe Finance::MoveRentToOwnPoste do
  let(:household) { Household.create!(name: "Glycine", kind: "resident") }
  let(:account) { MemberAccount.create!(kind: "household", household: household, name: "Béné") }

  def due(date, label, cents)
    account.account_entries.create!(entry_date: date, kind: "recurring", flow: "charges", label: label,
                                    amount_cents: cents)
  end

  def paid(date, cents, reference:, notes: nil, ventilation: nil)
    Finance::RecordSettlement.new(member_account: account, amount_cents: cents, received_on: date,
                                  reference: reference, notes: notes, flow: "charges",
                                  ventilation: ventilation).run!
  end

  let!(:rule) do
    RecurringCharge.create!(label: "Loyer de la Glycine", member_account: account, amount_cents: 35_000,
                            flow: "charges", starts_on: Date.new(2026, 10, 1))
  end

  let!(:old_rent) { due(Date.new(2025, 12, 31), "Loyer", 35_000) }
  let!(:old_lump) { paid(Date.new(2025, 12, 31), 35_000, reference: "reprise-charges:2025-12") }
  let!(:fees) { due(Date.new(2026, 9, 30), "Charges habitants", 7_500) }
  let!(:rent) { due(Date.new(2026, 9, 30), "Loyer", 35_000) }
  let!(:rent_paid) { paid(Date.new(2026, 9, 3), 35_000, reference: "triodos-2026:SRC-0005:2026-09-03:20", notes: "Loyer — virement Triodos") }
  let!(:fees_paid) { paid(Date.new(2026, 9, 3), 7_500, reference: "Frais mensuels 001MLLE") }
  let!(:locked_rent) do
    due(Date.new(2026, 10, 31), "Loyer de la Glycine", 35_000).tap { |entry| entry.update_columns(locked_at: Time.current) }
  end

  def poste(flow) = MemberAccounts::Outstanding.new(account.reload).poste(flow)

  it "ne touche à rien en dry-run" do
    report = described_class.new.run!

    expect(report.rules).to eq([rule])
    expect(report.moved).to contain_exactly(rent, rent_paid.account_entries.sole)
    expect(report.reclassed).to eq([locked_rent])
    expect(AccountEntry.where(flow: "rent")).to be_empty
    expect(rule.reload.flow).to eq("charges")
  end

  it "range le loyer de 2026 dans le poste Loyer, sans changer le solde" do
    balance = account.balance_cents

    described_class.new(dry_run: false).run!

    expect(rule.reload.flow).to eq("rent")
    expect(rent.reload.flow).to eq("rent")
    expect(rent_paid.account_entries.sole.reload.flow).to eq("rent")
    # Les frais et les mois d'avant 2026 (règlement groupé) restent en Charges.
    expect(fees.reload.flow).to eq("charges")
    expect(fees_paid.account_entries.sole.reload.flow).to eq("charges")
    expect(old_rent.reload.flow).to eq("charges")
    expect(account.reload.balance_cents).to eq(balance)

    # Le loyer d'octobre, verrouillé par un décompte, reste intact et se
    # reclasse par une paire d'écritures.
    expect(locked_rent.reload.flow).to eq("charges")
    pair = account.account_entries.where(source: "poste-loyer")
    expect(pair.pluck(:flow, :amount_cents)).to contain_exactly(["charges", -35_000], ["rent", 35_000])

    expect(poste("rent").amount_cents).to eq(35_000)
    expect(poste("charges")).to be_nil
  end

  it "se rejoue sans rien écrire de plus" do
    described_class.new(dry_run: false).run!

    expect { described_class.new(dry_run: false).run! }.not_to(change { AccountEntry.count })
  end

  it "laisse en Charges un règlement ventilé sur plusieurs postes" do
    mixed = paid(Date.new(2026, 11, 3), 38_000, reference: "Loyer et pension",
                                                ventilation: { "charges" => 35_000, "pet" => 3_000 })
    report = described_class.new.run!

    charges_part = mixed.account_entries.find_by(flow: "charges")
    expect(report.moved).not_to include(charges_part)
    expect(report.skipped.map(&:first)).to include(charges_part)
  end
end
