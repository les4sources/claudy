require "rails_helper"

RSpec.describe "Messagerie : fichiers", type: :request do
  let(:malau) { chat_user("Malau") }
  let(:olivier) { chat_user("Olivier") }
  let(:bene) { chat_user("Béné") }
  let!(:ping) { [bene] && chat_ping(malau, olivier) }
  let(:png) { Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==") }

  def blob(content, name, type) = ActiveStorage::Blob.create_and_upload!(io: StringIO.new(content), filename: name, content_type: type).signed_id

  def send_file(*files, html: "")
    sign_in malau
    post "/messagerie/conversations/#{ping.id}/messages", params: { html: html, files: files }, as: :json
    json[:files]
  end

  it "joint une photo et son aperçu, servis à qui lit la conversation seulement" do
    file = send_file({ signed_id: blob(png, "verger.png", "image/png"), preview_id: blob(png, "a.png", "image/png"), name: "verger.png", width: 1200, height: 800 }).first
    expect(file).to include(kind: "image", name: "verger.png", width: 1200, height: 800, src: "/messagerie/fichiers/#{file[:id]}", preview: "/messagerie/fichiers/#{file[:id]}/preview")

    sign_in olivier
    get file[:src]
    expect(response.body.b).to eq(png.b)
    expect(response.headers["Content-Disposition"]).to start_with("inline")
    get file[:preview]
    expect(response).to have_http_status(:ok)
    get file[:src], params: { download: 1 }
    expect(response.headers["Content-Disposition"]).to start_with("attachment")

    sign_in bene
    get file[:src]
    expect(response).to have_http_status(:not_found)
  end

  it "télécharge toujours ce que le navigateur exécuterait" do
    file = send_file({ signed_id: blob("<svg xmlns='http://www.w3.org/2000/svg'><script>1</script></svg>", "x.svg", "image/svg+xml"), name: "x.svg" }).first
    expect(file).to include(kind: "doc")
    get file[:src]
    expect(response.headers["Content-Disposition"]).to start_with("attachment")
  end

  it "sert une vidéo par morceaux" do
    file = send_file({ signed_id: blob("0123456789", "vallon.mp4", "video/mp4"), name: "vallon.mp4" }).first
    expect(file[:kind]).to eq("video")
    get file[:src], headers: { "Range" => "bytes=2-5" }
    expect(response).to have_http_status(:partial_content)
    expect(response.body).to eq("2345")
  end

  it "ferme le fichier d'un message supprimé" do
    file = send_file({ signed_id: blob(png, "a.png", "image/png"), name: "a.png" }).first
    ChatMessage.last.update!(deleted_at: Time.current)
    get file[:src]
    expect(response).to have_http_status(:not_found)
  end

  it "retrouve les fichiers de la conversation, et par leur nom" do
    send_file({ signed_id: blob("%PDF-1.4", "Menu.pdf", "application/pdf"), name: "Menu de janvier.pdf" }, html: "<p>Voici</p>")
    get "/messagerie/conversations/#{ping.id}/files", as: :json
    expect(json[:messages].first[:files].first).to include(name: "Menu de janvier.pdf", kind: "pdf")
    get "/messagerie/recherche", params: { q: "janvier" }
    expect(json[:messages].size).to eq(1)
  end

  it "refuse un fichier qui n'est pas arrivé, sans laisser de message à moitié" do
    send_file({ signed_id: "faux", name: "a.png" }, html: "<p>Voici</p>")
    expect(response).to have_http_status(:unprocessable_content)
    expect(ChatMessage.count).to eq(0)
  end
end
