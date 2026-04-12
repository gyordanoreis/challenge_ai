# README

First step: used this prompt in Cursor Plan 


```
Initial Prompt

Gen a spec for this

Context: I am building a Ruby on Rails 8 API-only application.

Objective: Generate a full scaffold for a Task resource and set up the User authentication.

Technical Specifications:

User Model: Create a User model with email and password_digest using has_secure_password. Ensure it is authenticable.

Task Scaffold: Generate an API scaffold for Task with the following fields:

title: string

description: text

status: integer (to be used as an enum)

due_date: datetime

user: references

Logic & Validations:

Enums: Define status as an enum: { todo: 0, doing: 1, completed: 2 }.

Validations: All fields must have presence: true validations.

Callbacks: On create, automatically set the due_date. Calculate this by adding a number of days to the current date. The number of days must be fetched from an environment variable named TASK_DUE_DATE_OFFSET.

Responses: Use Jbuilder templates for all API responses instead of the default render json:.

Testing: Use RSpec for all tests. Generate request specs for the CRUD operations and model specs for validations and the due_date logic.

Constraint Checklist:

Use Rails 8 defaults.

Ensure the project is configured for --api mode.

Provide the migration files, models, controllers, and Jbuilder views.

Include a sample .env entry for the offset.
```

Then I made changes to the generated plan by Cursor in [plan.md](plan.md).

These were the changes made:

```
Altered description presence requirement
Removed due_date constraint to be a user input
Add validation to due_date being posterior to Task creation
Add late_days method to Task
Changed plan to use postgres instead
Add security review step
```

After it took the shape I wanted, I hit the Build on the plan, the output is this entire project.
