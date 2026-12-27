# Le formulaire d'un séjour (React) vu par les request specs : ce que la page
# reçoit (`Stays::FormProps`), ce qu'elle redemande à chaque changement
# (`Stays::FormLive`) et comment un refus lui revient.
#
# À inclure dans le `describe` qui s'en sert, marqué `inertia: true`.
module StayFormHelpers
  def form_of(stay, **params)
    get edit_stay_path(stay, **params)
    form
  end

  def new_form(**params)
    get new_stay_path(**params)
    form
  end

  def form
    expect(response).to have_http_status(:ok)
    inertia.props
  end

  def initial = form[:initial]
  def choices(name) = form[:options][name].map { |choice| choice["value"] }

  # La composition envoyée pendant la saisie : rien ne s'enregistre.
  def live_form(params, exclude: nil)
    post quote_stays_path, params: params.merge(exclude_stay_id: exclude).compact, as: :json
    expect(response).to have_http_status(:ok)
    response.parsed_body
  end

  def expect_refusal(message, on: "base")
    expect(response).to have_http_status(:redirect)
    follow_redirect!
    expect(form[:errors][on]).to include(message)
  end
end
