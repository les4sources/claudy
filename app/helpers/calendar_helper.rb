module CalendarHelper
  # --- Méta séjour pour les chips de fusion (epic #81) ---------------------
  # Ce qui nomme un séjour choisi dans la barre de fusion (`SelectionBar`).

  # Nom client court pour la chip. Même source que le titre du bloc calendrier
  # (`stay_display_label`) : la chip de fusion doit nommer le séjour exactement
  # comme la carte qu'on vient de cliquer.
  def stay_short_label(stay)
    stay_display_label(stay)
  end

  # Nom AFFICHÉ pour un séjour au calendrier (issue nom-client, 2026-08-21).
  # Le bloc titrait jusqu'ici avec les colonnes brutes du réservable d'origine
  # (`group_or_name` : `group_name`, sinon `firstname lastname`), qui ne bougent
  # plus une fois la réservation créée. Un séjour réassigné à un autre client —
  # 27 % du parc — affichait donc au calendrier le nom saisi au formulaire de
  # réservation pendant que sa modale affichait le vrai client.
  #
  # `StayDecorator#display_name` est la source unique : le nom du client, et sur
  # un séjour rattaché au client FOURRE-TOUT (où « Client Les 4 Sources » ne dit
  # rien) le nom porté par la réservation d'origine — exactement l'ancien
  # comportement pour ces séjours-là.
  #
  # MÉMOÏSÉ PAR REQUÊTE : un séjour de 5 nuits rend 5 blocs, et `display_name`
  # relit les `stay_items` sur un séjour fourre-tout. Une seule fois par séjour.
  def stay_display_label(stay)
    return nil if stay.nil?

    @_stay_display_labels ||= {}
    @_stay_display_labels[stay.id] ||=
      stay.decorate.display_name.presence || "Séjour ##{stay.id}"
  end

  # Dates compactes, ex. « 12–15 sept. » (même mois) ou « 30 août – 2 sept. ».
  def stay_short_dates(stay)
    return nil if stay.nil?

    from = stay.arrival_date
    to   = stay.departure_date
    return nil if from.blank? && to.blank?
    return abbr_day_month(from || to) if from.blank? || to.blank?

    if from.month == to.month && from.year == to.year
      "#{from.day}–#{to.day} #{abbr_month(from)}"
    else
      "#{abbr_day_month(from)} – #{abbr_day_month(to)}"
    end
  end

  def button_to_next_month(current_date, data = {}, options = {})
    link_to(params.permit(:date, :no_title, :view).merge(date: current_date.next_month), class: "btn-page-header-with-icon", data: data) do
      if options[:no_label].nil?
        button_label_with_icon(l(current_date.next_month, format: "%B"), "arrow_small_right", right: true)
      else
        button_label_with_icon(nil, "arrow_small_right", right: true)
      end
    end.html_safe
  end

  def button_to_previous_month(current_date, data = {}, options = {})
    link_to(params.permit(:date, :no_title, :view).merge(date: current_date.prev_month), class: "btn-page-header-with-icon", data: data) do
      if options[:no_label].nil?
        button_label_with_icon(l(current_date.prev_month, format: "%B"), "arrow_small_left")
      else
        button_label_with_icon(nil, "arrow_small_left")
      end
    end.html_safe
  end

  # calls the calendar service to build the actual calender
  # def calendar(date = Date.current, from = "public", &block)
  #   Calendar.new(self, date, from, block).table
  # end

  private

  # Mois abrégé FR sans point superflu (ex. « sept. », « août »).
  def abbr_month(date)
    I18n.t("date.abbr_month_names")[date.month]
  end

  def abbr_day_month(date)
    "#{date.day} #{abbr_month(date)}"
  end
end
