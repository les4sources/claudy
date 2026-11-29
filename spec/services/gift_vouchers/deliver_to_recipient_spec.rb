require "rails_helper"
require "rake"

# Envoi direct du bon à la personne, à la date choisie par l'acheteur
# (Michael, 2026-11-29 : « le 24 décembre, par exemple »).
RSpec.describe GiftVouchers::DeliverToRecipient, queue_adapter: :test do
  include ActiveSupport::Testing::TimeHelpers

  def bon(**attributes)
    GiftVoucher.create!({ amount_cents: 100_00, buyer_name: "Camille Martin", buyer_email: "camille@example.com",
                          recipient_name: "Léa", recipient_email: "Lea@Example.com " }.merge(attributes))
  end

  it "envoie le bon à la personne et prévient l'acheteur, une seule fois" do
    voucher = bon
    voucher.mark_paid!

    expect { described_class.new(voucher: voucher).run }
      .to have_enqueued_mail(GiftVoucherMailer, :offered).and have_enqueued_mail(GiftVoucherMailer, :delivered)
    expect(voucher.reload.recipient_email_sent_at).to be_present
    expect(described_class.new(voucher: voucher).run).to be(false)
  end

  it "n'envoie pas un bon pas encore payé ni un bon annulé" do
    expect(described_class.new(voucher: bon).run).to be(false)

    annule = bon
    annule.mark_paid!
    annule.soft_delete!
    expect(described_class.new(voucher: GiftVoucher.unscoped.find(annule.id)).run).to be(false)
  end

  it "part dès le paiement quand la date est aujourd'hui" do
    voucher = bon(send_on: Date.current)

    expect { GiftVouchers::MarkPaid.new(voucher: voucher).run }
      .to have_enqueued_mail(GiftVoucherMailer, :purchased)
      .and have_enqueued_mail(GiftVoucherMailer, :offered)
    expect(voucher.reload.recipient_email_sent_at).to be_present
  end

  it "attend la date choisie, puis la tâche du matin l'envoie" do
    voucher = travel_to(Date.new(2026, 12, 3)) do
      bon(send_on: Date.new(2026, 12, 24)).tap { |v| GiftVouchers::MarkPaid.new(voucher: v).run }
    end
    expect(voucher.reload.recipient_email_sent_at).to be_nil
    expect(GiftVoucher.due_for_recipient(Date.new(2026, 12, 23))).to be_empty

    Rails.application.load_tasks unless Rake::Task.task_defined?("gift_vouchers:send_scheduled")
    task = Rake::Task["gift_vouchers:send_scheduled"]

    travel_to(Date.new(2026, 12, 24)) do
      expect(GiftVoucher.due_for_recipient).to eq([voucher])
      expect { task.reenable; task.invoke }.to output(/1 bon\(s\) cadeau/).to_stdout
      expect(voucher.reload.recipient_email_sent_at).to be_present
      expect(GiftVoucher.due_for_recipient).to be_empty
    end
  end
end
