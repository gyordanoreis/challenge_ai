class RegistrationsController < ApplicationController
  def create
    @user = User.new(registration_params)
    if @user.save
      start_session(@user)
      render "users/show", status: :created, formats: :json
    else
      @record = @user
      render "shared/errors", status: :unprocessable_entity, formats: :json
    end
  end

  private

  def registration_params
    params.require(:user).permit(:email, :password, :password_confirmation)
  end
end
