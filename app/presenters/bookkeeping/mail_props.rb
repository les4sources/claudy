module Bookkeeping
  # La boite de réception de compta@ : la file, puis un mail avec ses pièces et
  # ce que Claudy propose d'en faire. Une valeur trouvée par le code ne se
  # discute pas ; une valeur choisie par Jev dit à quel point il est sûr, pour
  # qu'on sache ce qu'il faut relire.
  class MailProps < BaseProps
    NATURE_LABELS = {
      "invoice" => "Facture", "reminder" => "Rappel", "administrative" => "Administratif",
      "marketing" => "Publicité", "other" => "Autre", "sales" => "Vente émise"
    }.freeze
    BODY_ATTRIBUTES = (MailIntake::Body::ATTRIBUTES + %w[target rel]).freeze

    def initialize(view:, filters:)
      super(view: view)
      @filters = filters
    end

    def index(messages:, counts:, accounts:, status:, query:)
      load_suppliers(messages.flat_map(&:mail_attachments))
      {
        accounts: accounts.map { |account| mailbox(account) },
        status: status, query: query,
        tabs: MailMessage::STATUSES.map do |name|
          { label: MailMessage::STATUS_LABELS[name], count: counts[name].to_i, current: name == status,
            href: view.finance_mail_messages_path(status: name, q: query.presence) }
        end,
        messages: messages.map { |message| row(message) },
        urls: { sync: view.sync_finance_mail_messages_path }
      }
    end

    def show(message)
      load_suppliers(message.mail_attachments)
      {
        mail: { subject: subject(message), sender: message.sender_label, address: message.from_address,
                received: I18n.l(message.received_at, format: "%-d %B %Y à %-Hh%M"), mailbox: message.mail_account.address,
                nature: nature(message), problem: message.triage["error"].presence, pending: message.pending?,
                handled: (handled(message) unless message.pending?) },
        body: body(MailIntake::Body.for(message)),
        attachments: message.mail_attachments.map { |attachment| attachment(attachment) },
        filters: filters,
        urls: { inbox: view.finance_mail_messages_path(filters), new_invoice: view.new_finance_purchase_invoice_path,
                ignore: view.ignore_finance_mail_message_path(message), restore: view.restore_finance_mail_message_path(message) }
      }
    end

    private

    attr_reader :filters

    def load_suppliers(attachments)
      @suppliers = ThirdParty.where(id: attachments.filter_map { |attachment| attachment.proposed(:third_party_id) }).index_by(&:id)
    end

    def subject(message) = message.subject.presence || "(sans sujet)"
    def nature(message) = NATURE_LABELS[message.triage.dig("nature", "value")]

    # Une boîte en panne doit se voir ici, pas dans un journal que personne ne lit.
    def mailbox(account)
      { address: account.address, problem: account.last_error.presence,
        read: account.last_synced_at ? "relevée il y a #{view.time_ago_in_words(account.last_synced_at)}" : "jamais relevée" }
    end

    def row(message)
      {
        id: message.id, received: I18n.l(message.received_at, format: "%-d %B %Y à %-Hh%M"),
        sender: message.sender_label, address: (message.from_address if message.from_name.present?),
        subject: subject(message), nature: nature(message), url: view.finance_mail_message_path(message, filters),
        pieces: message.mail_attachments.reject { |attachment| attachment.kind == "ubl_data" }.map do |attachment|
          invoice = attachment.purchase_invoice
          { id: attachment.id, summary: invoice ? "Facture ##{invoice.id}" : summary(attachment),
            invoice_url: (view.finance_purchase_invoice_path(invoice) if invoice) }
        end
      }
    end

    # « Facture · Proximus · 84,12 € » : la ligne qui permet de trier sans ouvrir.
    def summary(attachment)
      kind = kind_label(attachment)
      kind += " UBL" if attachment.from_ubl? && %w[invoice credit_note].include?(attachment.kind)
      [kind, supplier_name(attachment), euros(attachment.proposed(:total_cents))].compact.join(" · ")
    end

    def kind_label(attachment) = MailAttachment::KIND_LABELS[attachment.kind] || (attachment.pdf? ? "PDF" : "Image")
    def supplier_name(attachment) = @suppliers[attachment.proposed(:third_party_id)]&.name || attachment.proposed(:supplier_name).presence
    def euros(cents) = cents && view.number_to_currency(cents / 100.0)

    def handled(message)
      by = " par #{message.handled_by.try(:display_name) || message.handled_by.email}" if message.handled_by
      on = " le #{long_date(message.handled_at.to_date)}" if message.handled_at
      "#{MailMessage::STATUS_LABELS[message.status]}#{by}#{on}."
    end

    # Le corps arrive assaini par `MailIntake::Body` ; on le repasse au même
    # tamis avant de le confier à React, qui le pose tel quel.
    def body(reading)
      { main: html(reading, reading.main), quoted: (html(reading, reading.quoted) if reading.quoted?), pre: !reading.html? }
    end

    def html(reading, text)
      return if text.blank?

      reading.html? ? view.sanitize(text, tags: MailIntake::Body::TAGS, attributes: BODY_ATTRIBUTES).to_s : view.mail_text_with_links(text).to_s
    end

    def attachment(attachment)
      base = { id: attachment.id, filename: attachment.filename, source_only: attachment.kind == "ubl_data" }
      return base if base[:source_only]

      readable = attachment.pdf? || attachment.ubl?
      base.merge(
        kind: kind_label(attachment), kind_trust: trust(attachment.proposal["kind"]), prepaid: attachment.proposed(:fully_prepaid).present?,
        file_url: view.rails_blob_path(attachment.file, disposition: "inline"), viewer: viewer(attachment),
        facts: readable ? facts(attachment) : nil, problem: problem(attachment), action: action(attachment)
      )
    end

    def viewer(attachment)
      return "pdf" if attachment.pdf?

      "image" unless attachment.ubl?
    end

    # Une pièce déjà encodée ne se crée pas une seconde fois.
    def action(attachment)
      if attachment.purchase_invoice
        { kind: "done", label: "Voir la facture ##{attachment.purchase_invoice_id}", url: view.finance_purchase_invoice_path(attachment.purchase_invoice) }
      elsif (existing = attachment.existing_invoice)
        { kind: "existing", label: "Déjà dans la compta : facture ##{existing.id}", url: view.finance_purchase_invoice_path(existing) }
      elsif attachment.kind == "sales"
        { kind: "sales", label: "Émise par nous : rien à encoder en achat.", url: nil }
      else
        { kind: "create", label: "Créer la facture",
          url: view.new_finance_purchase_invoice_path(mail_attachment_id: attachment.id, from_inbox: 1,
                                                      inbox_status: filters[:status], inbox_q: filters[:q]) }
      end
    end

    def facts(attachment)
      known = @suppliers[attachment.proposed(:third_party_id)]
      entity = entities[attachment.proposed(:legal_entity_id)]
      [
        fact("Fournisseur", supplier_name(attachment), (attachment.proposal["third_party_id"] if known),
             note: ("nouveau fournisseur" if known.nil? && attachment.proposed(:supplier_name).present?)),
        fact("Entité", entity&.name, attachment.proposal["legal_entity_id"]),
        fact("Total", euros(attachment.proposed(:total_cents)), attachment.proposal["total_cents"]),
        fact("Numéro", attachment.proposed(:number), attachment.proposal["number"]),
        fact("Date", proposed_date(attachment, :issued_on), attachment.proposal["issued_on"]),
        fact("Échéance", proposed_date(attachment, :due_on), attachment.proposal["due_on"])
      ]
    end

    def fact(label, value, proposal, note: nil)
      { label: label, value: value.presence, note: note, trust: (trust(proposal) if value.present?) }
    end

    def proposed_date(attachment, name) = attachment.proposed(name).presence && long_date(Date.parse(attachment.proposed(name)))
    def entities = @entities ||= LegalEntity.all.index_by(&:id)

    def problem(attachment)
      proposal = attachment.proposal
      return "Proposition incomplète : #{proposal['error']}" if proposal["error"].present?
      return "Une photo ou un scan : Claudy ne le lit pas encore, à encoder à la main." if viewer(attachment) == "image"
      return unless attachment.pdf? && !attachment.from_ubl? && attachment.text_content.blank? && proposal.present?

      "Ce PDF ne contient pas de texte (un scan ?) : à encoder à la main."
    end

    def trust(proposal)
      return if proposal.blank?
      return { tone: "green", label: "facture électronique", title: "Lu dans la facture électronique UBL : valeur exacte" } if proposal["source"] == "ubl"
      return { tone: "green", label: "reconnu", title: "Trouvé dans le document" } if proposal["source"] == "code"

      sure = proposal["confidence"].to_f
      title = "Confiance de Jev : #{(sure * 100).round} %"
      sure >= 0.85 ? { tone: "blue", label: "probable", title: title } : { tone: "yellow", label: "à vérifier", title: title }
    end
  end
end
