class TaskDecorator < ApplicationDecorator
    delegate_all

    decorates_association :human

    def avatars
      buffer = ActiveSupport::SafeBuffer.new
      zindex = object.humans.count * 10 - 10
      object.humans.each do |human|
        buffer << h.image_tag(human.photo_url(:thumb), class: "relative z-#{zindex} inline-block h-8 w-8 rounded-full ring-2 ring-white")
        zindex = zindex - 10
      end
      html = h.content_tag(:div, buffer, class: "isolate flex -space-x-2 overflow-hidden")
      html.html_safe
    end

    def due_date
      l(object.due_date, format: :short) rescue "-"
    end
end
  