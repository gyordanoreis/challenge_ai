---
name: Rails API Task Spec
overview: A product specification for a greenfield Rails 8 API-only application on PostgreSQL with `User` (bcrypt), `Task` CRUD (enum, validations, user-supplied `due_date` with “after creation” rule, computed `late_days`), Jbuilder JSON responses, and RSpec coverage—plus concrete file-level deliverables and implementation ordering.
todos:
  - id: bootstrap-api
    content: Run `rails new` with `--api --database=postgresql`, add `jbuilder` + `rspec-rails`, run `rspec:install`; configure Postgres (`config/database.yml`, env) and `bin/rails db:create` (optional `.env.sample` for `DATABASE_URL` / credentials—no task due-date offset).
    status: in_progress
  - id: user-auth
    content: Add `create_users` migration (email unique, password_digest), User model (`has_secure_password`, validations), session/registration controllers + Authentication concern (JSON, no `render json:` for bodies).
    status: pending
  - id: task-domain
    content: Add `create_tasks` migration (title, description, status integer default 0, due_date, user references), Task model (enum, presence validations, custom validation—`due_date` strictly after creation reference; `late_days` instance method; no default due_date callback).
    status: pending
  - id: tasks-api-jbuilder
    content: Implement `TasksController` scoped to `current_user`, Jbuilder partial + index/show (+ shared errors), routes, no stray `render json:` for entity payloads.
    status: pending
  - id: rspec
    content: Write `spec/models/user_spec`, `spec/models/task_spec` (validations + due_date-after-creation rule + `late_days`), `spec/requests/tasks_spec` for CRUD + auth cases; use `travel_to` where time matters.
    status: pending
isProject: false
---

# Rails 8 API: User authentication and Task resource — specification

## Scope and assumptions

- **Greenfield**: The workspace currently has no application code; this spec assumes `rails new` with `--api` and **PostgreSQL** as the primary database adapter (`--database=postgresql`).
- **Task ownership**: All `Task` records belong to a `User` (`belongs_to :user`). API endpoints operate in the context of the signed-in user (`current_user.tasks`), unless you explicitly want public tasks (this spec does **not**).
- **Authentication transport**: Not specified in your brief. This spec assumes **cookie-backed sessions** compatible with Rails’ conventional `has_secure_password` flow (JSON `create`/`destroy` on sessions, no HTML redirects). Clients must send cookies (`credentials: 'include'` from browsers, or cookie jar from non-browser clients). If you need **Bearer JWT** instead, that is a separate follow-up (different session store and response shape).

## 1. Application bootstrap

- Create the app with Rails 8 defaults in **API-only** mode using **PostgreSQL**:
  - `rails new . --api --database=postgresql`
  - Rails includes the `pg` gem and generates `[config/database.yml](config/database.yml)` with `adapter: postgresql` for `development`, `test`, and `production`.
- **PostgreSQL runtime**: Run a local Postgres instance (or Docker) reachable from the host; create databases with `bin/rails db:create` (after setting usernames/passwords or `DATABASE_URL` as needed).
- **Gemfile additions** (API mode often omits Jbuilder by default):
  - `gem "jbuilder"` for JSON view templates.
  - `gem "rspec-rails", group: [:development, :test]` (and run `rails generate rspec:install`).
- **Testing stack**: RSpec for model and request specs; use `rails_helper` / `spec_helper` as generated. FactoryBot is optional; this spec can use minimal `User.create!(...)` / attribute hashes in examples to avoid extra gems. **Test DB** uses the `test` entry in `config/database.yml` (or `DATABASE_URL`); ensure Postgres is available when running `bin/rspec`.
- **Environment files**: No task-specific env var is required for `due_date` (it is client-supplied). Document Postgres connection settings in optional `[.env.sample](.env.sample)` (e.g. `DATABASE_URL=postgres://user:pass@localhost:5432/app_development` or per-environment vars); optional `dotenv-rails` for local loading.

