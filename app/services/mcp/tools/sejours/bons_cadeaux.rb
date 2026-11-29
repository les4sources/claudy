module Mcp
  module Tools
    module Sejours
      # Les bons cadeaux (Michael, 2026-11-29) : retrouver un bon par son code
      # ou par le nom de l'acheteur·euse ou de la personne qui le reçoit, et
      # dire ce qu'il lui reste et où il a servi.
      class BonsCadeaux < Base
        include Commun

        tool "bons_cadeaux",
             title: "Bons cadeaux",
             description: "Retrouve un bon cadeau par son code (4S-XXXX-XXXX, casse et tirets indifférents) ou par le " \
                          "nom ou l'e-mail de l'acheteur·euse ou de la personne qui le reçoit. Avec un code : la fiche " \
                          "du bon (statut, validité, solde, utilisations). Sans recherche : les bons encore à honorer. " \
                          "Un bon paie l'hébergement, les salles, le coworking, les activités, jamais les repas ni le bar : " \
                          "pour s'en servir, c'est utiliser_bon_cadeau.",
             schema: {
               properties: {
                 recherche: { type: "string", description: "Code du bon, ou nom / e-mail. Vide : les bons à honorer." }
               }
             }

        LIMITE = 25

        def call(arguments)
          recherche = arguments["recherche"].to_s.strip
          bon = GiftVoucher.find_by_typed_code(recherche) if recherche.present?
          return fiche(bon) if bon

          bons = recherche.present? ? chercher(recherche) : a_honorer
          return "Aucun bon cadeau ne correspond à « #{recherche} »." if bons.empty? && recherche.present?
          return "Aucun bon cadeau à honorer." if bons.empty?

          entete = recherche.present? ? "Bons cadeaux pour « #{recherche} » :" : "Bons cadeaux encore à honorer :"
          [entete, *bons.first(LIMITE).map { |b| ligne_bon(b) },
           ("… et #{bons.size - LIMITE} autres : précise la recherche." if bons.size > LIMITE)].compact.join("\n")
        end

        private

        def chercher(recherche)
          motif = "%#{GiftVoucher.sanitize_sql_like(recherche)}%"
          GiftVoucher.includes(:redemptions)
                     .where("buyer_name ILIKE :m OR buyer_email ILIKE :m OR recipient_name ILIKE :m OR " \
                            "recipient_email ILIKE :m OR code ILIKE :m", m: motif)
                     .ordered.limit(LIMITE + 1).to_a
        end

        def a_honorer
          GiftVoucher.paid.includes(:redemptions).ordered.to_a.select(&:usable?)
        end

        def ligne_bon(bon)
          pour = bon.recipient_name.present? ? " pour #{bon.recipient_name}" : ""
          "#{bon.code} · #{bon.amount_label} (reste #{bon.balance_label}) · #{bon.status_label}" \
            "#{" jusqu'au #{bon.expires_on}" if bon.expires_on} · de #{bon.buyer_name}#{pour}"
        end

        def fiche(bon)
          lignes = ["Bon cadeau #{bon.code} (##{bon.id}) — #{bon.status_label}"]
          lignes << "Montant : #{bon.amount_label} · reste à utiliser : #{bon.balance_label}"
          lignes << "Acheté par #{bon.buyer_name} (#{bon.buyer_email}) · #{bon.online? ? 'en ligne' : "à l'accueil"}, " \
                    "#{bon.payment_method_label.downcase}"
          lignes << (bon.paid? ? "Payé le #{bon.paid_at.to_date} · valable jusqu'au #{bon.expires_on}" : "Paiement en attente")
          lignes << "Pour : #{bon.recipient_name}" if bon.recipient_name.present?
          if bon.sent_to_recipient?
            envoi = bon.recipient_email_sent? ? "envoyé le #{bon.recipient_email_sent_at.to_date}" : "prévu #{bon.send_on_label}"
            lignes << "Envoi à #{bon.recipient_email} : #{envoi}"
          end
          lignes << "Petit mot : « #{bon.message} »" if bon.message.present?
          utilisations = bon.redemptions.ordered.to_a
          lignes << ""
          if utilisations.empty?
            lignes << "Pas encore utilisé."
          else
            lignes << "Utilisations :"
            utilisations.each do |u|
              lignes << "- ##{u.id} le #{u.redeemed_on} : #{euros(u.amount_cents)} sur #{u.target_label.downcase}"
            end
          end
          lignes.join("\n")
        end
      end
    end
  end
end
