require "rails_helper"

# La page d'un événement s'écrit sur les4sources.be (Michael, 2026-12-30) :
# Claudy n'en garde que l'adresse.
RSpec.describe Event, type: :model do
  let(:category) { EventCategory.create!(name: "Parties", color: "amber") }

  def event(web_page_url)
    Event.new(name: "Concert", event_category: category, starts_at: 1.week.from_now, ends_at: 1.week.from_now, web_page_url: web_page_url)
  end

  it "ramène l'adresse à celle que mesurent les statistiques" do
    ["https://www.les4sources.be/evenements/concert", "http://les4sources.be/evenements/concert/", "les4sources.be/evenements/concert",
     "/evenements/concert", " https://www.les4sources.be/evenements/concert?utm_source=x#infos "].each do |address|
      expect(event(address)).to be_valid
      expect(event(address)).to have_attributes(web_page_url: "https://www.les4sources.be/evenements/concert", web_page_path: "/evenements/concert")
    end
  end

  it "refuse une page d'ailleurs, l'accueil du site et une adresse illisible" do
    ["https://www.billetweb.fr/concert", "https://www.les4sources.be/", "pas une adresse"].each do |address|
      expect(event(address)).not_to be_valid
    end
  end

  it "reste facultative" do
    expect(event("")).to be_valid
    expect(event("").web_page_url).to be_nil
  end

  it "ne demande plus de reconstruction du site" do
    expect(WebsiteRebuildJob).not_to receive(:request!)
    event("/evenements/concert").save!
  end

  it "sait si l'événement dure toute la journée" do
    midnight = Time.zone.parse("2026-09-18 00:00")
    expect(Event.new(starts_at: midnight, ends_at: midnight + 3.hours)).not_to be_all_day
    expect(Event.new(starts_at: midnight, ends_at: midnight + 1.day)).to be_all_day
  end
end