## 2. Data model

### 2.1 `users` table


| Column            | Type                                      | Notes                                                  |
| ----------------- | ----------------------------------------- | ------------------------------------------------------ |
| `email`           | `string`, `null: false`, **unique index** | Normalized (downcase/strip) in model before validation |
| `password_digest` | `string`, `null: false`                   | Required by `has_secure_password`                      |
| timestamps        |                                           | Rails default                                          |


**Model**: `[app/models/user.rb](app/models/user.rb)`

- `has_secure_password`
- **Validations**: `email` presence and uniqueness (case-insensitive uniqueness recommended via normalization or `case_sensitive: false` with DB collation caveat).
- **Authenticable**: In Rails terms, expose `User.authenticate_by(email:, password:)` (Rails 7.1+) for safe lookup + bcrypt check; use this in the session create action. Optionally add a small `[app/controllers/concerns/authentication.rb](app/controllers/concerns/authentication.rb)` (or equivalent) with `before_action :require_authentication`, `resume_session`, `start_new_session_for`, `terminate_session`—mirroring the Rails 8 authentication pattern but returning **JSON** instead of redirects.

> **Naming note**: Rails 8’s built-in generator uses `email_address`. Your spec says `**email`**—keep `email` for alignment with your requirements.

### 2.2 `tasks` table


| Column        | Type                                         | Notes                               |
| ------------- | -------------------------------------------- | ----------------------------------- |
| `title`       | `string`, `null: false`                      |                                     |
| `description` | `text`, `null: false`                        |                                     |
| `status`      | `integer`, `null: false`, **default: 0**     | Backed by enum                      |
| `due_date`    | `datetime`, `null: false`                    | Required; supplied via API (see §3)   |
| `user_id`     | `references`, `null: false`, **foreign key** | `belongs_to :user`                  |
| timestamps    |                                              |                                     |


**Indexes**: `index_tasks_on_user_id`; consider composite index `(user_id, status)` if you expect filtering by status per user at scale (optional).

## 3. Task domain logic

### 3.1 Enum

In `[app/models/task.rb](app/models/task.rb)`:

```ruby
enum :status, { todo: 0, doing: 1, completed: 2 }, default: :todo
```

(Rails 8 prefers the `enum :status, { ... }` form.)

### 3.2 Validations (per your checklist)

- `validates :title, :description, :status, :due_date, :user, presence: true`

Because `status` has a DB default and enum default, presence still passes once the record is initialized; ensure **API params** cannot omit `status` in a way that violates your API contract—either require `status` in strong params or document that omitted status defaults to `todo` (recommended: allow omit on create, set default in model).

### 3.3 `due_date`: user input only (no default callback)

- **No callback** assigns `due_date`. Clients must send `due_date` on `create` (and on `update` if changing it).
- **Chronology validation**: `due_date` must be **strictly after** the task’s **creation** instant:
  - **New record** (`new_record?`): compare against **`Time.zone.now`** (or `Time.current`) inside validation so “create time” is well-defined before `created_at` exists.
  - **Persisted record** (including re-validation on `update`): compare against **`created_at`** so the rule stays: deadline is always after the row’s creation timestamp.

Implement with `validate :due_date_after_creation` (or `validates_comparison_of :due_date, greater_than: ...` with a proc—custom method is clearer when the reference switches between `Time.zone.now` and `created_at`). Use strict comparison (`>`), not `>=`, unless you explicitly want equality allowed.

### 3.4 `late_days` (computed, not a DB column)

Add an instance method **`#late_days`** on `[app/models/task.rb](app/models/task.rb)`:

