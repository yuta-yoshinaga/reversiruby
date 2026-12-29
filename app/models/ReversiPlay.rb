# ////////////////////////////////////////////////////////////////////////////////
# ///	@file			ReversiPlay.rb
# ///	@brief			リバーシプレイクラス実装ファイル
# ///	@author			Yuta Yoshinaga
# ///	@date			2018.04.01
# ///	$Version:		$
# ///	$Revision:		$
# ///
# /// Copyright (c) 2018 Yuta Yoshinaga. All Rights reserved.
# ///
# /// - 本ソフトウェアの一部又は全てを無断で複写複製（コピー）することは、
# ///   著作権侵害にあたりますので、これを禁止します。
# /// - 本製品の使用に起因する侵害または特許権その他権利の侵害に関しては
# ///   当社は一切その責任を負いません。
# ///
# ////////////////////////////////////////////////////////////////////////////////

require_relative './Reversi.rb'
require_relative './ReversiSetting.rb'
require_relative './ReversiPoint.rb'
require_relative './ReversiConst.rb'
require_relative './ReversiBoard.rb'
require_relative './ReversiSearch.rb'

# ////////////////////////////////////////////////////////////////////////////////
# ///	@class		ReversiPlay
# ///	@brief		リバーシプレイクラス
# ///
# ////////////////////////////////////////////////////////////////////////////////
class ReversiPlay
	attr_accessor :mReversi									# //!< リバーシクラス
	attr_accessor :mSetting									# //!< リバーシ設定クラス
	attr_accessor :mCurColor								# //!< 現在の色
	attr_accessor :mGameEndSts								# //!< ゲーム終了ステータス
	attr_accessor :mPlayLock								# //!< プレイロック
	attr_accessor :mDelegate								# //!< デリゲート
	attr_accessor :mUndone									# //!< 待った使用済み

	# ////////////////////////////////////////////////////////////////////////////////
	# ///	@brief			コンストラクタ
	# ///	@fn				initialize
	# ///	@return			ありません
	# ///	@author			Yuta Yoshinaga
	# ///	@date			2018.04.01
	# ///
	# ////////////////////////////////////////////////////////////////////////////////
	def initialize
		@reversiConst	= ReversiConst.new()

		@mReversi		= Reversi.new(@reversiConst.DEF_MASU_CNT_MAX_VAL, @reversiConst.DEF_MASU_CNT_MAX_VAL)
		@mSetting		= ReversiSetting.new()
		@mCurColor		= 0
		@mGameEndSts	= 0
		@mPlayLock		= 0
		@mDelegate		= nil
		@mUndone		= 0
	end

	# ////////////////////////////////////////////////////////////////////////////////
	# ///	@brief			リバーシプレイ
	# ///	@fn				reversiPlay(y, x)
	# ///	@param[in]		y			Y座標
	# ///	@param[in]		x			X座標
	# ///	@return			ありません
	# ///	@author			Yuta Yoshinaga
	# ///	@date			2018.04.01
	# ///
	# ////////////////////////////////////////////////////////////////////////////////
	def reversiPlay(y, x)
		update = 0
		cpuEna = 0
		tmpCol = @mCurColor
		pass = 0

		if (@mPlayLock == 1) then
			return
		end
		@mPlayLock = 1
		if (@mReversi.getColorEna(@mCurColor) == 0) then
			if (@mReversi.setMasuSts(@mCurColor, y, x) == 0) then
				if (@mSetting.mAssist == @reversiConst.DEF_ASSIST_ON) then
					# // *** メッセージ送信 *** //
					self.execMessage(@reversiConst.LC_MSG_ERASE_INFO_ALL, nil)
				end
				self.sendDrawMsg(y, x)														# // 描画
				self.sendLastMove()
				self.drawUpdate(@reversiConst.DEF_ASSIST_OFF)								# // その他コマ描画
				if (@mReversi.getGameEndSts() == 0) then
					if (tmpCol == @reversiConst.REVERSI_STS_BLACK) then
						tmpCol = @reversiConst.REVERSI_STS_WHITE
					else
						tmpCol = @reversiConst.REVERSI_STS_BLACK
					end
					if (@mReversi.getColorEna(tmpCol) == 0) then
						if (@mSetting.mMode == @reversiConst.DEF_MODE_ONE) then				# // CPU対戦
							cpuEna = 1
						else																# // 二人対戦
							@mCurColor = tmpCol
							self.drawUpdate(@mSetting.mAssist)								# // 次のプレイヤーコマ描画
						end
					else
						# // *** パスメッセージ *** //
						self.reversiPlayPass(tmpCol)
						pass = 1
					end
				else
					# // *** ゲーム終了メッセージ *** //
					self.reversiPlayEnd()
				end
				update = 1
			else
				# // *** エラーメッセージ *** //
				self.ViewMsgDlgLocal("エラー", "そのマスには置けません。")
			end
		else
			if (@mReversi.getGameEndSts() == 0) then
				if (tmpCol == @reversiConst.REVERSI_STS_BLACK) then
					tmpCol = @reversiConst.REVERSI_STS_WHITE
				else
					tmpCol = @reversiConst.REVERSI_STS_BLACK
				end
				if (@mReversi.getColorEna(tmpCol) == 0) then
					if (@mSetting.mMode == @reversiConst.DEF_MODE_ONE) then					# // CPU対戦
						update = 1
						cpuEna = 1
					else																	# // 二人対戦
						@mCurColor = tmpCol
					end
				else
					# // *** パスメッセージ *** //
					self.reversiPlayPass(tmpCol)
					pass = 1
				end
			else
				# // *** ゲーム終了メッセージ *** //
				self.reversiPlayEnd()
			end
		end
		if (pass == 1) then
			if (@mSetting.mAssist == @reversiConst.DEF_ASSIST_ON) then
				# // *** メッセージ送信 *** //
				self.execMessage(@reversiConst.LC_MSG_DRAW_INFO_ALL, nil)
			end
		end
		if (update == 1) then
			waitTime = 0
			if (cpuEna == 1) then
				waitTime = @mSetting.mPlayCpuInterVal
			end
			self.WaitLocal(waitTime)
			self.reversiPlaySub(cpuEna, tmpCol)
			@mPlayLock = 0
		else
			@mPlayLock = 0
		end
		self.sendMoves()
	end

	# ////////////////////////////////////////////////////////////////////////////////
	# ///	@brief			リバーシプレイサブ
	# ///	@fn				reversiPlaySub(cpuEna, tmpCol)
	# ///	@param[in]		cpuEna
	# ///	@param[in]		tmpCol
	# ///	@return			ありません
	# ///	@author			Yuta Yoshinaga
	# ///	@date			2018.04.01
	# ///
	# ////////////////////////////////////////////////////////////////////////////////
	def reversiPlaySub(cpuEna, tmpCol)
		ret = 0
		turn = 0														# // この応答でのCPUの手数
		loop do
			ret = self.reversiPlayCpu(tmpCol, cpuEna, turn)
			cpuEna = 0
			turn += 1
			if (ret == 1) then
				if (@mReversi.getGameEndSts() == 0) then
					if (@mReversi.getColorEna(@mCurColor) != 0) then
						# // *** パスメッセージ *** //
						self.reversiPlayPass(@mCurColor)
						cpuEna = 1
					end
				else
					# // *** ゲーム終了メッセージ *** //
					self.reversiPlayEnd()
				end
			end
			if (cpuEna == 0) then
				break
			end
		end
	end

	# ////////////////////////////////////////////////////////////////////////////////
	# ///	@brief			リバーシプレイ終了
	# ///	@fn				reversiPlayEnd()
	# ///	@return			ありません
	# ///	@author			Yuta Yoshinaga
	# ///	@date			2018.04.01
	# ///
	# ////////////////////////////////////////////////////////////////////////////////
	def reversiPlayEnd()
		if (@mGameEndSts == 0) then
			@mGameEndSts = 1
			waitTime = self.gameEndAnimExec()					# // 終了アニメ実行
			@mPlayLock = 1
			self.WaitLocal(waitTime)
			self.sendResult()
			if (@mSetting.mEndAnim == @reversiConst.DEF_END_ANIM_ON) then
				# // *** メッセージ送信 *** //
				self.execMessage(@reversiConst.LC_MSG_CUR_COL, nil)
				# // *** メッセージ送信 *** //
				self.execMessage(@reversiConst.LC_MSG_CUR_STS, nil)
			end
		end
	end

	# ////////////////////////////////////////////////////////////////////////////////
	# ///	@brief			リバーシプレイパス
	# ///	@fn				reversiPlayPass(color)
	# ///	@param[in]		color		パス色
	# ///	@return			ありません
	# ///	@author			Yuta Yoshinaga
	# ///	@date			2018.04.01
	# ///
	# ////////////////////////////////////////////////////////////////////////////////
	def reversiPlayPass(color)
		# // *** パスメッセージ *** //
		if (@mSetting.mMode == @reversiConst.DEF_MODE_ONE) then
			if (color == @mCurColor) then
				self.ViewMsgDlgLocal("", "あなたはパスです。")
			else
				self.ViewMsgDlgLocal("", "CPUはパスです。")
			end
		else
			if (color == @reversiConst.REVERSI_STS_BLACK) then
				self.ViewMsgDlgLocal("", "プレイヤー1はパスです。")
			else
				self.ViewMsgDlgLocal("", "プレイヤー2はパスです。")
			end
		end
	end

	# ////////////////////////////////////////////////////////////////////////////////
	# ///	@brief			リバーシプレイコンピューター
	# ///	@fn				reversiPlayCpu(color, cpuEna, turn)
	# ///	@param[in]		color		CPU色
	# ///	@param[in]		cpuEna		CPU有効フラグ
	# ///	@return			ありません
	# ///	@author			Yuta Yoshinaga
	# ///	@date			2018.04.01
	# ///
	# ////////////////////////////////////////////////////////////////////////////////
	def reversiPlayCpu(color, cpuEna, turn)
		update = 0
		setY = 0
		setX = 0

		loop do
			if (cpuEna == 1) then
				cpuEna = 0
				# // *** CPU対戦 *** //
				pCnt = @mReversi.getPointCnt(color)
				pInfo = @mReversi.getPoint(color, rand(pCnt))
				if (pInfo != nil) then
					setY = pInfo.y
					setX = pInfo.x
					if (@mSetting.mType == @reversiConst.DEF_TYPE_NOR) then
						setY, setX = self.normalMove(color)
					elsif (@mSetting.mType != @reversiConst.DEF_TYPE_EASY) then
						setY, setX = self.searchMove(color, turn)
					end
					if (@mReversi.setMasuSts(color, setY, setX) == 0) then
						self.sendDrawMsg(setY, setX)								# // 描画
						self.sendLastMove()
						update = 1
					end
				end
			else
				break
			end
		end
		if (update == 1) then
			self.drawUpdate(@reversiConst.DEF_ASSIST_OFF)
			if (@mSetting.mAssist == @reversiConst.DEF_ASSIST_ON) then
				# // *** メッセージ送信 *** //
				self.execMessage(@reversiConst.LC_MSG_DRAW_INFO_ALL, nil)
			end
		end
		return update
	end

	# The move of the normal CPU: a corner, then the squares two and three steps from one, then
	# the most stones. It takes a square beside a corner only when there is nothing else.
	def normalMove(color)
		other = color == @reversiConst.REVERSI_STS_BLACK ? @reversiConst.REVERSI_STS_WHITE : @reversiConst.REVERSI_STS_BLACK
		moves = Array.new(@mReversi.getPointCnt(color)) { |i| @mReversi.getPoint(color, i) }.map { |point| [point.y, point.x] }
		all = moves.reverse.find { |y, x| @mReversi.getMasuStsCnt(color, y, x) == @mReversi.getBetCnt(other) }
		return all if all
		beside, open = moves.partition { |y, x| @mReversi.getEdgeSideOne(y, x) == 0 }
		choice = open.empty? ? beside : open
		most = choice.reverse.find { |y, x| @mReversi.getMasuStsEna(color, y, x) == 2 } || choice[rand(choice.size)]
		wanted = [:getEdgeSideZero, :getEdgeSideTwo, :getEdgeSideThree].filter_map do |side|
			open.reverse.find { |y, x| @mReversi.public_send(side, y, x) == 0 }
		end.first
		wanted ||= beside.reverse.find { |y, x| @mReversi.checkEdge(color, y, x) != 0 } if open.empty?
		wanted || most
	end

	# The move of the strong and the fairly strong CPU. turn counts its moves in this reply from 0.
	def searchMove(color, turn)
		size = @mSetting.mMasuCnt
		board = ReversiBoard.from_rows(Array.new(size) { |y| @mReversi.mMasuSts[y][0, size] })
		moves = Array.new(@mReversi.getPointCnt(color)) { |i| @mReversi.getPoint(color, i) }.map { |point| [point.y, point.x] }
		squares = moves.map { |y, x| board.at(y, x) }
		fair = @mSetting.mType == @reversiConst.DEF_TYPE_FAIR
		best = ReversiSearch.new(board, ReversiSearch.budget(size, turn, fair)).best(squares, color)
		moves[squares.index(best[rand(best.size)])]
	end

	# ////////////////////////////////////////////////////////////////////////////////
	# ///	@brief			マス描画更新
	# ///	@fn				drawUpdate(assist)
	# ///	@param[in]		assist	アシスト設定
	# ///	@return			ありません
	# ///	@author			Yuta Yoshinaga
	# ///	@date			2018.04.01
	# ///
	# ////////////////////////////////////////////////////////////////////////////////
	def drawUpdate(assist)
		if (assist == @reversiConst.DEF_ASSIST_ON) then
			for i in 0..(@mSetting.mMasuCnt - 1) do
				for j in 0..(@mSetting.mMasuCnt - 1) do
					self.sendDrawInfoMsg(i, j)
				end
			end
		end
		waitTime = @mSetting.mPlayDrawInterVal
		for i in 0..(@mSetting.mMasuCnt - 1) do
			for j in 0..(@mSetting.mMasuCnt - 1) do
				if (@mReversi.getMasuSts(i,j) != @mReversi.getMasuStsOld(i,j)) then
					self.WaitLocal(waitTime)
					self.sendDrawMsg(i, j)
				end
			end
		end
		# // *** メッセージ送信 *** //
		self.execMessage(@reversiConst.LC_MSG_CUR_COL, nil)
		# // *** メッセージ送信 *** //
		self.execMessage(@reversiConst.LC_MSG_CUR_STS, nil)
	end

	# ////////////////////////////////////////////////////////////////////////////////
	# ///	@brief			マス描画強制更新
	# ///	@fn				drawUpdateForcibly(assist)
	# ///	@param[in]		assist	アシスト設定
	# ///	@return			ありません
	# ///	@author			Yuta Yoshinaga
	# ///	@date			2018.04.01
	# ///
	# ////////////////////////////////////////////////////////////////////////////////
	def drawUpdateForcibly(assist)
		# // *** メッセージ送信 *** //
		self.execMessage(@reversiConst.LC_MSG_DRAW_ALL, nil)
		if (assist == @reversiConst.DEF_ASSIST_ON) then
			# // *** メッセージ送信 *** //
			self.execMessage(@reversiConst.LC_MSG_DRAW_INFO_ALL, nil)
		else
			# // *** メッセージ送信 *** //
			self.execMessage(@reversiConst.LC_MSG_ERASE_INFO_ALL, nil)
		end
		self.sendLastMove()
		# // *** メッセージ送信 *** //
		self.execMessage(@reversiConst.LC_MSG_CUR_COL, nil)
		# // *** メッセージ送信 *** //
		self.execMessage(@reversiConst.LC_MSG_CUR_STS, nil)
		self.sendMoves()
	end


	# Whether the game is unfinished and is played with these settings.
	def canContinue?(setting)
		@mGameEndSts == 0 &&
			[:mMode, :mType, :mPlayer, :mAssist, :mGameSpd, :mEndAnim, :mMasuCnt].all? { |name| @mSetting.public_send(name) == setting.public_send(name) }
	end

	# Draws the whole board, and the result of an ended game, without changing the game.
	def redraw()
		if (@mGameEndSts == 0) then
			self.drawUpdateForcibly(@mSetting.mAssist)
		else
			self.drawUpdateForcibly(@reversiConst.DEF_ASSIST_OFF)
			self.sendResult()
		end
	end

	# Sends the square of the last move. The end animation sorts the stones, so then there is none.
	def sendLastMove()
		y = -1
		x = -1
		sorted = (@mGameEndSts != 0 && @mSetting.mEndAnim == @reversiConst.DEF_END_ANIM_ON)
		count = @mReversi.getHistoryCnt()
		if (count > 0 && !sorted) then
			point = @mReversi.getHistory(count - 1).point
			y = point.y
			x = point.x
		end
		@mDelegate.LastMove(y, x) if @mDelegate != nil
	end

	# The moves so far as [color, y, x].
	def moves()
		Array.new(@mReversi.getHistoryCnt()) do |i|
			history = @mReversi.getHistory(i)
			[history.color, history.point.y, history.point.x]
		end
	end

	# How many moves are left after an undo, or nil when there is nothing to take back.
	# Against the CPU, its answers go together with the player's move.
	def movesToKeep()
		return nil if @mGameEndSts != 0
		moves.rindex { |color, _, _| @mSetting.mMode == @reversiConst.DEF_MODE_TWO || color == @mCurColor }
	end

	# Sends the moves, such as "1e3 2f3" for black to e3 and white to f3. The page takes every
	# text for a yes, even "0", so there is none when nothing can be taken back.
	def sendMoves()
		return if @mDelegate == nil
		text = moves.map { |color, y, x| "#{color}#{(97 + x).chr}#{y + 1}" }.join(" ")
		@mDelegate.Moves(text, movesToKeep ? "1" : nil)
	end

	# Takes back the last move, or against the CPU the player's last move and the answers to it.
	def undo()
		keep = movesToKeep
		if (keep) then
			self.restore(moves.first(keep).map { |_, y, x| [y, x] })
			@mUndone = 1
		end
		self.redraw()
	end

	# Sets up the game after these moves, given as [y, x], with the current setting.
	# It returns false when they cannot happen in a game.
	def restore(squares)
		board, played, color = ReversiBoard.replay(@mSetting.mMasuCnt, squares)
		return false if board == nil
		ended = !board.can_move?(color)
		if (@mSetting.mMode == @reversiConst.DEF_MODE_ONE) then
			return false if !ended && color != @mSetting.mPlayer							# // CPUの番では保存しない
			color = @mSetting.mPlayer
		end
		self.applyGameSpd()
		@mReversi.setMasuCnt(@mSetting.mMasuCnt)
		@mReversi.reset()
		@mReversi.restore(board.rows, played)
		@mCurColor = color
		@mPlayLock = 0
		@mGameEndSts = 0
		if (ended) then
			delegate = @mDelegate
			@mDelegate = nil
			self.reversiPlayEnd()
			@mDelegate = delegate
		end
		true
	end

	# Sends the message about the end of the game.
	def sendResult()
		blk = @mReversi.getBetCnt(@reversiConst.REVERSI_STS_BLACK)
		whi = @mReversi.getBetCnt(@reversiConst.REVERSI_STS_WHITE)
		winner = (whi < blk) ? @reversiConst.REVERSI_STS_BLACK : @reversiConst.REVERSI_STS_WHITE
		if (whi == blk) then
			winner = @reversiConst.REVERSI_STS_NONE
			text = "引き分けです。"
		elsif (@mSetting.mMode != @reversiConst.DEF_MODE_ONE) then
			text = "プレイヤー" + winner.to_s + "の勝ちです。"
		elsif (@mCurColor == winner) then
			text = "あなたの勝ちです。"
		else
			text = "あなたの負けです。"
		end
		# Without a player the page does not count the game.
		player = 0
		level = 0
		if (@mSetting.mMode == @reversiConst.DEF_MODE_ONE) then
			if (@mUndone == 0) then
				player = @mCurColor
				level = @mSetting.mType
			else
				text += "\n待ったを使ったので、戦績には数えません。"
			end
		end
		@mDelegate.GameResult(winner, player, level) if @mDelegate != nil
		self.ViewMsgDlgLocal("ゲーム終了", "プレイヤー1 = " + blk.to_s + " プレイヤー2 = " + whi.to_s + text)
	end

	# Sets the intervals that belong to the game speed.
	def applyGameSpd()
		if (@mSetting.mGameSpd == @reversiConst.DEF_GAME_SPD_FAST) then
			@mSetting.mPlayDrawInterVal = @reversiConst.DEF_GAME_SPD_FAST_VAL					# // 描画のインターバル(msec)
			@mSetting.mPlayCpuInterVal = @reversiConst.DEF_GAME_SPD_FAST_VAL2					# // CPU対戦時のインターバル(msec)
		elsif (@mSetting.mGameSpd == @reversiConst.DEF_GAME_SPD_MID) then
			@mSetting.mPlayDrawInterVal = @reversiConst.DEF_GAME_SPD_MID_VAL					# // 描画のインターバル(msec)
			@mSetting.mPlayCpuInterVal = @reversiConst.DEF_GAME_SPD_MID_VAL2					# // CPU対戦時のインターバル(msec)
		else
			@mSetting.mPlayDrawInterVal = @reversiConst.DEF_GAME_SPD_SLOW_VAL					# // 描画のインターバル(msec)
			@mSetting.mPlayCpuInterVal = @reversiConst.DEF_GAME_SPD_SLOW_VAL2					# // CPU対戦時のインターバル(msec)
		end
	end

	# ////////////////////////////////////////////////////////////////////////////////
	# ///	@brief			リセット処理
	# ///	@fn				reset()
	# ///	@return			ありません
	# ///	@author			Yuta Yoshinaga
	# ///	@date			2018.04.01
	# ///
	# ////////////////////////////////////////////////////////////////////////////////
	def reset()
		@mUndone = 0
		self.applyGameSpd()

		@mCurColor = @mSetting.mPlayer
		if (@mSetting.mMode == @reversiConst.DEF_MODE_TWO)
			@mCurColor = @reversiConst.REVERSI_STS_BLACK
		end

		@mReversi.setMasuCnt(@mSetting.mMasuCnt)												# // マスの数設定

		@mReversi.reset()
		if (@mSetting.mMode == @reversiConst.DEF_MODE_ONE) then
			if (@mCurColor == @reversiConst.REVERSI_STS_WHITE) then
				pCnt = @mReversi.getPointCnt(@reversiConst.REVERSI_STS_BLACK)
				pInfo = @mReversi.getPoint(@reversiConst.REVERSI_STS_BLACK, rand(pCnt))
				if (pInfo != nil) then
					@mReversi.setMasuSts(@reversiConst.REVERSI_STS_BLACK, pInfo.y, pInfo.x)
				end
			end
		end

		@mPlayLock = 1
		@mGameEndSts = 0

		self.drawUpdateForcibly(@mSetting.mAssist)

		# // *** 終了通知 *** //
		# // *** メッセージ送信 *** //
		self.execMessage(@reversiConst.LC_MSG_DRAW_END, nil)
	end

	# ////////////////////////////////////////////////////////////////////////////////
	# ///	@brief			ゲーム終了アニメーション
	# ///	@fn				gameEndAnimExec()
	# ///	@return			ウェイト時間
	# ///	@author			Yuta Yoshinaga
	# ///	@date			2018.04.01
	# ///
	# ////////////////////////////////////////////////////////////////////////////////
	def gameEndAnimExec()
		bCnt = 0
		wCnt = 0
		ret = 0
		if (@mSetting.mEndAnim == @reversiConst.DEF_END_ANIM_ON) then
			bCnt = @mReversi.getBetCnt(@reversiConst.REVERSI_STS_BLACK)
			wCnt = @mReversi.getBetCnt(@reversiConst.REVERSI_STS_WHITE)
			# // *** 色、コマ数表示消去 *** //
			# // *** メッセージ送信 *** //
			self.execMessage(@reversiConst.LC_MSG_CUR_COL_ERASE, nil)
			# // *** メッセージ送信 *** //
			self.execMessage(@reversiConst.LC_MSG_CUR_STS_ERASE, nil)
			self.WaitLocal(@mSetting.mEndInterVal)
			# // *** マス消去 *** //
			for i in 0..(@mSetting.mMasuCnt - 1) do
				for j in 0..(@mSetting.mMasuCnt - 1) do
					@mReversi.setMasuStsForcibly(@reversiConst.REVERSI_STS_NONE, i, j)
				end
			end
			# // *** メッセージ送信 *** //
			self.execMessage(@reversiConst.LC_MSG_ERASE_ALL, nil)
			self.sendLastMove()
			# // *** マス描画 *** //
			bCnt2 = 0
			wCnt2 = 0
			bEnd = 0
			wEnd = 0
			for i in 0..(@mSetting.mMasuCnt - 1) do
				for j in 0..(@mSetting.mMasuCnt - 1) do
					if (bCnt2 < bCnt) then
						bCnt2 += 1
						@mReversi.setMasuStsForcibly(@reversiConst.REVERSI_STS_BLACK, i, j)
						self.sendDrawMsg(i, j)
					else
						bEnd = 1
					end
					if (wCnt2 < wCnt) then
						wCnt2 += 1
						@mReversi.setMasuStsForcibly(@reversiConst.REVERSI_STS_WHITE, (@mSetting.mMasuCnt - 1) - i, (@mSetting.mMasuCnt - 1) - j)
						self.sendDrawMsg((@mSetting.mMasuCnt - 1) - i, (@mSetting.mMasuCnt - 1) - j)
					else
						wEnd = 1
					end
					if (bEnd == 1 && wEnd == 1) then
						break
					else
						self.WaitLocal(@mSetting.mEndDrawInterVal)
					end
				end
			end
			ret = 0
		end
		return ret
	end

	# ////////////////////////////////////////////////////////////////////////////////
	# ///	@brief			描画メッセージ送信
	# ///	@fn				sendDrawMsg(y, x)
	# ///	@param[in]		y			Y座標
	# ///	@param[in]		x			X座標
	# ///	@return			ありません
	# ///	@author			Yuta Yoshinaga
	# ///	@date			2018.04.01
	# ///
	# ////////////////////////////////////////////////////////////////////////////////
	def sendDrawMsg(y, x)
		tmpPoint = ReversiPoint.new()
		tmpPoint.y = y
		tmpPoint.x = x
		# // *** メッセージ送信 *** //
		self.execMessage(@reversiConst.LC_MSG_DRAW, tmpPoint)
	end

	# ////////////////////////////////////////////////////////////////////////////////
	# ///	@brief			情報描画メッセージ送信
	# ///	@fn				sendDrawInfoMsg(y, x)
	# ///	@param[in]		y			Y座標
	# ///	@param[in]		x			X座標
	# ///	@return			ありません
	# ///	@author			Yuta Yoshinaga
	# ///	@date			2018.04.01
	# ///
	# ////////////////////////////////////////////////////////////////////////////////
	def sendDrawInfoMsg(y, x)
		tmpPoint = ReversiPoint.new()
		tmpPoint.y = y
		tmpPoint.x = x
		# // *** メッセージ送信 *** //
		self.execMessage(@reversiConst.LC_MSG_DRAW_INFO, tmpPoint)
	end

	#private
	# ////////////////////////////////////////////////////////////////////////////////
	# ///	@brief			メッセージ
	# ///	@fn				execMessage(what, obj)
	# ///	@param[in]		what
	# ///	@param[in]		obj
	# ///	@return			ありません
	# ///	@author			Yuta Yoshinaga
	# ///	@date			2018.04.01
	# ///
	# ////////////////////////////////////////////////////////////////////////////////
	def execMessage(what, obj)
		if (what == @reversiConst.LC_MSG_DRAW) then
			# // *** マス描画 *** //
			msgPoint = obj
			dMode = @mReversi.getMasuSts(msgPoint.y, msgPoint.x)
			dBack = @mReversi.getMasuStsEna(@mCurColor, msgPoint.y, msgPoint.x)
			dCnt = @mReversi.getMasuStsCnt(@mCurColor, msgPoint.y, msgPoint.x)
			self.DrawSingleLocal(msgPoint.y, msgPoint.x, dMode, dBack, dCnt)
		elsif (what == @reversiConst.LC_MSG_ERASE) then
			# // *** マス消去 *** //
			msgPoint = obj
			self.DrawSingleLocal(msgPoint.y, msgPoint.x, 0, 0, "0")
		elsif (what == @reversiConst.LC_MSG_DRAW_INFO) then
			# // *** マス情報描画 *** //
			msgPoint = obj
			dMode = @mReversi.getMasuSts(msgPoint.y, msgPoint.x)
			dBack = @mReversi.getMasuStsEna(@mCurColor, msgPoint.y, msgPoint.x)
			dCnt = @mReversi.getMasuStsCnt(@mCurColor, msgPoint.y, msgPoint.x)
			self.DrawSingleLocal(msgPoint.y, msgPoint.x, dMode, dBack, dCnt)
		elsif (what == @reversiConst.LC_MSG_ERASE_INFO) then
			# // *** マス情報消去 *** //
			msgPoint = obj
			dMode = @mReversi.getMasuSts(msgPoint.y, msgPoint.x)
			self.DrawSingleLocal(msgPoint.y, msgPoint.x, dMode, 0, "0")
		elsif (what == @reversiConst.LC_MSG_DRAW_ALL) then
			# // *** 全マス描画 *** //
			for i in 0..(@mSetting.mMasuCnt - 1) do
				for j in 0..(@mSetting.mMasuCnt - 1) do
					dMode = @mReversi.getMasuSts(i, j)
					dBack = @mReversi.getMasuStsEna(@mCurColor, i, j)
					dCnt = @mReversi.getMasuStsCnt(@mCurColor, i, j)
					self.DrawSingleLocal(i, j, dMode, dBack, dCnt)
				end
			end
		elsif (what == @reversiConst.LC_MSG_ERASE_ALL) then
			# // *** 全マス消去 *** //
			for i in 0..(@mSetting.mMasuCnt - 1) do
				for j in 0..(@mSetting.mMasuCnt - 1) do
					self.DrawSingleLocal(i, j, 0, 0, "0")
				end
			end
		elsif (what == @reversiConst.LC_MSG_DRAW_INFO_ALL) then
			# // *** 全マス情報描画 *** //
			for i in 0..(@mSetting.mMasuCnt - 1) do
				for j in 0..(@mSetting.mMasuCnt - 1) do
					dMode = @mReversi.getMasuSts(i, j)
					dBack = @mReversi.getMasuStsEna(@mCurColor, i, j)
					dCnt = @mReversi.getMasuStsCnt(@mCurColor, i, j)
					self.DrawSingleLocal(i, j, dMode, dBack, dCnt)
				end
			end
		elsif (what == @reversiConst.LC_MSG_ERASE_INFO_ALL) then
			# // *** 全マス情報消去 *** //
			for i in 0..(@mSetting.mMasuCnt - 1) do
				for j in 0..(@mSetting.mMasuCnt - 1) do
					dMode = @mReversi.getMasuSts(i, j)
					self.DrawSingleLocal(i, j, dMode, 0, "0")
				end
			end
		elsif (what == @reversiConst.LC_MSG_DRAW_END) then
			@mPlayLock = 0
		elsif (what == @reversiConst.LC_MSG_CUR_COL) then
			tmpStr = ""
			if (@mSetting.mMode == @reversiConst.DEF_MODE_ONE) then
				if (@mCurColor == @reversiConst.REVERSI_STS_BLACK) then
					tmpStr = "あなたはプレイヤー1です "
				else
					tmpStr = "あなたはプレイヤー2です "
				end
			else
				if (@mCurColor == @reversiConst.REVERSI_STS_BLACK)
					tmpStr = "プレイヤー1の番です "
				else
					tmpStr = "プレイヤー2の番です "
				end
			end
			self.CurColMsgLocal(tmpStr)
		elsif (what == @reversiConst.LC_MSG_CUR_COL_ERASE) then
			self.CurColMsgLocal("")
		elsif (what == @reversiConst.LC_MSG_CUR_STS) then
			tmpStr = "プレイヤー1 = " + @mReversi.getBetCnt(@reversiConst.REVERSI_STS_BLACK).to_s + " プレイヤー2 = " + @mReversi.getBetCnt(@reversiConst.REVERSI_STS_WHITE).to_s
			self.CurStsMsgLocal(tmpStr)
		elsif (what == @reversiConst.LC_MSG_CUR_STS_ERASE) then
			self.CurStsMsgLocal("")
		elsif (what == @reversiConst.LC_MSG_MSG_DLG) then
		elsif (what == @reversiConst.LC_MSG_DRAW_ALL_RESET) then
		end
	end

	# ////////////////////////////////////////////////////////////////////////////////
	# ///	@brief			メッセージダイアログ
	# ///	@fn				ViewMsgDlgLocal(title , msg)
	# ///	@param[in]		title	タイトル
	# ///	@param[in]		msg		メッセージ
	# ///	@return			ありません
	# ///	@author			Yuta Yoshinaga
	# ///	@date			2018.04.01
	# ///
	# ////////////////////////////////////////////////////////////////////////////////
	def ViewMsgDlgLocal(title , msg)
		if (@mDelegate != nil) then
			@mDelegate.ViewMsgDlg(title, msg)
		end
	end

	# ////////////////////////////////////////////////////////////////////////////////
	# ///	@brief			1マス描画
	# ///	@fn				DrawSingleLocal(y, x, sts, bk, text)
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
	def DrawSingleLocal(y, x, sts, bk, text)
		if (@mDelegate != nil) then
			@mDelegate.DrawSingle(y, x, sts, bk, text)
		end
	end

	# ////////////////////////////////////////////////////////////////////////////////
	# ///	@brief			現在の色メッセージ
	# ///	@fn				CurColMsgLocal(text)
	# ///	@param[in]		text	テキスト
	# ///	@return			ありません
	# ///	@author			Yuta Yoshinaga
	# ///	@date			2018.04.01
	# ///
	# ////////////////////////////////////////////////////////////////////////////////
	def CurColMsgLocal(text)
		if (@mDelegate != nil) then
			@mDelegate.CurColMsg(text)
		end
	end

	# ////////////////////////////////////////////////////////////////////////////////
	# ///	@brief			現在のステータスメッセージ
	# ///	@fn				CurStsMsgLocal(text)
	# ///	@param[in]		text	テキスト
	# ///	@return			ありません
	# ///	@author			Yuta Yoshinaga
	# ///	@date			2018.04.01
	# ///
	# ////////////////////////////////////////////////////////////////////////////////
	def CurStsMsgLocal(text)
		if(@mDelegate != nil)
			@mDelegate.CurStsMsg(text)
		end
	end

	# ////////////////////////////////////////////////////////////////////////////////
	# ///	@brief			ウェイト
	# ///	@fn				WaitLocal(time)
	# ///	@param[in]		time	ウェイト時間(msec)
	# ///	@return			ありません
	# ///	@author			Yuta Yoshinaga
	# ///	@date			2018.04.01
	# ///
	# ////////////////////////////////////////////////////////////////////////////////
	def WaitLocal(time)
		if(@mDelegate != nil)
			@mDelegate.Wait(time)
		end
	end
end
