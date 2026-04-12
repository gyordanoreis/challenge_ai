class SessionsController < ApplicationController
  before_action :authenticate, only: :destroy

  def create
    user = User.authenticate_by(
      email: session_params[:email].to_s.strip.downcase,
      password: session_params[:password]
    )
    if user
      start_session(user)
      @user = user
      render "users/show", formats: :json
    else
      @message = "Invalid email or password"
      render "shared/invalid_credentials", status: :unauthorized, formats: :json
    end
  end

  def destroy
    terminate_session
    head :no_content
  end

  private

  def session_params
    params.permit(:email, :password)
  end
end
