module Public
  # Formulaire public des stages et formations, /reservation/stage (Michael,
  # 2026-12-26), à la place du formulaire Tally : le même déroulé que les mises
  # au vert, avec les règles de `Workshops::Selection`. Il TUTOIE.
  class WorkshopsController < RetreatsController
    include WorkshopChoices

    private

    def session_key = :workshop_request
    def thanks_path = public_workshop_thanks_path

    # Avec, quand elle coûte moins cher que les choix faits, « La totale ».
    def estimate_props
      estimate = Workshops::Estimate.new(selection)
      estimate.to_h.merge(full_package: estimate.full_package)
    end

    def deliver_emails(stay, estimate)
      ReservationMailer.workshop_request(stay, estimate, flexible: selection.flexible?).deliver_later
      ReservationMailer.team_new_request(stay).deliver_later
    end
  end
end
