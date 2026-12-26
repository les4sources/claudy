# La personne telle que les écrans React l'attendent (`AvatarPerson`) : sa
# photo, sinon ses initiales sur une teinte. Même calcul que
# `InterfaceHelper#ui_avatar`, pour que l'avatar soit le même partout.
module AvatarProps
  TONES = %w[o g b y sand].freeze

  def self.for(human, name: nil, tone: nil)
    name = (name || human&.name).to_s
    {
      name: name,
      initials: name.split(/[\s-]+/).first(2).map { |part| part[0] }.join.upcase.presence || "?",
      tone: tone || TONES[name.sum % TONES.size],
      photo_url: (human.photo_url(:thumb) if human.respond_to?(:photo?) && human.photo?)
    }
  end
end
