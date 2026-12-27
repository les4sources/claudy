module Settings
  # Le socle des écrans React de Paramètres. Les dates et les listes de choix se
  # disent comme en Comptabilité (`Bookkeeping::BaseProps`).
  class BaseProps < Bookkeeping::BaseProps
    private

    # Ce que tout formulaire de Paramètres reçoit (`components/settings/RecordForm`).
    def form_shell(record, index:)
      { persisted: record.persisted?, urls: { index: index, submit: view.polymorphic_path(record) } }
    end

    # Un texte riche à modifier, et ce que l'éditeur demande pour ses images.
    def rich_html(text) = text.body&.to_html.to_s

    def editor
      { direct_upload_url: view.rails_direct_uploads_url,
        blob_url_template: view.rails_service_blob_url(":signed_id", ":filename") }
    end

    def photo(record) = (record.photo_url(:thumb) if record.photo?)

    def pick(human) = AvatarProps.for(human).merge(id: human.id)
  end
end
