FROM ruby:4.0.10-trixie

WORKDIR /myapp
COPY Gemfile Gemfile.lock ./
RUN BUNDLE_FROZEN=true bundle install --jobs 8

COPY docker/dev/lint/Gemfile docker/dev/lint/Gemfile.lock /opt/lint/
RUN BUNDLE_FROZEN=true BUNDLE_GEMFILE=/opt/lint/Gemfile bundle install

COPY docker/dev/yard/Gemfile docker/dev/yard/Gemfile.lock /opt/yard/
RUN BUNDLE_FROZEN=true BUNDLE_GEMFILE=/opt/yard/Gemfile bundle install
