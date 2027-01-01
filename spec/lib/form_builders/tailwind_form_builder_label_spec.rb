require "rails_helper"

RSpec.describe FormBuilders::TailwindFormBuilder, type: :helper do
  it "rend le texte et les attributs d'un libellé, chacun à sa place" do
    html = helper.form_with(url: "/x", scope: :customer, builder: described_class) do |f|
      f.label(:email, "Ton adresse", data: { role: "aide" })
    end

    expect(html).to match(%r{<label [^>]*data-role="aide"[^>]*>Ton adresse</label>})
    expect(html).to include("text-gray-700")
  end
end
