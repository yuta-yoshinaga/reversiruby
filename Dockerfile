# The full image has the compilers for the gems; the slim one only runs the app.
FROM ruby:4.0.10-trixie@sha256:cac7ef0b451e3e19621bc7991f8dd0dd045f4ee57fe208ffbd2e23a9cfc38d49 AS gems
WORKDIR /myapp
COPY Gemfile Gemfile.lock ./
RUN BUNDLE_FROZEN=true bundle install && rm -rf "$GEM_HOME/cache"

FROM ruby:4.0.10-slim-trixie@sha256:a8dbaa17068941812c9eeee3cfccf8ee4e46ca862eb70edf12659bc261b49f57
WORKDIR /myapp
COPY --from=gems /usr/local/bundle /usr/local/bundle
COPY . .
# The server writes only here.
RUN useradd --system --create-home app && mkdir -p log tmp/pids && chown -R app log tmp
USER app
ENTRYPOINT ["/myapp/entrypoint.sh"]
EXPOSE 3000

# Start the main process.
ENV RAILS_ENV=production RAILS_SERVE_STATIC_FILES=1 RAILS_LOG_TO_STDOUT=1
CMD ["bundle", "exec", "rails", "server", "-b", "0.0.0.0"]
