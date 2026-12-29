require 'json'

class FrontControllerController < ApplicationController
	protect_from_forgery :except => [:post]

	STARTS = ["setSetting", "resume"].freeze
	NEEDS_GAME = ["reset", "redraw", "reversiPlay", "undo"].freeze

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
		else
			rvPlay.redraw()
		end

		rvPlay.mDelegate = nil
		cookies["reversi-game"] = { :value => ReversiSave.dump(rvPlay), :path => "/FrontController", :expires => 30.days, :httponly => true, :same_site => :lax, :secure => request.ssl? }
		render :json => { :auth => "[SUCCESS]", :callbacks => @callbacks }
	end

	# ////////////////////////////////////////////////////////////////////////////////
	# ///	@brief			メッセージダイアログ
	# ///	@fn				ViewMsgDlg(title , msg)
	# ///	@param[in]		title	タイトル
	# ///	@param[in]		msg		メッセージ
	# ///	@return			ありません
	# ///	@author			Yuta Yoshinaga
	# ///	@date			2018.04.01
	# ///
	# ////////////////////////////////////////////////////////////////////////////////
	def ViewMsgDlg(title , msg)
		#Rails.logger.debug "ViewMsgDlg title = " + title.to_s + " msg = " + msg.to_s
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:func] = "ViewMsgDlg"
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:param1] = title
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:param2] = msg
		@callbacksIdx += 1
	end

	# ////////////////////////////////////////////////////////////////////////////////
	# ///	@brief			1マス描画
	# ///	@fn				DrawSingle(y, x, sts, bk, text)
	# ///	@param[in]		y		Y座標
	# ///	@param[in]		x		X座標
	# ///	@param[in]		sts		ステータス
	# ///	@param[in]		bk		背景
	# ///	@param[in]		text	テキスト
	# ///	@return			ありません
	# ///	@author			Yuta Yoshinaga
	# ///	@date			2018.04.01
	# ///
	# ////////////////////////////////////////////////////////////////////////////////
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

	# ////////////////////////////////////////////////////////////////////////////////
	# ///	@brief			現在の色メッセージ
	# ///	@fn				CurColMsg(text)
	# ///	@param[in]		text	テキスト
	# ///	@return			ありません
	# ///	@author			Yuta Yoshinaga
	# ///	@date			2018.04.01
	# ///
	# ////////////////////////////////////////////////////////////////////////////////
	def CurColMsg(text)
		#Rails.logger.debug "CurColMsg text = " + text.to_s
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:func] = "CurColMsg"
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:param1] = text
		@callbacksIdx += 1
	end

	# ////////////////////////////////////////////////////////////////////////////////
	# ///	@brief			現在のステータスメッセージ
	# ///	@fn				CurStsMsg(text)
	# ///	@param[in]		text	テキスト
	# ///	@return			ありません
	# ///	@author			Yuta Yoshinaga
	# ///	@date			2018.04.01
	# ///
	# ////////////////////////////////////////////////////////////////////////////////
	def CurStsMsg(text)
		#Rails.logger.debug "CurStsMsg text = " + text.to_s
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:func] = "CurStsMsg"
		@callbacks[:funcs][@callbacksIdx.to_s.to_sym][:param1] = text
		@callbacksIdx += 1
	end

	# ////////////////////////////////////////////////////////////////////////////////
	# ///	@brief			ウェイト
	# ///	@fn				Wait(time)
	# ///	@param[in]		time	ウェイト時間(msec)
	# ///	@return			ありません
	# ///	@author			Yuta Yoshinaga
	# ///	@date			2018.04.01
	# ///
	# ////////////////////////////////////////////////////////////////////////////////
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

	def refuse(status)
		render :json => { :auth => "", :callbacks => {} }, :status => status
	end
end
