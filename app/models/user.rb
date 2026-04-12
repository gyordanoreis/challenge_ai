class User < ApplicationRecord
  has_secure_password

  has_many :sessions, dependent: :destroy
  has_many :tasks, dependent: :destroy

  before_validation :normalize_email

  validates :email, presence: true, uniqueness: { case_sensitive: false }
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true

  private

  def normalize_email
    self.email = email.to_s.downcase.strip
  end
end