- **Return type**: non-negative `Integer`.
- **Semantics**: whole **calendar days** overdue relative to **`Time.zone.today`** and the **calendar date** of `due_date` (use `due_date.in_time_zone.to_date` so `due_date` respects the app time zone).
- **Formula**: `[(Time.zone.today - due_date.in_time_zone.to_date).to_i, 0].max` (equivalently: `0` when today is on or before the due **date**; otherwise the difference in days).
- **Status**: **Status-agnostic** by default (`todo` / `doing` / `completed` all use the same rule). If you later want “not late when completed,” treat that as a follow-up change to this method.
- **Invalid / missing `due_date`**: not expected on persisted valid records; if `#late_days` is ever called on an invalid object, returning `0` or raising is acceptable—prefer **`0`** or guard with `return 0 unless due_date` to keep callers simple.

Expose **`late_days`** in the task Jbuilder partial (see §5) so clients receive it on `index` / `show` without a migration.

## 4. HTTP API surface

### 4.1 Routing

In `[config/routes.rb](config/routes.rb)`, a minimal shape:

- `resource :session, only: [:create, :destroy]` (or plural `sessions`—pick one convention).
- `resources :registrations, only: [:create]` (if you want self-serve signup).
- `resources :tasks` nested or top-level with implicit scoping in controller:
Example: `resources :tasks` at root, with controller using `current_user.tasks`.

### 4.2 Controllers

- `[app/controllers/application_controller.rb](app/controllers/application_controller.rb)`: include authentication concern; disable forgery protection as appropriate for API cookie usage (Rails API mode defaults); set `respond_to :json` if useful.
- `[app/controllers/tasks_controller.rb](app/controllers/tasks_controller.rb)`: standard REST (`index`, `show`, `create`, `update`, `destroy`) with `load_and_authorize`-style scoping: `current_user.tasks.find(params[:id])` for member actions.
- **Rendering rule**: **No** `render json: ...` for successful or error bodies—use Jbuilder (see §5). For `destroy`, `head :no_content` is acceptable with no body (not a `render json:` case).

### 4.3 Strong parameters

- Permit `title`, `description`, `status`, `due_date` (as needed), never `user_id` from the client—assign `user: current_user` in `create`.

## 5. Jbuilder responses

Add templates under `[app/views/tasks/](app/views/tasks/)` and shared errors:

- `[app/views/tasks/_task.json.jbuilder](app/views/tasks/_task.json.jbuilder)`: partial for one task (`id`, `title`, `description`, `status`, `due_date`, `late_days` from `task.late_days`, `user_id`, timestamps as needed).
- `[app/views/tasks/index.json.jbuilder](app/views/tasks/index.json.jbuilder)`: `json.array! @tasks, partial: "tasks/task", as: :task` (or equivalent).
- `[app/views/tasks/show.json.jbuilder](app/views/tasks/show.json.jbuilder)`: `json.partial! "tasks/task", task: @task`.
- **Errors**: `[app/views/shared/_errors.json.jbuilder](app/views/shared/_errors.json.jbuilder)` (or `shared/errors.json.jbuilder`) consuming `@record.errors` for `422 Unprocessable Entity` on `create`/`update`.

Authentication endpoints should also use Jbuilder for consistency, e.g. `[app/views/sessions/show.json.jbuilder](app/views/sessions/show.json.jbuilder)` returning user identifiers (avoid exposing password fields).

## 6. Security and correctness

- **Passwords**: Never log or return `password` / `password_confirmation` in JSON.
- **Mass assignment**: Do not permit `password_digest`.
- **Brute force**: Out of scope for MVP; note rate limiting (Rack::Attack) as a hardening follow-up.
- **CORS**: If a browser SPA consumes the API, configure `[rack-cors](https://github.com/cyu/rack-cors)` with credentials and explicit origins—document in deployment notes.

## 7. Testing (RSpec)

### 7.1 Model specs

