require "rails_helper"
require Rails.root.join("spec/support/finance_builders")
require Rails.root.join("spec/support/mail_intake_helpers")

# Messagerie, phase 1 — Comptabilité > Boite de réception.
RSpec.describe "Comptabilité > Boite de réception", type: :request do
  include Devise::Test::IntegrationHelpers
  include FinanceBuilders

  let(:user) { User.create!(email: "tresoriere@les4sources.be", password: "password123") }
  let!(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:proximus) { ThirdParty.create!(name: "Proximus", kind: "supplier") }
  let(:account) { MailAccount.create!(address: "compta@les4sources.be", purpose: "accounting") }
  let(:pdf) { text_pdf(["Facture 2026-77812", "Total 84,12"]) }
  let(:message) do
    imap = MailIntakeHelpers::FakeImap.new({ 1 => raw_mail(message_id: "x@proximus.be", pdf: pdf) })
    MailIntake::Sync.new(mail_account: account, imap: imap).run!.first
  end
  let(:attachment) do
    message.mail_attachments.first.tap do |a|
      a.update!(proposal: {
                  "kind" => { "value" => "invoice", "source" => "jev", "confidence" => 0.97 },
                  "third_party_id" => { "value" => proximus.id, "source" => "code" },
                  "legal_entity_id" => { "value" => entity.id, "source" => "code" },
                  "total_cents" => { "value" => 8_412, "source" => "jev", "confidence" => 0.93, "raw" => "84,12" },
                  "number" => { "value" => "2026-77812", "source" => "jev", "confidence" => 0.95 },
                  "issued_on" => { "value" => "2026-09-12", "source" => "jev", "confidence" => 0.9 },
                  "due_on" => { "value" => "2026-10-15", "source" => "jev", "confidence" => 0.6 }
                })
    end
  end

  before { sign_in user }

  def subjects = inertia.props[:messages].map { |mail| mail["subject"] }

  it "liste la file avec ce qui est déjà reconnu" do
    attachment

    get finance_mail_messages_path

    expect(response).to have_http_status(:ok)
    expect_inertia.to render_component("finance/mail_messages/index")
    expect(subjects).to eq(["Votre facture"])
    expect(inertia.props[:messages].sole["pieces"].sole["summary"]).to start_with("Facture · Proximus · 84,12")
  end

  it "cherche dans l'expéditeur, son adresse et le sujet, sans casse ni accents" do
    imap = MailIntakeHelpers::FakeImap.new({
                                             1 => raw_mail(message_id: "a@proximus.be", subject: "Votre facture de septembre"),
                                             2 => raw_mail(message_id: "b@ores.be", subject: "Décompte annuel",
                                                           from: "Énergie ORES <noreply@ores.be>"),
                                             3 => raw_mail(message_id: "c@gaelle.be", subject: "Re: Rappel",
                                                           from: "Gaëlle <gaelle@example.be>")
                                           })
    proximus_mail, ores_mail, gaelle_mail = MailIntake::Sync.new(mail_account: account, imap: imap).run!
    ores_mail.ignore!(user)

    get finance_mail_messages_path(q: "PROXIMUS septembre")
    expect(subjects).to eq(["Votre facture de septembre"])

    get finance_mail_messages_path(q: "gaelle@example")
    expect(subjects).to eq(["Re: Rappel"])

    # Le mail ignoré n'est pas dans l'onglet « À traiter », mais son compteur le signale.
    get finance_mail_messages_path(q: "decompte")
    expect(subjects).to be_empty
    expect(inertia.props[:tabs]).to include("label" => "Ignoré", "count" => 1, "current" => false,
                                            "href" => finance_mail_messages_path(q: "decompte", status: "ignored"))

    get finance_mail_messages_path(q: "energie", status: "ignored")
    expect(subjects).to eq(["Décompte annuel"])
    expect([proximus_mail, gaelle_mail].map(&:status)).to eq(%w[pending pending])
  end

  it "montre la proposition, le PDF et l'action « Créer la facture »" do
    attachment

    get finance_mail_message_path(message)

    expect(response).to have_http_status(:ok)
    expect_inertia.to render_component("finance/mail_messages/show")
    piece = inertia.props[:attachments].sole
    facts = piece["facts"].index_by { |fact| fact["label"] }
    expect(facts["Numéro"]["value"]).to eq("2026-77812")
    expect(facts["Fournisseur"]["trust"]["label"]).to eq("reconnu")
    expect(facts["Échéance"]["trust"]["label"]).to eq("à vérifier")
    expect(piece).to include("viewer" => "pdf")
    expect(piece["action"]).to include("kind" => "create", "label" => "Créer la facture")
  end

  it "affiche un mail HTML lisible, la réponse citée repliée" do
    mail = Mail.new
    mail.from = "Gaëlle <gaelle@example.be>"
    mail.to = "compta@les4sources.be"
    mail.subject = "Re: Rappel"
    mail.message_id = "html@example.be"
    mail.html_part = Mail::Part.new do
      content_type "text/html; charset=UTF-8"
      body "<div>Coucou,</div><div>C'est payé&nbsp;!</div><blockquote type=\"cite\">Salut Gaëlle, petit rappel.</blockquote>"
    end
    imap = MailIntakeHelpers::FakeImap.new({ 2 => mail.to_s })
    html_message = MailIntake::Sync.new(mail_account: account, imap: imap).run!.first

    get finance_mail_message_path(html_message)

    expect(response).to have_http_status(:ok)
    body = inertia.props[:body]
    expect(body["main"]).to include("<div>Coucou,</div>")
    expect(body["main"]).not_to include("&amp;nbsp;")
    expect(body["quoted"]).to include("Salut Gaëlle, petit rappel.")
    expect(html_message.body_text).to eq("Coucou,\nC'est payé !\nSalut Gaëlle, petit rappel.")
  end

  it "préremplit la facture depuis la pièce, PDF compris" do
    get new_finance_purchase_invoice_path(mail_attachment_id: attachment.id)

    expect(response).to have_http_status(:ok)
    expect(inertia.props[:source]["filename"]).to eq("facture.pdf")
    expect(inertia.props[:invoice]).to include("number" => "2026-77812", "totalCents" => 8_412, "dueOn" => "2026-10-15")
    expect(inertia.props[:url]).to eq(finance_purchase_invoices_path(mail_attachment_id: attachment.id))
  end

