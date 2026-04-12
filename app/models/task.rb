class Task < ApplicationRecord
  belongs_to :user

  enum :status, { todo: 0, doing: 1, completed: 2 }, default: :todo

  validates :title, :description, :status, :due_date, :user, presence: true
  validate :due_date_after_creation

  def late_days
    return 0 unless due_date

    due_on = due_date.in_time_zone.to_date
    [(Time.zone.today - due_on).to_i, 0].max
  end

  private

  def due_date_after_creation
    return if due_date.blank?

    reference = new_record? ? Time.zone.now : created_at
    return if reference.blank?

    errors.add(:due_date, "must be after creation") if due_date <= reference
  end
end
