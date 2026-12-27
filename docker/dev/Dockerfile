FROM ruby:2.6.7

RUN sed -i 's|deb.debian.org|archive.debian.org|g; s|security.debian.org|archive.debian.org|g' /etc/apt/sources.list \
 && sed -i '/buster-updates/d' /etc/apt/sources.list \
 && apt-get -o Acquire::Check-Valid-Until=false update \
 && apt-get install -y --no-install-recommends nodejs \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /myapp
COPY Gemfile Gemfile.lock ./
RUN bundle install --jobs 8

COPY docker/dev/lint/Gemfile docker/dev/lint/Gemfile.lock /opt/lint/
RUN BUNDLE_GEMFILE=/opt/lint/Gemfile bundle install

