# frozen_string_literal: true

# Use in-process async adapter so `rails s` runs fetch/parse jobs without Solid Queue workers.
Rails.application.config.after_initialize do
  next unless Rails.env.development?

  Rails.application.config.active_job.queue_adapter = :async
end
