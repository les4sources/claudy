module Finance
  # Comptabilité > Boite de réception (messagerie, phase 1).
  #
  # La file des mails arrivés sur `compta@`, avec ce que Jev propose d'en
  # faire. On y vient pour vider la file : chaque mail en sort soit par une
  # facture enregistrée (« Créer la facture »), soit par « Ignorer ». Rien n'en
  # sort tout seul — la proposition de Jev prépare le geste, elle ne le fait pas.
  # Écrans React ; les données viennent de `Bookkeeping::MailProps`.
  class MailMessagesController < ::InertiaController
    include AccountingReactScreen

    before_action :get_message, only: %i[show ignore restore]

    def index
      status = MailMessage::STATUSES.include?(params[:status]) ? params[:status] : "pending"
      query = params[:q].to_s.strip
      # Les compteurs des onglets suivent la recherche : un mail cherché dans
      # « À traiter » qu'on a déjà ignoré se voit dans le compteur d'à côté.
      searched = MailMessage.matching(query)
      messages = searched.where(status: status).recent_first
                         .includes(:mail_account, mail_attachments: :purchase_invoice).limit(200)
      render inertia: page_props.index(messages: messages.to_a, counts: searched.group(:status).count,
                                       accounts: MailAccount.actives.order(:address), status: status, query: query)
                                .merge(guide: guide_props)
    end

    def show
      render inertia: page_props.show(@message)
    end

    def ignore
      @message.ignore!(current_user)
      redirect_to finance_mail_messages_path(inbox_filters), notice: "Mail sorti de la file. Il reste consultable dans « Ignorés »."
    end

    def restore
      @message.restore!
      redirect_to finance_mail_message_path(@message, inbox_filters), notice: "Mail remis dans la file."
    end

    def sync
      MailIntakeJob.perform_later
      redirect_to finance_mail_messages_path, notice: "Relève lancée : les nouveaux mails arrivent d'ici une minute."
    end

    private

    def page_props = Bookkeeping::MailProps.new(view: helpers, filters: inbox_filters)

    # L'onglet et la recherche de la file, portés par le mail ouvert puis par la
    # facture créée depuis lui : on revient à la file là où on l'a laissée.
    def inbox_filters
      MailMessage.inbox_filters(status: params[:status], q: params[:q])
    end

    def get_message
      @message = MailMessage.find(params[:id])
    end
  end
end