it "montre la pièce à côté du formulaire, et préremplit la fenêtre du nouveau fournisseur" do
  attachment.update!(proposal: attachment.proposal.merge(
    "supplier_name" => { "value" => "Proximus SA", "source" => "jev", "confidence" => 0.9 },
    "supplier_vat" => { "value" => "BE0202239951", "source" => "code" }
  ))

  get new_finance_purchase_invoice_path(mail_attachment_id: attachment.id)

  document = inertia.props[:invoice]["document"]
  expect(document).to include("name" => "facture.pdf", "viewer" => "pdf")
  expect(document["url"]).to match(%r{\A/rails/active_storage/blobs/redirect/.+/facture\.pdf\?disposition=inline\z})
  expect(inertia.props[:supplierDraft]).to include("name" => "Proximus SA", "vatNumber" => "BE0202239951")
end

it "retrouve par la TVA de la pièce un fournisseur créé après la lecture du mail" do
  grange = ThirdParty.create!(name: "Ferme de Grange SRL", kind: "supplier", vat_number: "BE0677701485")
  attachment.update!(proposal: attachment.proposal.except("third_party_id")
                                         .merge("supplier_vat" => { "value" => "BE0677701485", "source" => "code" }))

  get new_finance_purchase_invoice_path(mail_attachment_id: attachment.id)

  expect(inertia.props[:invoice]["thirdPartyId"]).to eq(grange.id.to_s)
