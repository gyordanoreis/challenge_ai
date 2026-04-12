require "rails_helper"

RSpec.describe "Tasks", type: :request do
  let(:password) { "password123" }
  let(:user) { User.create!(email: "tasks@example.com", password: password, password_confirmation: password) }

  def valid_task_payload(due_date: 1.day.from_now)
    {
      task: {
        title: "My task",
        description: "Details",
        status: "todo",
        due_date: due_date.iso8601(3)
      }
    }
  end

  describe "GET /tasks" do
    it "returns 401 when not signed in" do
      get tasks_path, headers: { "Accept" => "application/json" }
      expect(response).to have_http_status(:unauthorized)
    end

    it "returns tasks for the signed-in user" do
      travel_to Time.zone.parse("2026-04-12 12:00:00") do
        user.tasks.create!(title: "A", description: "B", due_date: 1.day.from_now)
      end

      sign_in_as(user)
      get tasks_path, headers: { "Accept" => "application/json" }

      expect(response).to have_http_status(:ok)
      json = response.parsed_body
      expect(json).to be_an(Array)
      expect(json.first["title"]).to eq("A")
      expect(json.first).to have_key("late_days")
    end
  end

  describe "POST /tasks" do
    before { sign_in_as(user) }

    it "returns 422 when due_date is missing" do
      travel_to Time.zone.parse("2026-04-12 12:00:00") do
        post tasks_path,
          params: { task: { title: "T", description: "D", status: "todo" } },
          as: :json
      end

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body).to have_key("errors")
    end

    it "returns 422 when due_date is not after creation" do
      travel_to Time.zone.parse("2026-04-12 12:00:00") do
        post tasks_path,
          params: {
            task: {
              title: "T",
              description: "D",
              status: "todo",
              due_date: Time.zone.parse("2026-04-12 11:00:00").iso8601(3)
            }
          },
          as: :json
      end

      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "creates a task and returns late_days" do
      travel_to Time.zone.parse("2026-04-12 12:00:00") do
        post tasks_path, params: valid_task_payload, as: :json
      end

      expect(response).to have_http_status(:created)
      json = response.parsed_body
      expect(json["title"]).to eq("My task")
      expect(json["late_days"]).to eq(0)
    end
  end

  describe "GET /tasks/:id" do
    let!(:task) do
      travel_to Time.zone.parse("2026-04-12 12:00:00") do
        user.tasks.create!(title: "One", description: "D", due_date: 1.day.from_now)
      end
    end

    it "returns 401 when not signed in" do
      get task_path(task), headers: { "Accept" => "application/json" }
      expect(response).to have_http_status(:unauthorized)
    end

    it "returns the task when owned" do
      sign_in_as(user)
      get task_path(task), headers: { "Accept" => "application/json" }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["id"]).to eq(task.id)
    end

    it "returns 404 for another user's task" do
      other = User.create!(email: "other@example.com", password: password, password_confirmation: password)
      other_task = travel_to(Time.zone.parse("2026-04-12 12:00:00")) do
        other.tasks.create!(title: "X", description: "Y", due_date: 1.day.from_now)
      end

      sign_in_as(user)
      get task_path(other_task), headers: { "Accept" => "application/json" }
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "PATCH /tasks/:id" do
    let!(:task) do
      travel_to(Time.zone.parse("2026-04-12 12:00:00")) do
        user.tasks.create!(title: "One", description: "D", due_date: 2.days.from_now)
      end
    end

    before { sign_in_as(user) }

    it "updates the task" do
      patch task_path(task),
        params: { task: { title: "Updated", description: "D", status: "doing", due_date: task.due_date.iso8601(3) } },
        as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["title"]).to eq("Updated")
      expect(response.parsed_body["status"]).to eq("doing")
    end
  end

  describe "DELETE /tasks/:id" do
    let!(:task) do
      travel_to(Time.zone.parse("2026-04-12 12:00:00")) do
        user.tasks.create!(title: "One", description: "D", due_date: 1.day.from_now)
      end
    end

    before { sign_in_as(user) }

    it "destroys the task" do
      expect do
        delete task_path(task), headers: { "Accept" => "application/json" }
      end.to change(Task, :count).by(-1)

      expect(response).to have_http_status(:no_content)
    end
  end
end
