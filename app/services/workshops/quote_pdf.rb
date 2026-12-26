module Workshops
  # Le devis d'un stage en PDF : la mise en page de `Retreats::QuotePdf`, avec
  # des conditions au TUTOIEMENT, comme la page et le formulaire.
  class QuotePdf < Retreats::QuotePdf
    private

    def condition_texts
      [
        "<b>Disponibilité :</b> ce devis ne bloque pas de dates. Elles sont à toi dès que nous confirmons ta réservation et que l'acompte est versé.",
        ("<b>Dates :</b> le prix est une estimation, le temps de fixer tes dates ensemble." if @document[:flexible]),
        "<b>Acompte :</b> #{euros(@document[:deposit_cents])} à la confirmation, soit 50 % du total hors activités. Le solde se règle sur facture, émise après ton stage.",
        ("<b>Caution :</b> #{euros(@document[:caution_cents])} pour le matériel de disc-golf, hors total, rendue au retour du matériel." if @document[:caution_cents].to_i.positive?),
        cancellation,
        "<b>Conditions générales :</b> <link href='#{TERMS_URL}'><u>#{TERMS_URL.delete_prefix('https://')}</u></link>"
      ].compact
    end

    # Résumé de l'article 3 des conditions générales du site.
    def cancellation
      lodging = "logement remboursé en entier plus de 15 jours avant, à 50 % de 5 à 15 jours, puis plus du tout, sauf force majeure. " if @document[:overnight]
      "<b>Annulation :</b> #{lodging}#{lodging ? 'Salles' : 'salles'} et cuisine : acompte remboursé jusqu'à 1 mois avant ; 50 % du montant restent dus jusqu'à 15 jours avant, 75 % ensuite."
    end
  end
end
