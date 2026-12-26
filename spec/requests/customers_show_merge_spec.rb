require "rails_helper"

# Fusion de séjours DEPUIS la fiche client (la même fenêtre que l'agenda, le geste
# est couvert par `customers/show.test.tsx`), numéro de TVA et notes internes.
RSpec.describe "Customer show — fusion de séjours + coordonnées/notes", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:admin) { User.create!(email: "staff-cust@les4sources.be", password: "password123") }
  before { sign_in admin }

  it "donne à la fiche les adresses de la fusion de séjours" do
    customer = Customer.create!(email: "multi@example.com", customer_type: "individual", first_name: "Multi")
    [3, 10].each do |offset|
      Stay.create!(customer: customer, status: "confirmed", arrival_date: Date.today + offset, departure_date: Date.today + offset + 2)
    end
    get customer_path(customer)

    expect(inertia.props[:upcoming].pluck("id")).to match_array(customer.stays.pluck(:id))
    expect(inertia.props[:urls]["stayMerge"]).to eq("setup" => merge_setup_stays_path, "preview" => merge_preview_stays_path,
                                                    "commit" => merge_stays_path)
  end

  describe "numéro de TVA (addendum)" do
    it "affiche le numéro de TVA d'une organisation quand il est renseigné" do
      org = Customer.create!(email: "org@example.com", customer_type: "organization",
                             organization_name: "Les 4 Sources ASBL", vat_number: "BE0123456789")
      get customer_path(org)
      expect(inertia.props[:customer]).to include("vatNumber" => "BE0123456789", "organizationName" => "Les 4 Sources ASBL")
    end

    it "n'affiche pas le bloc TVA pour un particulier" do
      indiv = Customer.create!(email: "indiv@example.com", customer_type: "individual", first_name: "Jean")
      get customer_path(indiv)
      expect(inertia.props[:customer]).to include("vatNumber" => nil)
    end
  end

  describe "notes internes (addendum — rendu ActionText)" do
    it "rend le contenu riche NON échappé quand la note existe" do
      customer = Customer.create!(email: "noted@example.com", customer_type: "individual", first_name: "Noté")
      customer.update!(notes: "<strong>Client VIP</strong>")
      get customer_path(customer)
      expect(inertia.props[:customer]["notesHtml"]).to include("<strong>Client VIP</strong>")
    end

    it "masque entièrement le bloc quand la note est vide" do
      customer = Customer.create!(email: "empty@example.com", customer_type: "individual", first_name: "Vide")
      get customer_path(customer)
      expect(inertia.props[:customer]["notesHtml"]).to be_nil
    end
  end
end
