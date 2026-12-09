# Ce qu'une note de frais dit à la personne qui l'a remise (Michael,
# 2026-12-09) : où elle en est, et ce qu'elle peut encore y faire. Les mots de
# la comptabilité (« en traitement », « contre-passer ») ne lui parlent pas :
# chaque statut se lit ici en une phrase, au tutoiement.
class ExpenseReportDecorator < ApplicationDecorator
  delegate_all

  # La forme du statut dans la nouvelle interface (`InterfaceHelper#ui_status`) :
  # pointillé = pas encore vue, demi-plein = validée et en attente du paiement,
  # plein = payée, carré = refusée.
  STATUS_SHAPES = {
    "recorded" => :wait,
    "processing" => :pre,
    "paid" => :ok,
    "rejected" => :no
  }.freeze

  def display_reference = object.reference.presence || "Note ##{object.id}"

  def title = "#{object.kind_label} #{object.reference.presence || "##{object.id}"}"

  def status_shape = STATUS_SHAPES.fetch(object.status, :wait)

  def status_hint
    case object.status
    when "recorded"
      "La compta ne l’a pas encore traitée : tu peux encore la modifier ou la supprimer."
    when "processing"
      "Validée par la compta, elle attend son paiement. Elle ne se modifie plus."
    when "paid"
      object.paid_on ? "Payée le #{h.l(object.paid_on, format: :long)}." : "Payée."
    when "rejected"
      "Refusée par la compta#{" : #{object.rejection_reason}" if object.rejection_reason.present?}"
    else
      object.status_label
    end
  end

  # « 3 dépenses », « 2 trajets » : ce que contient la note, sans montant.
  def lines_summary
    count = object.expense_lines.size
    noun = object.mileage? ? %w[trajet trajets] : %w[dépense dépenses]
    "#{count} #{count == 1 ? noun.first : noun.last}"
  end
end