end

  it "à l'enregistrement, relie la pièce à sa facture, reprend le PDF et classe le mail" do
    post finance_purchase_invoices_path(mail_attachment_id: attachment.id, from_inbox: 1), params: {
      purchase_invoice: { legal_entity_id: entity.id, third_party_id: proximus.id, number: "2026-77812",
                          issued_on: "2026-09-12", total_euros: "84,12" }
    }

    invoice = PurchaseInvoice.last
    expect(response).to redirect_to(finance_mail_messages_path)
    expect(flash[:notice]).to eq("Facture ##{invoice.id} enregistrée. Le mail est classé.")
    expect(invoice.document).to be_attached
    expect(invoice.pdf_sha256).to eq(attachment.sha256)
    expect(attachment.reload.purchase_invoice).to eq(invoice)
    expect(message.reload).to have_attributes(status: "filed", handled_by: user)
  end

  it "après la facture, ramène à la file avec l'onglet et la recherche d'où l'on venait" do
    attachment

    get finance_mail_messages_path(q: "proximus")
    expect(inertia.props[:messages].sole["url"]).to eq(finance_mail_message_path(message, q: "proximus"))

    get finance_mail_message_path(message, q: "proximus")
    expect(inertia.props[:urls]["inbox"]).to eq(finance_mail_messages_path(q: "proximus"))
    nouvelle = new_finance_purchase_invoice_path(mail_attachment_id: attachment.id, from_inbox: 1, inbox_q: "proximus")
    expect(inertia.props[:attachments].sole["action"]["url"]).to eq(nouvelle)

    get nouvelle
    expect(inertia.props[:url]).to eq(finance_purchase_invoices_path(mail_attachment_id: attachment.id, from_inbox: 1, inbox_q: "proximus"))

    post finance_purchase_invoices_path(mail_attachment_id: attachment.id, from_inbox: 1, inbox_q: "proximus"), params: {
      purchase_invoice: { legal_entity_id: entity.id, third_party_id: proximus.id, number: "2026-77812",
                          issued_on: "2026-09-12", total_euros: "84,12" }
    }

    expect(response).to redirect_to(finance_mail_messages_path(q: "proximus"))
  end

  it "revient au mail tant qu'il garde une pièce à encoder" do
    attachment
    message.mail_attachments.create!(filename: "facture-2.pdf", content_type: "application/pdf",
                                     sha256: "autre-piece", file: { io: StringIO.new(pdf), filename: "facture-2.pdf" })

    post finance_purchase_invoices_path(mail_attachment_id: attachment.id, from_inbox: 1, inbox_status: "pending",
                                        inbox_q: "proximus"), params: {
      purchase_invoice: { legal_entity_id: entity.id, third_party_id: proximus.id, number: "2026-77812",
                          issued_on: "2026-09-12", total_euros: "84,12" }
    }

    expect(response).to redirect_to(finance_mail_message_path(message, q: "proximus"))
    expect(flash[:notice]).to end_with("Il reste une pièce à encoder dans ce mail.")
    expect(message.reload).to be_pending
  end

  it "créée hors de la boîte (« À payer »), la facture mène toujours à sa fiche" do
    post finance_purchase_invoices_path(mail_attachment_id: attachment.id), params: {
      purchase_invoice: { legal_entity_id: entity.id, third_party_id: proximus.id, number: "2026-77812",
                          issued_on: "2026-09-12", total_euros: "84,12" }
    }

    expect(response).to redirect_to(finance_purchase_invoice_path(PurchaseInvoice.last))
  end

  it "« Ignorer » ramène à la file filtrée d'où l'on venait" do
    post ignore_finance_mail_message_path(message), params: { q: "proximus" }

    expect(response).to redirect_to(finance_mail_messages_path(q: "proximus"))
  end

  it "signale une pièce déjà encodée au lieu de proposer une seconde facture" do
    PurchaseInvoice.create!(legal_entity: entity, third_party: proximus, number: "X", issued_on: Date.current,
                            total_cents: 8_412, pdf_sha256: attachment.sha256)

    get finance_mail_message_path(message)

    expect(inertia.props[:attachments].sole["action"]).to include("kind" => "existing")
  end

  it "« Ignorer » sort le mail de la file sans le supprimer, et garde qui" do
    post ignore_finance_mail_message_path(message)

    expect(message.reload).to have_attributes(status: "ignored", handled_by: user)
    get finance_mail_messages_path
    expect(subjects).to be_empty
    get finance_mail_messages_path(status: "ignored")
    expect(subjects).to eq(["Votre facture"])
  end
end
