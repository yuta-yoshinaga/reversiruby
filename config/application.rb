require_relative 'boot'

require 'rails'
# Active Storage, Action Mailbox and Action Text are unused and would need their own setup.
%w[
  action_controller/railtie
  action_view/railtie
  rails/test_unit/railtie
].each { |railtie| require railtie }

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Reversiruby
  class Application < Rails::Application
    # Files in public/ do not get the default headers of Rails, so each environment also adds these to
    # public_file_server.headers. Rack wants the names in lower case.
    PROTECTION_HEADERS = { 'x-content-type-options' => 'nosniff', 'referrer-policy' => 'same-origin' }.freeze

    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1
    config.action_dispatch.default_headers =
      config.action_dispatch.default_headers.transform_keys(&:downcase).merge(PROTECTION_HEADERS)
    config.session_store :disabled

    # Settings in config/environments/* take precedence over those specified here.
    # Application configuration should go into files in config/initializers
    # -- all .rb files in that directory are automatically loaded.
  end
end
