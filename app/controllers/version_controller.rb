# Reports the revision embedded in the running production image.
class VersionController < ApplicationController
	# Answers with the commit that Render set, or unknown, without a cookie.
	def show
		response.headers['Cache-Control'] = 'no-store'
		render :plain => "#{ENV.fetch('RENDER_GIT_COMMIT', '').presence || 'unknown'}\n", :content_type => 'text/plain; charset=utf-8'
	end
end
