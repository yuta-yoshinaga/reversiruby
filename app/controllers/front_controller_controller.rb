require 'json'

# Answers the page. It is also the delegate of ReversiPlay, and collects the calls that the page has to make.
class FrontControllerController < ApplicationController
	protect_from_forgery :except => [:post]
	before_action :refuse_other_sites

	# The commands that can start a game.
	STARTS = ["setSetting", "resume"].freeze
	# The commands that need the game of the browser.
	NEEDS_GAME = ["reset", "redraw", "reversiPlay", "undo"].freeze

	# Runs the command in func on the game in the cookie, and returns the callbacks as JSON.
	def post
		func = params[:func]
		if !(STARTS + NEEDS_GAME).include?(func) then
			render :json => { :callbacks => {} }
			return
		end
		# A new game here would answer for the lost one, so let the page start it with its own settings.
		rvPlay = func == "setSetting" ? nil : ReversiSave.load(cookies["reversi-game"])
		if rvPlay.nil? && NEEDS_GAME.include?(func) then
			refuse(:conflict)
			return
		end
		begin
			setting = ReversiSetting.from_json(params[:para]) if STARTS.include?(func)
		rescue ReversiSetting::InvalidSetting
			refuse(:bad_request)
			return
		end

		start = func == "setSetting" || (func == "resume" && !rvPlay&.canContinue?(setting))
		rvPlay = ReversiPlay.new() if start
		rvPlay.mDelegate = self
		@callbacks = Hash.new { |h,k| h[k] = Hash.new(&h.default_proc) }
		@callbacksIdx = 0

		if start then
			rvPlay.mSetting = setting
			rvPlay.reset()
		elsif func == "reset" then
			rvPlay.reset()
		elsif func == "reversiPlay" then
			rvPlay.reversiPlay(params[:y].to_i, params[:x].to_i)
		elsif func == "undo" then
			rvPlay.undo()
		elsif func == "resume" then
			rvPlay.changeSetting(setting)
			rvPlay.redraw()
		else
			rvPlay.redraw()
		end

		rvPlay.mDelegate = nil
		cookies["reversi-game"] = { :value => ReversiSave.dump(rvPlay), :path => "/FrontController", :expires => 30.days, :httponly => true, :same_site => :lax, :secure => request.ssl? }
		render :json => { :auth => "[SUCCESS]", :callbacks => @callbacks }
	end

	# メッセージダイアログ
	#
	# @param title タイトル
	# @param msg メッセージ
	# @return [void]
	def ViewMsgDlg(title , msg)
		#Rails.logger.debug "ViewMsgDlg title = " + title.to_s + " msg = " + msg.to_s
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:func] = "ViewMsgDlg"
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:param1] = title
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:param2] = msg
		@callbacksIdx += 1
	end

	# 1マス描画
	#
	# @param y Y座標
	# @param x X座標
	# @param sts ステータス
	# @param bk 背景
	# @param text テキスト
	# @return [void]
	def DrawSingle(y, x, sts, bk, text)
		#Rails.logger.debug "DrawSingle y = " + y.to_s + " x = " + x.to_s + " sts = " + sts.to_s + " bk = " + bk.to_s + " text = " + text.to_s
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:func] = "DrawSingle"
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:param1] = y
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:param2] = x
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:param3] = sts
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:param4] = bk
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:param5] = text
		@callbacksIdx += 1
	end

	# 現在の色メッセージ
	#
	# @param text テキスト
	# @return [void]
	def CurColMsg(text)
		#Rails.logger.debug "CurColMsg text = " + text.to_s
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:func] = "CurColMsg"
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:param1] = text
		@callbacksIdx += 1
	end

	# 現在のステータスメッセージ
	#
	# @param text テキスト
	# @return [void]
	def CurStsMsg(text)
		#Rails.logger.debug "CurStsMsg text = " + text.to_s
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:func] = "CurStsMsg"
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:param1] = text
		@callbacksIdx += 1
	end

	# ウェイト
	#
	# @param time ウェイト時間(msec)
	# @return [void]
	def Wait(time)
		#Rails.logger.debug "Wait time = " + time.to_s
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:func] = "Wait"
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:param1] = time
		@callbacksIdx += 1
	end

	# The square of the last move, or -1, -1 when there is none.
	def LastMove(y, x)
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:func] = "LastMove"
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:param1] = y
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:param2] = x
		@callbacksIdx += 1
	end

	# The moves so far, and a text that is empty when nothing can be taken back.
	def Moves(text, canUndo)
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:func] = "Moves"
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:param1] = text
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:param2] = canUndo
		@callbacksIdx += 1
	end

	# The page counts the first result of a reply, so this has to come before the message about the end.
	def GameResult(winner, player, level)
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:func] = "GameResult"
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:param1] = winner
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:param2] = player
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:param3] = level
		@callbacksIdx += 1
	end

	private

	# Refuses a command that a page of another site sent. A browser names the site in
	# Sec-Fetch-Site, or an older one in Origin. Render ends TLS, so the scheme says nothing.
	# @return [void]
	def refuse_other_sites
		fetch_site = request.get_header('HTTP_SEC_FETCH_SITE')
		if !fetch_site.nil? then
			refuse(:forbidden) unless ['same-origin', 'none'].include?(fetch_site)
			return
		end
		origin = request.get_header('HTTP_ORIGIN')
		return if origin.nil?
		match = %r{\Ahttps?://([^/]+)\z}i.match(origin)
		host = request.get_header('HTTP_HOST')
		refuse(:forbidden) unless match && host && match[1].casecmp?(host)
	end

	# Answers with an error status and no callbacks.
	# @param status [Symbol] the HTTP status to return
	# @return [void]
	def refuse(status)
		render :json => { :auth => "", :callbacks => {} }, :status => status
	end
end
