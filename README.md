# Indeed Candidate Pipeline

A Rails 8 web application that fetches candidates from the Indeed employer GraphQL API, stores them in a database, and provides a dashboard to browse and export them as CSV.

## What it does

- Fetches candidates from Indeed's employer GraphQL API with automatic pagination
- Runs a daily fetch automatically at 7am (via SolidQueue recurring jobs)
- Enriches candidate records with real emails extracted from resumes
- Displays candidates in a web dashboard with key fields: name, phone, email, job title, apply date, CV link
- Exports all candidates to CSV via a download button
- Exposes a JSON API endpoint for external integrations (`GET /api/candidates`)

## Tech stack

- **Ruby on Rails 8** — web framework
- **SQLite** — database (production data lives on a persistent volume)
- **SolidQueue** — background job processing and scheduled jobs (runs inside Puma via the `SOLID_QUEUE_IN_PUMA` env var)
- **Thruster** — HTTP caching/compression layer in front of Puma
- **Tailwind CSS + PicoCSS** — styling

---

## Local development setup

### Prerequisites

- Ruby 3.3.1 (use [rbenv](https://github.com/rbenv/rbenv) or [mise](https://mise.jdx.dev/))
- Bundler
- SQLite 3

### Steps

```bash
# Clone the repo
git clone https://github.com/Julittaes/generic-scraper-pipeline.git
cd generic-scraper-pipeline

# Install dependencies
bundle install

# Set up environment variables (see Environment variables section below)
cp .env.example .env
# then open .env and fill in the values

# Set up the database
bin/rails db:prepare

# Start the server (also starts SolidQueue in-process)
SOLID_QUEUE_IN_PUMA=true bin/rails server
```

Open http://localhost:3000.

> In development, jobs run via the async adapter (in-process, no separate worker needed).

---

## Environment variables

### Required — Indeed API credentials

The app fetches candidates using three values copied from a logged-in browser session on [employers.indeed.com](https://employers.indeed.com). Open DevTools → Network → any GraphQL request, and find these in the request headers:

| Variable | Where to find it |
|----------|-----------------|
| `INDEED_API_KEY` | `indeed-api-key` request header |
| `INDEED_CTK` | `indeed-ctk` request header |
| `INDEED_COOKIES` | `Cookie` request header (full string) |

These expire when the browser session expires. You will need to refresh them periodically.

### Optional — Indeed fetch range

| Variable | Default | Description |
|----------|---------|-------------|
| `INDEED_CREATED_AFTER_MS` | 1 year ago | Unix timestamp in milliseconds. Only candidates created after this date will be fetched on a force re-fetch. Incremental fetches use the latest `apply_date` already in the database. |

### Required — Rails

| Variable | Description |
|----------|-------------|
| `RAILS_MASTER_KEY` | Decrypts `config/credentials.yml.enc`. Value is in `config/master.key` (not committed — get it from a teammate or the current host's secrets). |

### Object storage (pick one or use local disk)

By default the app stores raw API response pages on local disk under `storage/scraped_objects/`. For production you should use GCS or S3 so data survives deploys.

**Google Cloud Storage:**

| Variable | Description |
|----------|-------------|
| `GOOGLE_GCS_BUCKET` | GCS bucket name |
| `GOOGLE_SERVICE_ACCOUNT_JSON` | Full service account JSON as a string (preferred for hosted envs) |
| `GOOGLE_APPLICATION_CREDENTIALS` | Path to service account JSON file (alternative) |

**AWS S3:**

| Variable | Description |
|----------|-------------|
| `SCRAPER_S3_BUCKET` | S3 bucket name |
| `AWS_REGION` | AWS region (default: `us-east-1`) |
| `AWS_ACCESS_KEY_ID` | AWS access key |
| `AWS_SECRET_ACCESS_KEY` | AWS secret key |

---

## Deploying to Fly.io

### First-time setup

```bash
# Install flyctl: https://fly.io/docs/hands-on/install-flyctl/
fly auth login

# Create the app (only needed once)
fly apps create your-app-name

# Create a persistent volume for SQLite
fly volumes create sqlite_data --size 3 --region iad

# Update fly.toml: set app = "your-app-name"

# Set secrets
fly secrets set \
  RAILS_MASTER_KEY=<value from config/master.key> \
  INDEED_API_KEY=... \
  INDEED_CTK=... \
  INDEED_COOKIES=...

# Optional: object storage
fly secrets set \
  GOOGLE_GCS_BUCKET=... \
  GOOGLE_SERVICE_ACCOUNT_JSON='{"type":"service_account",...}'

# Deploy
fly deploy
```

### Subsequent deploys

```bash
fly deploy
```

### Viewing logs

```bash
fly logs
```

### Updating Indeed credentials

When the browser session expires, update the secrets and redeploy:

```bash
fly secrets set \
  INDEED_API_KEY=... \
  INDEED_CTK=... \
  INDEED_COOKIES=...

fly deploy
```

---

## Deploying to other hosts (general Docker)

The app ships with a `Dockerfile` for production. Any host that runs Docker containers will work (Railway, Render, Heroku, a VPS, etc.).

### What the host needs to provide

1. **Persistent storage** — mount a volume at `/rails/storage` so the SQLite databases survive restarts/deploys. Without this all data is lost on every deploy.
2. **Environment variables** — set all secrets listed above via the host's secrets/env UI.
3. **Single machine** — SQLite does not support multiple concurrent writers; run exactly one instance.

### Build and run manually

```bash
docker build -t indeed-pipeline .
docker run -d \
  -p 8080:8080 \
  -v /your/persistent/path:/rails/storage \
  -e RAILS_MASTER_KEY=... \
  -e INDEED_API_KEY=... \
  -e INDEED_CTK=... \
  -e INDEED_COOKIES=... \
  -e SOLID_QUEUE_IN_PUMA=true \
  indeed-pipeline
```

### Release command

Before the app starts, Rails runs `bin/rails db:prepare` (creates/migrates the database). Most hosts support a "release command" — set it to `bin/rails db:prepare`.

---

## Scheduled jobs

The following jobs run automatically in production (configured in `config/recurring.yml`):

| Job | Schedule | Description |
|-----|----------|-------------|
| `FetchIndeedCandidatesJob` | Every day at 7am | Fetches new candidates from Indeed incrementally (only candidates newer than the latest `apply_date` in the database) |
| `SolidQueue::Job.clear_finished_in_batches` | Every hour at :12 | Cleans up finished job records from the queue database |

You can also trigger a manual fetch or force a full re-fetch from the dashboard.

---

## API

### `GET /api/candidates`

Returns a paginated list of candidates as JSON.

**Query parameters:**

| Parameter | Default | Max | Description |
|-----------|---------|-----|-------------|
| `limit` | 100 | 1000 | Number of records to return |
| `offset` | 0 | — | Number of records to skip |

**Example response:**

```json
{
  "total": 423,
  "limit": 100,
  "offset": 0,
  "candidates": [
    {
      "external_id": "abc-123",
      "display_name": "Jane Smith",
      "phone": "+1 555 000 0000",
      "email": "jane@example.com",
      "job_title": "Software Engineer",
      "company": "Acme Corp",
      "apply_date": "2026-05-01T00:00:00Z",
      "resume_url": "https://..."
    }
  ]
}
```
