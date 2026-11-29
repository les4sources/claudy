module Mcp
  module Tools
    module Sejours
      # Payer un séjour ou un pack de coworking avec un bon cadeau, comme
      # « Payer avec un bon cadeau » sur la fiche (`GiftVouchers::Redeem`).
      class UtiliserBonCadeau < Ecriture
        include Commun

        tool "utiliser_bon_cadeau",
             title: "Payer avec un bon cadeau",
             description: "Prend un montant sur un bon cadeau pour payer un séjour ou un pack de coworking : un paiement " \
                          "« bon cadeau » sur ce qu'il paie, le solde du bon qui baisse, et l'écriture qui fait passer " \
                          "l'argent du bon (489100) aux recettes. Jamais les repas, le bar ni les Pizza Party : le montant " \
                          "est plafonné. Sans montant, le bon paie tout ce qu'il peut. Aucun email. Pour annuler une " \
                          "utilisation : « Annuler l'utilisation » sur la fiche du séjour ou du pack.",
             schema: {
               properties: {
                 code: { type: "string", description: "Code du bon (4S-XXXX-XXXX), rendu par bons_cadeaux." },
                 sejour: SEJOUR,
                 coworking: { type: %w[integer string], description: "Identifiant du pack de coworking (à la place du séjour)." },
                 montant: { type: %w[number string], description: "Montant en euros. Vide : tout ce que le bon peut payer ici." }
               },
               required: %w[code]
             }

        private

        def planifier(arguments)
          bon = GiftVoucher.find_by_typed_code(arguments["code"]) ||
                raise(Error, "Aucun bon cadeau « #{arguments['code']} ». Cherche-le avec bons_cadeaux.")
          stay, pack = cible!(arguments)
          max = GiftVouchers::Redeem.max_cents(voucher: bon, stay: stay, coworking_pack: pack)
          cents = arguments["montant"].blank? ? max : cents!(arguments["montant"], "montant").abs

          apres = simuler { utiliser(bon.id, stay&.id, pack&.id, cents) }
          Plan.new(
            resume: [
              "Bon #{bon.code} (#{bon.status_label.downcase}) : reste #{euros(bon.balance_cents)}",
              stay ? ligne_sejour(stay) : ligne_pack(pack),
              "Payé avec le bon : #{euros(cents)} (au plus #{euros(max)} ici, hors repas, bar et Pizza Party)",
              "Écriture : 489100 au débit, #{apres[:recettes]} au crédit",
              "Après : bon à #{euros(apres[:solde])}#{", reste dû #{euros(apres[:reste_du])}" if apres[:reste_du]}"
            ].join("\n"),
            empreinte: [bon.id, bon.balance_cents, stay&.id, pack&.id, cents, stay ? etat(stay) : pack.updated_at.to_i],
            donnees: { bon_id: bon.id, stay_id: stay&.id, pack_id: pack&.id, cents: cents }
          )
        rescue GiftVouchers::Redeem::Refused, Finance::VentilateStay::MissingMapping => e
          raise Error, e.message
        end

        def appliquer(plan)
          d = plan.donnees
          resultat = utiliser(d[:bon_id], d[:stay_id], d[:pack_id], d[:cents])
          "Utilisation ##{resultat[:id]} : #{euros(d[:cents])} pris sur le bon, qui garde #{euros(resultat[:solde])}." \
            "#{" Reste dû sur le séjour : #{euros(resultat[:reste_du])}." if resultat[:reste_du]}"
        rescue GiftVouchers::Redeem::Refused => e
          raise Error, e.message
        end

        def utiliser(bon_id, stay_id, pack_id, cents)
          bon = GiftVoucher.find(bon_id)
          stay = stay_id && Stay.find(stay_id)
          pack = pack_id && CoworkingPack.find(pack_id)
          utilisation = GiftVouchers::Redeem.new(voucher: bon, stay: stay, coworking_pack: pack, amount_cents: cents,
                                                 user: user).run!
          recettes = utilisation.journal_entry.journal_lines.credits.includes(:general_account)
                                .map { |l| "#{l.general_account.code} #{euros(l.credit_cents)}" }.join(", ")
          { id: utilisation.id, solde: bon.reload.balance_cents, reste_du: stay && Stay.find(stay.id).balance_due_cents,
            recettes: recettes }
        end

        def cible!(arguments)
          if arguments["sejour"].present? == arguments["coworking"].present?
            raise Error, "Donne un séjour OU un pack de coworking."
          end
          return [sejour!(arguments["sejour"]), nil] if arguments["sejour"].present?

          id = identifiant!(arguments["coworking"], "pack de coworking")
          [nil, CoworkingPack.find_by(id: id) || raise(Error, "Aucun pack de coworking ##{id}.")]
        end

        def ligne_pack(pack)
          "Coworking ##{pack.id} — #{pack.customer&.name} · #{pack.days_total} jour(s) · #{euros(pack.price_cents)}"
        end
      end
    end
  end
end
