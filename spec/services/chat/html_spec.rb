require "rails_helper"

RSpec.describe Chat::Html do
  def clean(html) = described_class.clean(html, people: { 7 => "Malau" })

  it "garde ce que l'éditeur sait écrire, et sort le texte pour la recherche" do
    body = clean("<p>Pour <b>vendredi</b> :</p><ul><li><p>le pain</p></li><li><p>les <i>draps</i></p></li></ul><pre><code>2580A</code></pre>")

    expect(body.html).to eq("<p>Pour <strong>vendredi</strong> :</p><ul><li><p>le pain</p></li><li><p>les <em>draps</em></p></li></ul><pre><code>2580A</code></pre>")
    expect(body.text).to eq("Pour vendredi : le pain les draps 2580A")
  end

  it "retire scripts, attributs et adresses dangereuses" do
    body = clean(%q(<p onclick="x()">Lis <a href="javascript:alert(1)">ça</a> et <a href="https://les4sources.be/?a=1&b=2" onmouseover="x()">ceci</a></p><script>alert(1)</script><img src=x onerror=alert(1)>))

    expect(body.html).to eq(%(<p>Lis ça et <a href="https://les4sources.be/?a=1&amp;b=2" target="_blank" rel="noopener noreferrer nofollow">ceci</a></p>))
  end

  it "n'interprète pas une balise écrite comme du texte" do
    expect(clean("<p>&lt;script&gt;alert(1)&lt;/script&gt;</p>").html).to eq("<p>&lt;script&gt;alert(1)&lt;/script&gt;</p>")
  end

  it "relève les mentions et réécrit leur nom" do
    body = clean(%(<p><span data-u="7">@Le Directeur</span> et <span data-u="all">@canal</span>, <span data-u="99">@Inconnu</span></p>))

    expect(body.mentions).to eq([7])
    expect(body.mentions_all).to be(true)
    expect(body.html).to eq(%(<p><span class="mg-at" data-u="7">@Malau</span> et <span class="mg-at" data-u="all">@canal</span>, @Inconnu</p>))
  end

  it "ne garde rien d'un message vide, ni ses lignes blanches de fin" do
    expect(clean("<p></p><p><br></p>").html).to eq("")
    expect(clean("<p>Ok</p><p><br></p><p></p>").html).to eq("<p>Ok</p>")
  end
end
