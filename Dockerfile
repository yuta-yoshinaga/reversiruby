# The full image has the compilers for the gems; the slim one only runs the app.
FROM ruby:4.0.10-trixie AS gems
WORKDIR /myapp
COPY Gemfile Gemfile.lock ./
RUN BUNDLE_FROZEN=true bundle install && rm -rf "$GEM_HOME/cache"

FROM ruby:4.0.10-slim-trixie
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