- `[spec/models/user_spec.rb](spec/models/user_spec.rb)`: email presence/uniqueness, password presence (via `has_secure_password` behavior), successful `authenticate` / failed login.
- `[spec/models/task_spec.rb](spec/models/task_spec.rb)`:
  - Presence validations for all required attributes (`build` / `valid?` / `create!` with explicit attributes).
  - Enum: allowed values / predicates (`todo?`, etc.) if you want extra coverage.
  - **`due_date` after creation**: use `travel_to` for a fixed “now”; assert invalid when `due_date` is not strictly after the reference (`<= Time.zone.now` on new records; on persisted records assert invalid when `due_date <= created_at`). Assert valid when `due_date` is sufficiently in the future.
  - **`#late_days`**: with `travel_to`, set `due_date` to yesterday / today / tomorrow (in zone) and assert `0`, `1`, etc. as appropriate per §3.4; optionally assert JSON includes `late_days` in a request spec for `show`/`index`.

### 7.2 Request specs

- `[spec/requests/tasks_spec.rb](spec/requests/tasks_spec.rb)`: full CRUD:
  - **Setup**: sign in helper that posts to session create and persists cookies in the Rack test session (`post sessions_path, params: ..., as: :json` then reuse session for subsequent requests—exact helper depends on session cookie name).
  - **Cases**: unauthorized `401`/`403` when not signed in; authorized `index`/`show`/`create`/`update`/`destroy` with a valid client-supplied `due_date`; `422` with Jbuilder error payload when `due_date` is missing or not strictly after creation time; ensure a user cannot access another user’s task ID (`404` or `403`—pick one policy and assert).
- Optional `[spec/requests/registrations_spec.rb](spec/requests/registrations_spec.rb)` / `[spec/requests/sessions_spec.rb](spec/requests/sessions_spec.rb)` if those controllers exist.

### 7.3 Test environment configuration

- No env offset for tasks; use `travel_to` / freeze time in examples that depend on “now” vs `due_date`.
- **PostgreSQL for tests**: CI and local runs need a `test` database (see `config/database.yml`); use `bin/rails db:test:prepare` (or `db:create db:migrate` in test) so migrations apply before RSpec.

## 8. Deliverables checklist (artifacts you asked for)


| Artifact                                                         | Purpose                              |
| ---------------------------------------------------------------- | ------------------------------------ |
| `[config/database.yml](config/database.yml)`                     | PostgreSQL adapter and env-driven URLs (Rails default for `--database=postgresql`) |
| Migration: `create_users`                                        | Schema for authentication            |
| Migration: `create_tasks`                                        | Schema for tasks + FK                |
| `[app/models/user.rb](app/models/user.rb)`                       | `has_secure_password`, validations   |
| `[app/models/task.rb](app/models/task.rb)`                       | Enum, validations, `due_date` chronology validation, `#late_days` |
| Controllers: `TasksController`, session/registration controllers | REST + auth                          |
| Jbuilder views under `app/views/tasks/` and `app/views/shared/`  | JSON responses                       |
| `[config/routes.rb](config/routes.rb)`                           | Wired endpoints                      |
| RSpec files under `spec/models` and `spec/requests`              | Coverage per §7                      |
| `[.env.sample](.env.sample)`                                     | Optional; Postgres `DATABASE_URL` / connection vars recommended for local and CI |


## 9. Optional diagram (request flow)

```mermaid
sequenceDiagram
  participant Client
  participant SessionsController
  participant TasksController
  participant TaskModel
  Client->>SessionsController: POST /session with email_password
  SessionsController-->>Client: SetCookie and JSON user
  Client->>TasksController: GET /tasks with session cookie
  TasksController->>TasksController: authenticate
  TasksController->>TaskModel: current_user.tasks
  TaskModel-->>TasksController: records
  TasksController-->>Client: index.json.jbuilder
```



## 10. Implementation order (recommended)

1. `rails new` with `--api --database=postgresql`, configure gems (Jbuilder, RSpec), Postgres, and `db:create` / migrations.
2. Users migration + model + minimal session/sign-in path (concern + routes).
3. Tasks migration + model (enum, validations, user-supplied `due_date` + “after creation” validation, `#late_days`—no callback).
4. `TasksController` + Jbuilder views + routes.
5. RSpec model specs, then request specs (including auth setup helper).

