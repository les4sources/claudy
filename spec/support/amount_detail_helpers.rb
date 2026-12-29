# Lire le détail d'un montant comme la fenêtre d'`Amount` : ses lignes font le
# montant, et chaque ligne qui s'ouvre fait à son tour le sien.
module AmountDetailHelpers
  def detail_of(source)
    return source unless source.is_a?(String)

    (@details_read ||= {})[source] ||= begin
      get source, headers: { "Accept" => "application/json" }
      expect(response).to have_http_status(:ok), "#{source} : #{response.status}"
      JSON.parse(response.body).fetch("detail")
    end
  end

  def expect_detail(source, cents, path = [])
    return if cents.zero?

    expect(source).to be_present, "Rien à ouvrir derrière #{cents} (#{path.join(' › ')})"
    detail = detail_of(source)
    path += [detail["title"]]
    total = detail["rows"].sum { |row| row["cents"] }
    expect(total).to eq(cents), "#{path.join(' › ')} : #{total} au lieu de #{cents} (#{source})"
    detail["rows"].each { |row| expect_detail(row["detail"], row["minus"] ? -row["cents"] : row["cents"], path + [row["label"]]) if row["detail"] }
    detail
  end
end
