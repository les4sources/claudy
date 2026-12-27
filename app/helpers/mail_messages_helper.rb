# Le corps d'un mail de la boite de réception, en texte brut.
module MailMessagesHelper
  # Échappé, liens cliquables.
  def mail_text_with_links(text)
    parts = text.to_s.split(%r{(https?://[^\s<>"]+)})
    safe_join(parts.map.with_index do |part, i|
      next part if i.even?

      url = part.sub(/[.,;:!?)\]]+\z/, "")
      safe_join([link_to(url, url, target: "_blank", rel: "noopener noreferrer nofollow"), part.delete_prefix(url)])
    end)
  end
end
