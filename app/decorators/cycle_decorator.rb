class CycleDecorator < ApplicationDecorator
  delegate_all

  # Premier et dernier jour compris : du 26 janvier au 8 mars, « 6 sem. ».
  def duration_in_weeks
    weeks, days = ((object.end_date - object.start_date).to_i + 1).divmod(7)
    [("#{weeks} sem." if weeks.positive?), ("#{days} j." if days.positive?)].compact.join(" ")
  end
end
