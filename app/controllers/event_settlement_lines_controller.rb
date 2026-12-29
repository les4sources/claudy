# La facture de la société qui paie un organisateur : lier sa part à cette
# facture, ou l'en détacher. Comme le règlement, réservé aux Sourciers.
class EventSettlementLinesController < InertiaController
  include SettingsReactScreen

  before_action :set_line

  def link_invoice
    invoice = PurchaseInvoice.find_by(id: params[:purchase_invoice_id])
    answer("Part comprise dans la facture #{invoice&.reference} : rien à payer en plus.") do
      Events::LinkInvoice.new(line: @line, purchase_invoice: invoice, whodunnit: current_user&.email).run!
    end
  end

  def unlink_invoice
    answer("Part détachée de sa facture : elle est de nouveau à payer.") do
      Events::UnlinkInvoice.new(line: @line, whodunnit: current_user&.email).run!
    end
  end

  private

  def answer(notice)
    yield
    redirect_to accounts_path, notice: notice
  rescue Events::LinkInvoice::Refused, Accounting::ReverseEntry::AlreadyReversed,
         Accounting::PostDocument::MissingFiscalYear, ActiveRecord::RecordInvalid => e
    redirect_to accounts_path, alert: e.message
  end

  def set_line
    @event = Event.find(params[:event_id])
    @line = EventSettlementLine.joins(:event_settlement).where(event_settlements: { event_id: @event.id }).readonly(false).find(params[:id])
  end

  def accounts_path = event_path(@event, tab: "comptabilite")
end
