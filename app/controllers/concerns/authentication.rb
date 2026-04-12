module Authentication
  extend ActiveSupport::Concern

  private

  def authenticate
    resume_session
    return if current_user

    render_unauthorized
  end

  def resume_session
    return unless (sid = cookies.signed[:session_id])

    @current_session = Session.find_by(id: sid)
    @current_user = @current_session&.user
  end

  def current_user
    @current_user
  end

  def start_session(user)
    session = user.sessions.create!
    cookies.signed[:session_id] = { value: session.id, httponly: true, same_site: :lax }
  end

  def terminate_session
    if (sid = cookies.signed[:session_id])
      Session.find_by(id: sid)&.destroy
    end
    cookies.delete(:session_id)
  end

  def render_unauthorized
    @message = "Unauthorized"
    render "shared/unauthorized", status: :unauthorized, formats: :json
  end
end
