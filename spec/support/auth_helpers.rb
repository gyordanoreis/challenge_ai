module AuthHelpers
  def sign_in_as(user, password: "password123")
    post session_path, params: { email: user.email, password: password }, as: :json
  end
end

RSpec.configure do |config|
  config.include AuthHelpers, type: :request
end
