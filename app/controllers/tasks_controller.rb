class TasksController < ApplicationController
  before_action :authenticate
  before_action :set_task, only: %i[show update destroy]

  def index
    @tasks = current_user.tasks.order(created_at: :desc)
  end

  def show
  end

  def create
    @task = current_user.tasks.build(task_params)
    if @task.save
      render :show, status: :created, formats: :json
    else
      @record = @task
      render "shared/errors", status: :unprocessable_entity, formats: :json
    end
  end

  def update
    if @task.update(task_params)
      render :show, formats: :json
    else
      @record = @task
      render "shared/errors", status: :unprocessable_entity, formats: :json
    end
  end

  def destroy
    @task.destroy
    head :no_content
  end

  private

  def set_task
    @task = current_user.tasks.find(params[:id])
  end

  def task_params
    params.require(:task).permit(:title, :description, :status, :due_date)
  end
end
