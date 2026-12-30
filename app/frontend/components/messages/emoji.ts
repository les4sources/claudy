// Les emojis proposés, avec les mots français qui les retrouvent (sans accents).
export const EMOJI: Record<string, string> = {
  'Souvent utilisés': '👍 pouce oui|❤️ coeur amour|😂 rire larmes|🙏 merci|🎉 fete bravo|✅ fait ok|👀 regarde vu|🔥 feu|😍 adore|🙌 bravo mains|💪 force|🤔 reflechir',
  Visages: '😀 sourire|😄 joie|😅 sueur gene|🤣 rire|😊 content|😇 ange|🙂 sourire|😉 clin oeil|😋 miam|😎 lunettes|🥰 amour|😘 bisou|🤗 calin|🤩 etoiles|🥳 fete|😏 malin|😌 calme|😴 dormir|🥱 fatigue|😐 neutre|🙄 yeux ciel|😬 oups|😮 surprise|😢 triste|😭 pleurer|😤 agace|😡 colere|🤯 explose|🥶 froid|🥵 chaud|🤒 malade|🤧 rhume|🤫 chut|🫠 fondre|🫡 salut|🤷 sais pas',
  Gestes: '👋 salut bonjour|👌 parfait|✌️ paix|🤞 croise doigts|🤝 accord main|👏 applaudir|👎 pouce non|👆 haut|👇 bas|👉 droite|👈 gauche|✍️ ecrire|🫶 coeur mains|💃 danse|🧑‍🌾 jardinier|🧑‍🍳 cuisinier',
  'Nature et animaux': '🫏 ane|🐴 cheval|🐔 poule|🐣 poussin|🦆 canard|🦉 chouette hibou|🐸 grenouille|🐝 abeille|🦋 papillon|🐛 chenille|🐌 escargot|🐑 mouton|🐐 chevre|🐕 chien|🐈 chat|🌱 pousse semis|🌳 arbre|🌲 sapin|🌿 herbe|🍀 trefle|🍄 champignon|🌻 tournesol|🌸 fleur|🍂 automne|❄️ neige|☀️ soleil|🌧️ pluie|🌈 arc ciel|💧 eau goutte|🌙 lune',
  'À table': '🍎 pomme|🍐 poire|🍓 fraise|🍅 tomate|🥕 carotte|🎃 potiron courge|🥬 salade|🥔 patate|🍞 pain|🧀 fromage|🥚 oeuf|🍕 pizza|🥗 salade|🍲 soupe|🍝 pates|🥧 tarte|🎂 gateau|🍪 biscuit|☕ cafe|🍵 tisane the|🍺 biere|🍷 vin|🥂 sante',
  Objets: '🏡 maison gite|🛏️ lit|🔑 cle|🚪 porte|🔧 outil|🔨 marteau|🪵 bois|🪣 seau|🧺 lessive panier|🧹 balai|📦 colis|📅 calendrier date|📌 epingle|📎 trombone|📷 photo|📸 photo flash|🎬 video film|🎵 musique|🎁 cadeau|💡 idee|⏰ heure reveil|💶 euro argent|📞 telephone|💻 ordinateur|🚗 voiture|🚐 van|🚲 velo|♻️ recycler',
  Symboles: '💚 coeur vert|💛 coeur jaune|💙 coeur bleu|💯 cent|⭐ etoile|✨ brille|⚠️ attention|❌ non croix|❓ question|❗ important|➕ plus|➡️ fleche|🆗 ok|🆕 nouveau|🚀 fusee|🏁 fini',
}

export type Emoji = [emoji: string, words: string]

export const emojisOf = (group: string): Emoji[] =>
  EMOJI[group].split('|').map((entry) => {
    const space = entry.indexOf(' ')
    return [entry.slice(0, space), entry.slice(space + 1)]
  })

// Tous, une seule fois chacun.
export const ALL_EMOJI: Emoji[] = [...new Map(Object.keys(EMOJI).flatMap(emojisOf)).entries()]

export const QUICK = ['✅', '👀', '🙌']
export const QUICK_TOUCH = ['👍', '❤️', '😂', '🙏', '✅', '👀']
