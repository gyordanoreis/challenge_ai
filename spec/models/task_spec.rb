require "rails_helper"

RSpec.describe Task, type: :model do
  let(:user) { User.create!(email: "t@example.com", password: "password123", password_confirmation: "password123") }

  def build_task(attrs = {})
    described_class.new(
      {
        user: user,
        title: "Title",
        description: "Description",
        status: :todo,
        due_date: 2.days.from_now
      }.merge(attrs)
    )
  end

  describe "validations" do
    it "requires title" do
      task = build_task(title: "")
      expect(task).not_to be_valid
    end

    it "requires description" do
      task = build_task(description: "")
      expect(task).not_to be_valid
    end

    it "requires due_date" do
      task = build_task(due_date: nil)
      expect(task).not_to be_valid
    end

    it "requires user" do
      task = build_task(user: nil)
      expect(task).not_to be_valid
    end
  end

  describe "due_date after creation" do
    it "rejects due_date on or before now for new records" do
      travel_to Time.zone.parse("2026-04-12 12:00:00") do
        task = build_task(due_date: Time.zone.parse("2026-04-12 11:59:59"))
        expect(task).not_to be_valid
        expect(task.errors[:due_date]).to be_present
      end
    end

    it "accepts due_date strictly after now for new records" do
      travel_to Time.zone.parse("2026-04-12 12:00:00") do
        task = build_task(due_date: Time.zone.parse("2026-04-12 12:00:01"))
        expect(task).to be_valid
      end
    end

    it "rejects due_date on or before created_at when updating" do
      travel_to Time.zone.parse("2026-04-12 12:00:00") do
        task = build_task(due_date: 1.day.from_now)
        task.save!
        created = task.created_at

        task.due_date = created
        expect(task).not_to be_valid

        task.due_date = created + 1.second
        expect(task).to be_valid
      end
    end
  end

  describe "#late_days" do
    it "returns 0 when due_date is today" do
      travel_to Time.zone.parse("2026-04-12 12:00:00") do
        task = build_task(due_date: Time.zone.parse("2026-04-12 09:00:00"))
        expect(task.late_days).to eq(0)
      end
    end

    it "returns 0 when due_date is in the future" do
      travel_to Time.zone.parse("2026-04-12 12:00:00") do
        task = build_task(due_date: Time.zone.parse("2026-04-13 00:00:00"))
        expect(task.late_days).to eq(0)
      end
    end

    it "returns full calendar days overdue after the due date" do
      travel_to Time.zone.parse("2026-04-14 12:00:00") do
        task = build_task(due_date: Time.zone.parse("2026-04-12 12:00:00"))
        expect(task.late_days).to eq(2)
      end
    end
  end

  describe "enum" do
    it "defaults to todo" do
      travel_to Time.zone.parse("2026-04-12 12:00:00") do
        task = described_class.create!(user: user, title: "T", description: "D", due_date: 1.day.from_now)
        expect(task).to be_todo
      end
    end
  end
end
