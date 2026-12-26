require "rails_helper"

# Fiche client → carte « Emails envoyés » : date/heure + sujet, le sujet ouvrant
# le contenu du message dans une fenêtre (`?email=12`).
RSpec.describe "Customers#show — historique des emails envoyés", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:admin)    { User.create!(email: "emails-fiche@les4sources.be", password: "password123") }
  let(:customer) do
    Customer.create!(email: "historique@example.com", customer_type: "individual",
                     first_name: "Ada", last_name: "Lovelace")
  end

  let!(:sent_email) do
    SentEmail.create!(customer: customer, to_email: customer.email,
                      subject: "Votre réservation aux 4 Sources est confirmée 👍",
                      body_html: "<p>Bonjour Ada, tout est confirmé.</p>",
                      body_text: "Bonjour Ada, tout est confirmé.",
                      mailer: "BookingMailer", tag: "booking_confirmed",
                      sent_at: Time.zone.local(2026, 7, 20, 9, 30))
  end

  before { sign_in admin }

  def opened(email)
    get customer_path(customer, email: email.id)
    inertia.props[:email]
  end

  describe "la liste sur la fiche" do
    it "affiche le sujet et la date/heure de chaque email, du plus récent au plus ancien" do
      SentEmail.create!(customer: customer, to_email: customer.email, subject: "Plus ancien",
                        sent_at: Time.zone.local(2026, 7, 1, 8, 0))

      get customer_path(customer)

      expect_inertia.to render_component("customers/show")
      expect(inertia.props[:emails]).to match([
        include("id" => sent_email.id, "subject" => a_string_starting_with("Votre réservation aux 4 Sources est confirmée"),
                "sentOn" => "20 juillet 2026, 9h30", "issue" => nil),
        include("subject" => "Plus ancien")
      ])
      expect(inertia.props[:email]).to be_nil
    end

    it "annonce l'absence d'historique quand aucun email n'a été envoyé" do
      other = Customer.create!(email: "sans-email@example.com", customer_type: "individual",
                               first_name: "Bob", last_name: "Martin")

      get customer_path(other)

      expect(inertia.props[:emails]).to eq([])
    end
  end

  describe "un email que SES n'a pas pu remettre" do
    before do
      sent_email.update!(delivery_issue: "bounce", delivery_issue_detail: "smtp; 550 5.1.1 user unknown",
                         delivery_issue_at: Time.zone.local(2026, 7, 20, 9, 31))
    end

    it "le signale dans la liste de la fiche" do
      get customer_path(customer)
      expect(inertia.props[:emails].first).to include("issue" => "Non remis : adresse refusée")
    end

    it "donne la raison dans la modale" do
      expect(opened(sent_email)).to include("issue" => "Non remis : adresse refusée", "issueAt" => "20 juillet à 9h31",
                                            "issueDetail" => "smtp; 550 5.1.1 user unknown")
    end
  end

  describe "la modale de consultation" do
    it "donne le contenu HTML de l'email" do
      expect(opened(sent_email)).to include("html" => "<p>Bonjour Ada, tout est confirmé.</p>")
    end

    it "affiche le destinataire et la date d'envoi" do
      expect(opened(sent_email)).to include("to" => "historique@example.com", "sentAt" => "lundi 20 juillet 2026 à 9h30")
    end

    it "retombe sur le texte brut quand l'email n'a pas de version HTML" do
      text_only = SentEmail.create!(customer: customer, to_email: customer.email, subject: "Texte seul",
                                    body_text: "Message en texte brut.", sent_at: Time.current)

      expect(opened(text_only)).to include("html" => nil, "text" => "Message en texte brut.")
    end

    it "signale un contenu non conservé (rétention Postmark expirée)" do
      empty = SentEmail.create!(customer: customer, to_email: customer.email, subject: "Vieux message",
                                sent_at: 6.months.ago, source: "postmark")

      expect(opened(empty)).to include("html" => nil, "text" => nil)
    end

    # Le journal est cloisonné par client : impossible de lire l'email d'un
    # autre client en changeant l'identifiant dans l'URL.
    it "refuse un email qui n'appartient pas au client de l'URL" do
      other = Customer.create!(email: "autre@example.com", customer_type: "individual",
                               first_name: "Bob", last_name: "Martin")

      expect {
        get customer_path(other, email: sent_email.id)
      }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  it "exige une session authentifiée" do
    sign_out admin
    get customer_path(customer, email: sent_email.id)

    expect(response).to redirect_to(new_user_session_path)
  end
end
