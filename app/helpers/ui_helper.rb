# coding: utf-8
module UiHelper
  def button_label_with_icon(label, icon, options = {})
    out = ActiveSupport::SafeBuffer.new
    if options[:right]
      out << content_tag(:span, label, class: "mr-2") if !label.nil?
      out << content_tag(:svg, render("layouts/icons/paths/#{icon}"), class: "-mr-1 w-5 h-5 #{options[:icon_class]}", stroke: "currentColor", "stroke-width": "1.5", viewBox: "0 0 24 24", xmlns: "http://www.w3.org/2000/svg", "aria-hidden": "true")
    else
      out << content_tag(:svg, render("layouts/icons/paths/#{icon}"), class: "-ml-1 w-5 h-5 #{options[:icon_class]}", stroke: "currentColor", "stroke-width": "1.5", viewBox: "0 0 24 24", xmlns: "http://www.w3.org/2000/svg", "aria-hidden": "true")
      out << content_tag(:span, label, class: "ml-2") if !label.nil?
    end
    out
  end
end
