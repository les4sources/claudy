namespace :activity_emails do
  # L'invitation J-30 à réserver ses activités (`activity_emails:send`) a été
  # retirée le 2026-12-16 : Michael ne veut plus qu'elle parte, l'équipe
  # procède autrement avec les clients. Ne pas la rebrancher.

  desc "Relance le solde exigible ~14 jours avant l'arrivée (sans blocage, idempotent)"
  task balance_reminder: :environment do
    # Fenêtre J-14 avec une marge de rattrapage : un cron qui saute un jour
    # récupère quand même le séjour. L'idempotence (colonne
    # `balance_reminder_sent_at`) empêche tout second envoi, la fenêtre large
    # est donc sans risque de doublon.
    window_start = Date.current + 12
    window_end   = Date.current + 14

    # CONFIRMÉS SEULEMENT (Michael 2026-12-16, séjour #651) : l'email dit « il
    # reste un solde » et « votre réservation reste bien confirmée ». Une
    # demande en attente n'a rien d'exigible (la page client ne montre aucun
    # bouton de paiement) ; un séjour pré-confirmé attend son acompte, déjà
    # réclamé par l'email de pré-confirmation, et n'est pas encore confirmé.
    stays = Stay.where(balance_reminder_sent_at: nil)
                .where(arrival_date: window_start..window_end)
                .where(status: "confirmed")
                .includes(:customer)

    # `balance_due_cents` est CALCULÉ en Ruby (barème activités) : on filtre en
    # mémoire, jamais en SQL. Ne relance QUE les séjours dont l'EXIGIBLE reste
    # impayé (activités `pending` non facturables déjà exclues, cf. Phase 3).
    eligible = stays.select(&:payable_now?)

    puts "#{eligible.size} séjour(s) avec solde exigible sur #{stays.count} dans la fenêtre J-14."

    eligible.each do |stay|
      if stay.customer.email.blank? || stay.customer.email == Customer::CATCH_ALL_EMAIL
        # Pas d'horodatage : rien n'a été envoyé, on reste éligible au prochain
        # passage (au cas où l'email du client serait corrigé entre-temps).
        puts "  ↳ #{stay.id} : email client absent/catch-all → skip"
        next
      end

      # AUCUN blocage : on relance vers la page de paiement existante, sans
      # toucher aux réservations (aucune annulation).
      StayBalanceReminderMailer.reminder(stay).deliver_later
      stay.update_column(:balance_reminder_sent_at, Time.current)
      puts "  ↳ #{stay.id} (#{stay.customer.email}) : relance solde envoyée ✓ (reste #{stay.balance_due_cents} c.)"
    end
  end
end
