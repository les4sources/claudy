module Finance
  # La file « À affecter » se travaille SANS quitter l'endroit où l'on est
  # (Michael, 2026-09-30). Un geste fait DEPUIS la file y revient, et la page
  # React ne redemande que la ligne touchée (`touched`, visite partielle) :
  # affectée, elle sort ; encore incomplète ou refusée, elle se redessine en
  # place, ouverte. Le reste de la page n'est pas recalculé.
  #
  # Hors de la file (fiche d'une ligne), la redirection habituelle.
  module UnallocatedQueue
    # Deux fois plus de lignes qu'au départ (Michael, 2026-09-30) : on ne quitte
    # plus la page à chaque geste, on la vide. Le travail reste borné à la page
    # affichée : c'est ce qui compte pour l'issue #202.
    PAR_PAGE = 50

    private

    # Les suggestions des règles se recalculent à l'ouverture de l'écran, sur
    # les lignes AFFICHÉES seulement. Jev, lui, se demande ligne par ligne.
    def queue_props(entries)
      Finance::SuggestAllocations.new(cash_entries: entries, whodunnit: current_user&.email).run!
      # Une proposition déjà refusée n'est pas réenregistrée, mais elle reste
      # accrochée à la ligne en mémoire : sans ce tri, elle reviendrait à l'écran.
      entries.each { |entry| entry.association(:allocation_suggestions).target.select!(&:persisted?) }
      Bookkeeping::QueueProps.new(entries, view: helpers, comment_counts: comment_counts(entries), jev_enabled: Jev::Client.new.configured?)
    end

    # { cash_entry_id => nombre de commentaires } pour les lignes de la page,
    # en une requête : le badge ne doit pas coûter une requête par ligne.
    def comment_counts(entries)
      Comment.where(commentable_type: "CashEntry", commentable_id: entries.map(&:id))
             .group(:commentable_id).count
    end

    # C'est la page d'où part le geste qui dit où revenir : les boutons de
    # rapprochement ne portent aucun paramètre qui l'annonce.
    def depuis_la_file? = referer_uri&.path == finance_unallocated_cash_entries_path
    def depuis_la_revue? = referer_uri&.path == finance_unallocated_propositions_path
    def depuis_la_revue_de_l_annee? = referer_uri&.path == finance_year_review_path

    def referer_uri
      request.referer.present? ? URI.parse(request.referer) : nil
    rescue URI::InvalidURIError
      nil
    end

    # Après un geste sur `entry` : retour à la file, avec ses filtres et sa
    # page, si le geste en vient ; sinon vers `ailleurs`. Le refus d'une ligne
    # encore en attente s'écrit DANS la ligne : un message en haut de page est
    # hors de vue quand on travaille en bas.
    #
    # De la revue de l'année, le compte se choisit sur la ligne : un refus s'écrit
    # sous le champ.
    def apres_affectation(entry, ailleurs, notice: nil, alert: nil)
      if depuis_la_revue_de_l_annee?
        return redirect_to(retour_a_la_page, notice: notice, inertia: { errors: alert ? { general_account_id: alert } : {} })
      end
      return redirect_to(ailleurs, notice: notice, alert: alert) unless depuis_la_file?

      dans_la_ligne = alert.present? && entry.reload.status == "pending"
      flash[:queue_entry] = { "id" => entry.id, "error" => (alert if dans_la_ligne) }
      redirect_to retour_a_la_page, notice: notice, alert: (alert unless dans_la_ligne)
    end

    def retour_a_la_page = [referer_uri.path, referer_uri.query.presence].compact.join("?")
  end
end
