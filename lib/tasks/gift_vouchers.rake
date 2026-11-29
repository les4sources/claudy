namespace :gift_vouchers do
  # Cron Hatchbox, chaque matin à 8 h (Michael, 2026-11-29) :
  #   bundle exec rake gift_vouchers:send_scheduled
  # Rejouable : `recipient_email_sent_at` verrouille tout second envoi, et un
  # jour sauté est rattrapé le lendemain (`send_on <= aujourd'hui`).
  desc "Envoie aux personnes les bons cadeaux programmés pour aujourd'hui"
  task send_scheduled: :environment do
    due = GiftVoucher.due_for_recipient.to_a
    puts "#{due.size} bon(s) cadeau à envoyer aujourd'hui."

    due.each do |voucher|
      sent = GiftVouchers::DeliverToRecipient.new(voucher: voucher).run
      puts "  ↳ #{voucher.code} → #{voucher.recipient_email} : #{sent ? 'envoyé ✓' : 'ignoré (bon plus valable)'}"
    end
  end
end
