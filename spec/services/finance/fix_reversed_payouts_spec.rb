require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Un prélèvement de Stripe sur la banque, noté comme un versement : la ligne
# Stripe et la ligne de banque sortaient toutes les deux.
RSpec.describe Finance::FixReversedPayouts do
  include FinanceBuilders

  let(:entity) { build_legal_entity }
  let!(:fiscal_year) { build_fiscal_year(entity, year: 2026) }
  let!(:transfer) { build_general_account(code: "580000", name: "Virements internes", klass: 5, nature: "asset") }
  let!(:revenue) { build_general_account(code: "700029", name: "Stripe", klass: 7, nature: "revenue") }
  let!(:bank) { build_cash_account(entity, build_general_account(code: "550000", name: "Banque")) }
  let!(:stripe) do
    CashAccount.create!(name: "Stripe", kind: "stripe", legal_entity: entity, stripe_account_key: "claudy", stripe_mode: "ledger",
                        general_account: build_general_account(code: "551000", name: "Stripe"))
  end
  let!(:payout) do
    StripePayout.create!(account_key: "claudy", cash_account: stripe, stripe_id: "po_1", amount_cents: -2_735,
                         arrival_date: Date.new(2026, 6, 26))
  end
  let!(:stripe_line) { stripe_entry(2_735, "txn_1", payout) }
  let!(:bank_line) { posted(bank, -2_735, "STRIPE", revenue, Date.new(2026, 6, 23)) }

  def posted(account, cents, label, general, date, **attributes)
    entry = build_cash_entry(account, amount_cents: cents, entry_date: date, label: label)
    entry.update!(attributes.slice(:source)) if attributes[:source]
    entry.cash_allocations.create!(general_account: general, legal_entity: entity, amount_cents: cents, document: attributes[:document])
    Accounting::PostCashEntry.new(cash_entry: entry.reload).run!
    entry.reload
  end

  # La ligne comme l'ancien code l'écrivait : toujours en sortie.
  def stripe_entry(net, id, document)
    transaction = StripeBalanceTransaction.create!(
      cash_account: stripe, account_key: "claudy", stripe_payout: document, stripe_id: id, kind: "payout",
      gross_cents: net, fee_cents: 0, net_cents: net, occurred_at: Time.zone.local(2026, 6, 22, 12)
    )
    posted(stripe, -net.abs, "Versement Stripe #{id}", transfer, Date.new(2026, 6, 22), source: transaction, document: document)
  end

  def balance(account)
    lines = JournalLine.where(general_account: account)
    lines.sum(:debit_cents) - lines.sum(:credit_cents)
  end

  it "annonce sans rien écrire par défaut" do
    rows = nil
    expect { rows = described_class.new.run! }.not_to change(JournalEntry, :count)

    expect(rows.sole.bank_entry).to eq(bank_line)
    expect(rows.sole.message).to include("à redresser", "700029 → 580000")
    expect(stripe_line.reload.amount_cents).to eq(-2_735)
  end

  it "retourne la ligne Stripe et range la banque en virement interne : le 580000 se referme" do
    expect(balance(transfer)).to eq(2_735)

    described_class.new(apply: true).run!

    expect(stripe_line.reload).to have_attributes(amount_cents: 2_735, status: "allocated", label: "Prélèvement Stripe po_1")
    expect(stripe_line).to be_posted
    expect(bank_line.reload).to be_posted
    expect(bank_line.cash_allocations.sole).to have_attributes(general_account: transfer, document: payout)
    expect(balance(transfer)).to eq(0)
    expect(balance(revenue)).to eq(0)
    expect(balance(stripe.general_account)).to eq(2_735)
  end

  it "ne refait rien à la relance" do
    described_class.new(apply: true).run!

    expect { expect(described_class.new(apply: true).run!).to be_empty }.not_to change(JournalEntry, :count)
  end

  it "laisse un vrai versement tranquille" do
    normal = stripe_entry(-46_878, "txn_2", nil)

    expect(described_class.new.run!.map(&:entry)).not_to include(normal)
  end

  it "ne choisit pas entre deux lignes de banque" do
    posted(bank, -2_735, "STRIPE", revenue, Date.new(2026, 6, 24))
    row = described_class.new(apply: true).run!.sole

    expect(row.bank_entry).to be_nil
    expect(row.message).to include("2 lignes de banque possibles")
    expect(stripe_line.reload.amount_cents).to eq(2_735)
    expect(bank_line.reload.cash_allocations.sole.general_account).to eq(revenue)
  end

  it "ne touche pas un mois arrêté" do
    MonthClosing.create!(period_month: Date.new(2026, 6, 1), closed_at: Time.current)

    expect(described_class.new(apply: true).run!.sole.message).to include("le mois est arrêté")
    expect(stripe_line.reload.amount_cents).to eq(-2_735)
  end
end
