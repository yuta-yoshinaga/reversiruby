# Reversi.rb
# リバーシクラス実装ファイル
# Author: Yuta Yoshinaga
# Date: 2018.04.01
#
# Copyright (c) 2018 Yuta Yoshinaga.
#
# Released under the MIT License. See the LICENSE file for details.

require_relative './ReversiPoint.rb'
require_relative './ReversiHistory.rb'
require_relative './ReversiConst.rb'

# リバーシクラス
class Reversi
	attr_accessor :mMasuSts											# マスの状態
	attr_accessor :mMasuStsOld										# 以前のマスの状態
	attr_accessor :mMasuStsEnaB										# 黒の置ける場所
	attr_accessor :mMasuStsCntB										# 黒の獲得コマ数
	attr_accessor :mMasuPointB										# 黒の置ける場所座標一覧
	attr_accessor :mMasuPointCntB									# 黒の置ける場所座標一覧数
	attr_accessor :mMasuBetCntB										# 黒コマ数
	attr_accessor :mMasuStsEnaW										# 白の置ける場所
	attr_accessor :mMasuStsCntW										# 白の獲得コマ数
	attr_accessor :mMasuPointW										# 白の置ける場所座標一覧
	attr_accessor :mMasuPointCntW									# 白の置ける場所座標一覧数
	attr_accessor :mMasuBetCntW										# 白コマ数
	attr_accessor :mMasuCnt											# 縦横マス数
	attr_accessor :mMasuCntMax										# 縦横マス最大数
	attr_accessor :mMasuHist										# 履歴
	attr_accessor :mMasuHistCur										# 履歴現在位置

	# コンストラクタ
	#
	# @param masuCnt 縦横マス数
	# @param masuMax 縦横マス最大数
	# @return [void]
	def initialize(masuCnt,masuMax)
		@reversiConst	= ReversiConst.new()

		@mMasuCnt		= masuCnt
		@mMasuCntMax	= masuMax
		@mMasuSts		= Array.new(@mMasuCntMax).map{Array.new(@mMasuCntMax,0)}
		@mMasuStsOld	= Array.new(@mMasuCntMax).map{Array.new(@mMasuCntMax,0)}
		@mMasuStsEnaB	= Array.new(@mMasuCntMax).map{Array.new(@mMasuCntMax,0)}
		@mMasuStsCntB	= Array.new(@mMasuCntMax).map{Array.new(@mMasuCntMax,0)}
		@mMasuPointB	= Array.new(@mMasuCntMax,nil)
		for i in 0..((@mMasuCntMax * @mMasuCntMax) - 1) do
			@mMasuPointB[i] = ReversiPoint.new()
		end
		@mMasuPointCntB	= 0
		@mMasuStsEnaW	= Array.new(@mMasuCntMax).map{Array.new(@mMasuCntMax,0)}
		@mMasuStsCntW	= Array.new(@mMasuCntMax).map{Array.new(@mMasuCntMax,0)}
		@mMasuPointW	= Array.new(@mMasuCntMax,nil)
		for i in 0..((@mMasuCntMax * @mMasuCntMax) - 1) do
			@mMasuPointW[i] = ReversiPoint.new()
		end
		@mMasuPointCntW	= 0
		@mMasuBetCntB	= 0
		@mMasuBetCntW	= 0
		@mMasuHist		= Array.new(@mMasuCntMax,nil)
		for i in 0..((@mMasuCntMax * @mMasuCntMax) - 1) do
			@mMasuHist[i] = ReversiHistory.new()
		end
		@mMasuHistCur = 0
		@mMasuStsOld = Marshal.load(Marshal.dump(@mMasuSts))
		self.reset()
	end

	# リセット
	# @return [void]
	def reset
		for i in 0..(@mMasuCnt - 1) do
			for j in 0..(@mMasuCnt - 1) do
				@mMasuSts[i][j] = @reversiConst.REVERSI_STS_NONE
			end
		end

		@mMasuSts[(@mMasuCnt >> 1) - 1][(@mMasuCnt >> 1) - 1]	= @reversiConst.REVERSI_STS_BLACK
		@mMasuSts[(@mMasuCnt >> 1) - 1][(@mMasuCnt >> 1)]		= @reversiConst.REVERSI_STS_WHITE
		@mMasuSts[(@mMasuCnt >> 1)][(@mMasuCnt >> 1) - 1]		= @reversiConst.REVERSI_STS_WHITE
		@mMasuSts[(@mMasuCnt >> 1)][(@mMasuCnt >> 1)]			= @reversiConst.REVERSI_STS_BLACK
		self.makeMasuSts(@reversiConst.REVERSI_STS_BLACK)
		self.makeMasuSts(@reversiConst.REVERSI_STS_WHITE)
		@mMasuHistCur = 0
		@mMasuStsOld = Marshal.load(Marshal.dump(@mMasuSts))
	end

	# Sets the stones, given as rows, and the moves [color, y, x] that led to them.
	def restore(stones, moves)
		stones.each_with_index { |row, y| row.each_with_index { |stone, x| @mMasuSts[y][x] = stone } }
		moves.each_with_index do |(color, y, x), i|
			@mMasuHist[i].color = color
			@mMasuHist[i].point.y = y
			@mMasuHist[i].point.x = x
		end
		@mMasuHistCur = moves.size
		self.makeMasuSts(@reversiConst.REVERSI_STS_BLACK)
		self.makeMasuSts(@reversiConst.REVERSI_STS_WHITE)
		@mMasuStsOld = Marshal.load(Marshal.dump(@mMasuSts))
	end

	# マスステータスを取得
	#
	# @param y 取得するマスのY座標
	# @param x 取得するマスのX座標
	# @return -1 : 失敗 それ以外 : マスステータス
	def getMasuSts(y,x)
		ret = -1
		if (self.checkPara(y, 0, @mMasuCnt - 1) == 0 && self.checkPara(x, 0, @mMasuCnt - 1) == 0) then
			ret = @mMasuSts[y][x]
		end
		return ret
	end

	# 以前のマスステータスを取得
	#
	# @param y 取得するマスのY座標
	# @param x 取得するマスのX座標
	# @return -1 : 失敗 それ以外 : マスステータス
	def getMasuStsOld(y, x)
		ret = -1
		if (self.checkPara(y, 0, @mMasuCnt - 1) == 0 && self.checkPara(x, 0, @mMasuCnt - 1) == 0) then
			ret = @mMasuStsOld[y][x]
		end
		return ret
	end

	# 指定座標に指定色を置けるかチェック
	#
	# @param color コマ色
	# @param y マスのY座標
	# @param x マスのX座標
	# @return 0 : 置けない 1 : 置ける 2 : 置けて、獲得コマ数が最も多い
	def getMasuStsEna(color, y, x)
		ret = 0
		if (self.checkPara(y,0,@mMasuCnt - 1) == 0 && self.checkPara(x,0,@mMasuCnt - 1) == 0) then
			if (color == @reversiConst.REVERSI_STS_BLACK) then
				ret = @mMasuStsEnaB[y][x]
			else
				ret = @mMasuStsEnaW[y][x]
			end
		end
		return ret
	end

	# 指定座標の獲得コマ数取得
	#
	# @param color コマ色
	# @param y マスのY座標
	# @param x マスのX座標
	# @return -1 : 失敗 それ以外 : 獲得コマ数
	def getMasuStsCnt(color, y, x)
		ret = -1
		if (self.checkPara(y,0,@mMasuCnt - 1) == 0 && self.checkPara(x,0,@mMasuCnt - 1) == 0) then
			if (color == @reversiConst.REVERSI_STS_BLACK) then
				ret = @mMasuStsCntB[y][x]
			else
				ret = @mMasuStsCntW[y][x]
			end
		end
		return ret
	end

	# 指定色が現在置ける場所があるかチェック
	#
	# @param color コマ色
	# @return 0 : ある それ以外 : ない
	def getColorEna(color)
		ret = -1
		for i in 0..(@mMasuCnt - 1) do
			for j in 0..(@mMasuCnt - 1) do
				if (self.getMasuStsEna(color,i,j) != 0) then
					ret = 0
					break
				end
			end
		end
		return ret
	end

	# ゲーム終了かチェック
	# @return 0 : 続行 それ以外 : ゲーム終了
	def getGameEndSts
		ret = 1
		if (self.getColorEna(@reversiConst.REVERSI_STS_BLACK) == 0) then
			ret = 0
		end
		if (self.getColorEna(@reversiConst.REVERSI_STS_WHITE) == 0) then
			ret = 0
		end
		return ret
	end

	# 指定座標にコマを置く
	#
	# @param color コマ色
	# @param y マスのY座標
	# @param x マスのX座標
	# @return 0 : 成功 それ以外 : 失敗
	def setMasuSts(color, y, x)
		ret = -1
		if (self.getMasuStsEna(color,y,x) != 0) then
			ret = 0
			@mMasuStsOld = Marshal.load(Marshal.dump(@mMasuSts))
			@mMasuSts[y][x] = color
			self.revMasuSts(color,y,x)
			self.makeMasuSts(@reversiConst.REVERSI_STS_BLACK)
			self.makeMasuSts(@reversiConst.REVERSI_STS_WHITE)
			# // *** 履歴保存 *** //
			if (@mMasuHistCur < (@mMasuCntMax * @mMasuCntMax)) then
				@mMasuHist[@mMasuHistCur].color = color
				@mMasuHist[@mMasuHistCur].point.y = y
				@mMasuHist[@mMasuHistCur].point.x = x
				@mMasuHistCur += 1
			end
		end
		return ret
	end

	# 指定座標にコマを強制的に置く
	#
	# @param color コマ色
	# @param y マスのY座標
	# @param x マスのX座標
	# @return 0 : 成功 それ以外 : 失敗
	def setMasuStsForcibly(color, y, x)
		ret = 0
		@mMasuStsOld = Marshal.load(Marshal.dump(@mMasuSts))
		@mMasuSts[y][x] = color
		return ret
	end

	# マスの数変更
	#
	# @param cnt マスの数
	# @return 0 : 成功 それ以外 : 失敗
	def setMasuCnt(cnt)
		ret = -1
		chg = 0
		if (checkPara(cnt,0,@mMasuCntMax) == 0) then
			if (@mMasuCnt != cnt) then
				chg = 1
			end
			@mMasuCnt = cnt
			ret = 0
			if (chg == 1) then
				self.reset()
			end
		end
		return ret
	end

	# ポイント座標取得
	#
	# @param color コマ色
	# @param num 置ける場所の番号(0から)
	# @return ポイント座標 nil : 失敗
	def getPoint(color,num)
		ret = nil
		if (self.checkPara(num,0,(@mMasuCnt * @mMasuCnt) - 1) == 0) then
			if(color == @reversiConst.REVERSI_STS_BLACK) then
				ret = @mMasuPointB[num]
			else
				ret = @mMasuPointW[num]
			end
		end
		return ret
	end

	# 置ける場所の数を取得
	#
	# @param color コマ色
	# @return 置ける場所の数
	def getPointCnt(color)
		ret = 0
		if (color == @reversiConst.REVERSI_STS_BLACK) then
			ret = @mMasuPointCntB
		else
			ret = @mMasuPointCntW
		end
		return ret
	end

	# コマ数取得
	#
	# @param color コマ色
	# @return コマ数
	def getBetCnt(color)
		ret = 0
		if (color == @reversiConst.REVERSI_STS_BLACK) then
			ret = @mMasuBetCntB
		else
			ret = @mMasuBetCntW
		end
		return ret
	end

	# 履歴取得
	#
	# @param num 履歴の番号(0から)
	# @return 履歴 nil : 失敗
	def getHistory(num)
		ret = nil
		if (self.checkPara(num,0,(@mMasuCnt * @mMasuCnt) - 1) == 0) then
			ret = @mMasuHist[num]
		end
		return ret
	end

	# 履歴数取得
	# @return 履歴数
	def getHistoryCnt()
		ret = @mMasuHistCur
		return ret
	end

	# 角の隣のマスから伸びる列で、自分のコマの先に相手のコマが続いていないか調べる
	#
	# @param color コマ色
	# @param y 角の隣のマスのY座標
	# @param x 角の隣のマスのX座標
	# @return 1 : 続いていない 0 : 続いている、または自分のコマがない
	def checkEdge(color,y,x)
		style = 0
		flg1 = 0
		flg2 = 0
		loop1 = 0
		loop2 = 0
		if (y == 0 && x == 1) then
			flg1 = 0
			flg2 = 0
			for loop1 in x..(@mMasuCnt - 1) do
				if (self.getMasuSts(y,loop1) == color) then
					flg1 = 1
				end
				if (flg1 == 1 && self.getMasuSts(y,loop1) == @reversiConst.REVERSI_STS_NONE) then
					break
				end
				if ((flg1 == 1) && (self.getMasuSts(y,loop1) != color) && (self.getMasuSts(y,loop1) != @reversiConst.REVERSI_STS_NONE)) then
					flg2 = 1
				end
			end
			if((flg1 == 1) && (flg2 == 0)) then
				style = 1
			end
		end
		if (y == 1 && x == 0) then
			flg1 = 0
			flg2 = 0
			for loop1 in y..(@mMasuCnt - 1) do
				if (self.getMasuSts(loop1,x) == color) then
					flg1 = 1
				end
				if (flg1 == 1 && self.getMasuSts(loop1,x) == @reversiConst.REVERSI_STS_NONE) then
					break
				end
				if ((flg1 == 1) && (self.getMasuSts(loop1,x) != color) && (self.getMasuSts(loop1,x) != @reversiConst.REVERSI_STS_NONE)) then
					flg2 = 1
				end
			end
			if ((flg1 == 1) && (flg2 == 0)) then
				style = 1
			end
		end
		if (y == 1 && x == 1) then
			flg1 = 0
			flg2 = 0
			for loop1 in y..(@mMasuCnt - 1) do
				if (self.getMasuSts(loop1,loop1) == color) then
					flg1 = 1
				end
				if (flg1 == 1 && self.getMasuSts(loop1,loop1) == @reversiConst.REVERSI_STS_NONE) then
					break
				end
				if ((flg1 == 1) && (self.getMasuSts(loop1,loop1) != color) && (self.getMasuSts(loop1,loop1) != @reversiConst.REVERSI_STS_NONE)) then
					flg2 = 1
				end
			end
			if ((flg1 == 1) && (flg2 == 0)) then
				style = 1
			end
		end
		if (y == 0 && x == (@mMasuCnt-2)) then
			flg1 = 0
			flg2 = 0
			for loop1 in 0..(x - 1) do
				loop1 = x - (loop1 + 1)
				if (self.getMasuSts(y,loop1) == color) then
					flg1 = 1
				end
				if (flg1 == 1 && self.getMasuSts(y,loop1) == @reversiConst.REVERSI_STS_NONE) then
					break
				end
				if ((flg1 == 1) && (self.getMasuSts(y,loop1) != color) && (self.getMasuSts(y,loop1) != @reversiConst.REVERSI_STS_NONE)) then
					flg2 = 1
				end
			end
			if ((flg1 == 1) && (flg2 == 0))
				style = 1
			end
		end
		if (y == 1 && x == (@mMasuCnt-1)) then
			flg1 = 0
			flg2 = 0
			for loop1 in y..(@mMasuCnt - 1) do
				if (self.getMasuSts(loop1,x) == color) then
					flg1 = 1
				end
				if (flg1 == 1 && self.getMasuSts(loop1,x) == @reversiConst.REVERSI_STS_NONE) then
					break
				end
				if ((flg1 == 1) && (self.getMasuSts(loop1,x) != color) && (self.getMasuSts(loop1,x) != @reversiConst.REVERSI_STS_NONE)) then
					flg2 = 1
				end
			end
			if ((flg1 == 1) && (flg2 == 0)) then
				style = 1
			end
		end
		if (y == 1 && x == (@mMasuCnt-2)) then
			flg1 = 0
			flg2 = 0
			loop2 = x
			for loop1 in y..(@mMasuCnt - 1) do
				if (self.getMasuSts(loop1,loop2) == color) then
					flg1 = 1
				end
				if (flg1 == 1 && self.getMasuSts(loop1,loop2) == @reversiConst.REVERSI_STS_NONE) then
					break
				end
				if ((flg1 == 1) && (self.getMasuSts(loop1,loop2) != color) && (self.getMasuSts(loop1,loop2) != @reversiConst.REVERSI_STS_NONE)) then
					flg2 = 1
				end
				loop2 -= 1
			end
			if ((flg1 == 1) && (flg2 == 0)) then
				style = 1
			end
		end
		if (y == (@mMasuCnt-2) && x == 0) then
			flg1 = 0
			flg2 = 0
			for loop1 in 0..(y - 1) do
				loop1 = y - (loop1 + 1)
				if (self.getMasuSts(loop1,x) == color) then
					flg1=1
				end
				if (flg1 == 1 && self.getMasuSts(loop1,x) == @reversiConst.REVERSI_STS_NONE) then
					break
				end
				if ((flg1 == 1) && (self.getMasuSts(loop1,x) != color) && (self.getMasuSts(loop1,x) != @reversiConst.REVERSI_STS_NONE)) then
					flg2 = 1
				end
			end
			if ((flg1 == 1) && (flg2 == 0)) then
				style = 1
			end
		end
		if (y == (@mMasuCnt-1) && x == 1) then
			flg1 = 0
			flg2 = 0
			for loop1 in x..(@mMasuCnt - 1) do
				if (self.getMasuSts(y,loop1) == color) then
					flg1 = 1
				end
				if (flg1 == 1 && self.getMasuSts(y,loop1) == @reversiConst.REVERSI_STS_NONE) then
					break
				end
				if ((flg1 == 1) && (self.getMasuSts(y,loop1) != color) && (self.getMasuSts(y,loop1) != @reversiConst.REVERSI_STS_NONE)) then
					flg2 = 1
				end
			end
			if ((flg1 == 1) && (flg2 == 0)) then
				style = 1
			end
		end
		if (y == (@mMasuCnt-2) && x == 1) then
			flg1 = 0
			flg2 = 0
			loop2 = x + 1
			for loop1 in 0..(y - 1) do
				loop1 = y - (loop1 + 1)
				if (self.getMasuSts(loop1,loop2) == color) then
					flg1 = 1
				end
				if (flg1 == 1 && self.getMasuSts(loop1,loop2) == @reversiConst.REVERSI_STS_NONE) then
					break
				end
				if ((flg1 == 1) && (self.getMasuSts(loop1,loop2) != color) && (self.getMasuSts(loop1,loop2) != @reversiConst.REVERSI_STS_NONE)) then
					flg2 = 1
				end
				loop2 += 1
			end
			if ((flg1 == 1) && (flg2 == 0)) then
				style = 1
			end
		end
		if (y == (@mMasuCnt-2) && x == (@mMasuCnt-1)) then
			flg1 = 0
			flg2 = 0
			for loop1 in 0..(y - 1) do
				loop1 = y - (loop1 + 1)
				if (self.getMasuSts(loop1,x) == color) then
					flg1 = 1
				end
				if (flg1 == 1 && self.getMasuSts(loop1,x) == @reversiConst.REVERSI_STS_NONE) then
					break
				end
				if ((flg1 == 1) && (self.getMasuSts(loop1,x) != color) && (self.getMasuSts(loop1,x) != @reversiConst.REVERSI_STS_NONE)) then
					flg2 = 1
				end
			end
			if ((flg1 == 1) && (flg2 == 0)) then
				style = 1
			end
		end
		if (y == (@mMasuCnt-1) && x == (@mMasuCnt-2)) then
			flg1 = 0
			flg2 = 0
			for loop1 in 0..(x - 1) do
				loop1 = x - (loop1 + 1)
				if (self.getMasuSts(y,loop1) == color) then
					flg1 = 1
				end
				if (flg1 == 1 && self.getMasuSts(y,loop1) == @reversiConst.REVERSI_STS_NONE) then
					break
				end
				if ((flg1 == 1) && (self.getMasuSts(y,loop1) != color) && (self.getMasuSts(y,loop1) != @reversiConst.REVERSI_STS_NONE)) then
					flg2 = 1
				end
			end
			if ((flg1 == 1) && (flg2 == 0)) then
				style = 1
			end
		end
		if (y == (@mMasuCnt-2) && x == (@mMasuCnt-2)) then
			flg1 = 0
			flg2 = 0
			loop2 = x - 1
			for loop1 in 0..(y - 1) do
				loop1 = y - (loop1 + 1)
				if (self.getMasuSts(loop1,loop2) == color) then
					flg1 = 1
				end
				if (flg1 == 1 && self.getMasuSts(loop1,loop2) == @reversiConst.REVERSI_STS_NONE) then
					break
				end
				if ((flg1 == 1) && (self.getMasuSts(loop1,loop2) != color) && (self.getMasuSts(loop1,loop2) != @reversiConst.REVERSI_STS_NONE)) then
					flg2 = 1
				end
				loop2 -= 1
			end
			if ((flg1 == 1) && (flg2 == 0)) then
				style = 1
			end
		end
		return style
	end

	# 指定座標が角か取得
	#
	# @param y Y座標
	# @param x X座標
	# @return 0 : 当てはまる それ以外 : 当てはまらない
	def getEdgeSideZero(y, x)
		ret = -1
		if (\
				(y == 0 && x == 0)\
			||	(y == 0 && x == (@mMasuCnt-1))\
			||	(y == (@mMasuCnt-1) && x == 0)\
			||	(y == (@mMasuCnt-1) && x == (@mMasuCnt-1))\
		) then
			ret = 0
		end
		return ret
	end

	# 指定座標が角の一つ手前か取得
	#
	# @param y Y座標
	# @param x X座標
	# @return 0 : 当てはまる それ以外 : 当てはまらない
	def getEdgeSideOne(y, x)
		ret = -1
		if(\
				(y == 0 && x == 1)\
			||	(y == 0 && x == (@mMasuCnt-2))\
			||	(y == 1 && x == 0)\
			||	(y == 1 && x == 1)\
			||	(y == 1 && x == (@mMasuCnt-2))\
			||	(y == 1 && x == (@mMasuCnt-1))\
			||	(y == (@mMasuCnt-2) && x == 0)\
			||	(y == (@mMasuCnt-2) && x == 1)\
			||	(y == (@mMasuCnt-2) && x == (@mMasuCnt-2))\
			||	(y == (@mMasuCnt-2) && x == (@mMasuCnt-1))\
			||	(y == (@mMasuCnt-1) && x == 1)\
			||	(y == (@mMasuCnt-1) && x == (@mMasuCnt-2))\
		) then
			ret = 0
		end
		return ret
	end

	# 指定座標が角の二つ手前か取得
	#
	# @param y Y座標
	# @param x X座標
	# @return 0 : 当てはまる それ以外 : 当てはまらない
	def getEdgeSideTwo(y, x)
		ret = -1
		if(\
				(y == 0 && x == 2)\
			||	(y == 0 && x == (@mMasuCnt-3))\
			||	(y == 2 && x == 0)\
			||	(y == 2 && x == 2)\
			||	(y == 2 && x == (@mMasuCnt-3))\
			||	(y == 2 && x == (@mMasuCnt-1))\
			||	(y == (@mMasuCnt-3) && x == 0)\
			||	(y == (@mMasuCnt-3) && x == 2)\
			||	(y == (@mMasuCnt-3) && x == (@mMasuCnt-3))\
			||	(y == (@mMasuCnt-3) && x == (@mMasuCnt-1))\
			||	(y == (@mMasuCnt-1) && x == 2)\
			||	(y == (@mMasuCnt-1) && x == (@mMasuCnt-3))\
		) then
			ret = 0
		end
		return ret
	end

	# 指定座標が角の三つ以上手前か取得
	#
	# @param y Y座標
	# @param x X座標
	# @return 0 : 当てはまる それ以外 : 当てはまらない
	def getEdgeSideThree(y, x)
		ret = -1
		if(\
				(y == 0 && (3 <= x && x <= (@mMasuCnt-4)))\
			||	((3 <= y && y <= (@mMasuCnt-4)) && x == 0)\
			||	(y == (@mMasuCnt-1) && (3 <= x && x <= (@mMasuCnt-4)))\
			||	((3 <= y && y <= (@mMasuCnt-4)) && x == (@mMasuCnt-1))\
		) then
			ret = 0
		end
		return ret
	end

	#private

	# 各コマの置ける場所等のステータス作成
	#
	# @param color ステータスを作成するコマ
	# @return [void]
	def makeMasuSts(color)
		flg = 0
		okflg = 0
		cnt1 = 0
		cnt2 = 0
		count1 = 0
		count2 = 0
		ret = -1
		countMax = 0
		loop1 = 0
		for i in 0..(@mMasuCnt - 1) do
			for j in 0..(@mMasuCnt - 1) do
				if (color == @reversiConst.REVERSI_STS_BLACK) then
					@mMasuStsEnaB[i][j] = 0
					@mMasuStsCntB[i][j] = 0
				else
					@mMasuStsEnaW[i][j] = 0
					@mMasuStsCntW[i][j] = 0
				end
			end
		end

		loop1 = @mMasuCnt * @mMasuCnt
		for i in 0..(loop1 - 1) do
			if (color == @reversiConst.REVERSI_STS_BLACK) then
				@mMasuPointB[i].x = 0
				@mMasuPointB[i].y = 0
			else
				@mMasuPointW[i].x = 0
				@mMasuPointW[i].y = 0
			end
		end
		if (color == @reversiConst.REVERSI_STS_BLACK) then
			@mMasuPointCntB	= 0
		else
			@mMasuPointCntW	= 0
		end
		@mMasuBetCntB = 0
		@mMasuBetCntW = 0

		for i in 0..(@mMasuCnt - 1) do
			for j in 0..(@mMasuCnt - 1) do
				okflg = 0
				count2 = 0
				if (@mMasuSts[i][j] == @reversiConst.REVERSI_STS_NONE) then
					# // 何も置かれていないマスなら
					cnt1 = i
					count1 = flg = 0
					# // *** 上方向を調べる *** //
					while ((cnt1 > 0) && (@mMasuSts[cnt1-1][j] != @reversiConst.REVERSI_STS_NONE && @mMasuSts[cnt1-1][j] != color)) do
						flg = 1
						cnt1 -= 1
						count1 += 1
					end
					if ((cnt1 > 0) && (flg == 1) && (@mMasuSts[cnt1-1][j] == color)) then
						okflg = 1
						count2 += count1
					end
					cnt1 = i
					count1 = flg = 0
					# // *** 下方向を調べる *** //
					while ((cnt1 < (@mMasuCnt-1)) && (@mMasuSts[cnt1+1][j] != @reversiConst.REVERSI_STS_NONE && @mMasuSts[cnt1+1][j] != color)) do
						flg = 1
						cnt1 += 1
						count1 += 1
					end
					if ((cnt1 < (@mMasuCnt-1)) && (flg == 1) && (@mMasuSts[cnt1+1][j] == color)) then
						okflg = 1
						count2 += count1
					end
					cnt2 = j
					count1 = flg = 0
					# // *** 右方向を調べる *** //
					while ((cnt2 < (@mMasuCnt-1)) && (@mMasuSts[i][cnt2+1] != @reversiConst.REVERSI_STS_NONE && @mMasuSts[i][cnt2+1] != color)) do
						flg = 1
						cnt2 += 1
						count1 += 1
					end
					if ((cnt2 < (@mMasuCnt-1)) && (flg == 1) && (@mMasuSts[i][cnt2+1] == color)) then
						okflg = 1
						count2 += count1
					end
					cnt2 = j
					count1 = flg = 0
					# // *** 左方向を調べる *** //
					while ((cnt2 > 0) && (@mMasuSts[i][cnt2-1] != @reversiConst.REVERSI_STS_NONE && @mMasuSts[i][cnt2-1] != color)) do
						flg = 1
						cnt2 -= 1
						count1 += 1
					end
					if ((cnt2 > 0) && (flg == 1) && (@mMasuSts[i][cnt2-1] == color)) then
						okflg = 1
						count2 += count1
					end
					cnt2 = j
					cnt1 = i
					count1 = flg = 0
					# // *** 右上方向を調べる *** //
					while (((cnt2 < (@mMasuCnt-1)) && (cnt1 > 0)) && (@mMasuSts[cnt1-1][cnt2+1] != @reversiConst.REVERSI_STS_NONE && @mMasuSts[cnt1-1][cnt2+1] != color)) do
						flg = 1
						cnt1 -= 1
						cnt2 += 1
						count1 += 1
					end
					if (((cnt2 < (@mMasuCnt-1)) && (cnt1 > 0)) && (flg == 1) && (@mMasuSts[cnt1-1][cnt2+1] == color)) then
						okflg = 1
						count2 += count1
					end
					cnt2 = j
					cnt1 = i
					count1 = flg = 0
					# // *** 左上方向を調べる *** //
					while (((cnt2 > 0) && (cnt1 > 0)) && (@mMasuSts[cnt1-1][cnt2-1] != @reversiConst.REVERSI_STS_NONE && @mMasuSts[cnt1-1][cnt2-1] != color)) do
						flg = 1
						cnt1 -= 1
						cnt2 -= 1
						count1 += 1
					end
					if (((cnt2 > 0) && (cnt1 > 0)) && (flg == 1) && (@mMasuSts[cnt1-1][cnt2-1] == color)) then
						okflg = 1
						count2 += count1
					end
					cnt2 = j
					cnt1 = i
					count1 = flg = 0
					#// *** 右下方向を調べる *** //
					while (((cnt2 < (@mMasuCnt-1)) && (cnt1 < (@mMasuCnt-1))) && (@mMasuSts[cnt1+1][cnt2+1] != @reversiConst.REVERSI_STS_NONE && @mMasuSts[cnt1+1][cnt2+1] != color)) do
						flg = 1
						cnt1 += 1
						cnt2 += 1
						count1 += 1
					end
					if (((cnt2 < (@mMasuCnt-1)) && (cnt1 < (@mMasuCnt-1))) && (flg == 1) && (@mMasuSts[cnt1+1][cnt2+1] == color)) then
						okflg = 1
						count2 += count1
					end
					cnt2 = j
					cnt1 = i
					count1 = flg = 0
					# // *** 左下方向を調べる *** //
					while (((cnt2 > 0) && (cnt1 < (@mMasuCnt-1))) && (@mMasuSts[cnt1+1][cnt2-1] != @reversiConst.REVERSI_STS_NONE && @mMasuSts[cnt1+1][cnt2-1] != color)) do
						flg = 1
						cnt1 += 1
						cnt2 -= 1
						count1 += 1
					end
					if (((cnt2 > 0) && (cnt1 < (@mMasuCnt-1))) && (flg == 1) && (@mMasuSts[cnt1+1][cnt2-1] == color)) then
						okflg = 1
						count2 += count1
					end
					if (okflg == 1) then
						if (color == @reversiConst.REVERSI_STS_BLACK) then
							@mMasuStsEnaB[i][j] = 1
							@mMasuStsCntB[i][j] = count2
							# // *** 置ける場所をリニアに保存、置けるポイント数も保存 *** //
							@mMasuPointB[@mMasuPointCntB].y = i
							@mMasuPointB[@mMasuPointCntB].x = j
							@mMasuPointCntB += 1
						else
							@mMasuStsEnaW[i][j] = 1
							@mMasuStsCntW[i][j] = count2
							# // *** 置ける場所をリニアに保存、置けるポイント数も保存 *** //
							@mMasuPointW[@mMasuPointCntW].y = i
							@mMasuPointW[@mMasuPointCntW].x = j
							@mMasuPointCntW += 1
						end
						ret = 0
						if (countMax < count2) then
							countMax = count2
						end
					end
				elsif (@mMasuSts[i][j] == @reversiConst.REVERSI_STS_BLACK) then
					@mMasuBetCntB += 1
				elsif (@mMasuSts[i][j] == @reversiConst.REVERSI_STS_WHITE) then
					@mMasuBetCntW += 1
				end
			end
		end

		# // *** 一番枚数を獲得できるマスを設定 *** //
		for i in 0..(@mMasuCnt - 1) do
			for j in 0..(@mMasuCnt - 1) do
				if (color == @reversiConst.REVERSI_STS_BLACK) then
					if (@mMasuStsEnaB[i][j] != 0 && @mMasuStsCntB[i][j] == countMax) then
						@mMasuStsEnaB[i][j] = 2
					end
				else
					if (@mMasuStsEnaW[i][j] != 0 && @mMasuStsCntW[i][j] == countMax) then
						@mMasuStsEnaW[i][j] = 2
					end
				end
			end
		end
		return ret
	end

	# コマをひっくり返す
	#
	# @param color ひっくり返す元コマ
	# @param y ひっくり返す元コマのY座標
	# @param x ひっくり返す元コマのX座標
	# @return [void]
	def revMasuSts(color, y, x)
		cnt1 = 0
		cnt2 = 0
		rcnt1 = 0
		rcnt2 = 0
		flg = 0
		# // *** 左方向にある駒を調べる *** //
		flg = 0
		cnt1 = x
		cnt2 = y
		while (cnt1 > 0) do
			if (@mMasuSts[cnt2][cnt1-1] != @reversiConst.REVERSI_STS_NONE && @mMasuSts[cnt2][cnt1-1] != color) then
				# // *** プレイヤー以外の色の駒があるなら *** //
				cnt1 -= 1
			elsif (@mMasuSts[cnt2][cnt1-1] == color) then
				flg = 1
				break
			elsif (@mMasuSts[cnt2][cnt1-1] == @reversiConst.REVERSI_STS_NONE) then
				break
			end
		end
		if (flg == 1) then
			# // *** 駒をひっくり返す *** //
			rcnt1 = cnt1
			while (rcnt1 < x) do
				@mMasuSts[cnt2][rcnt1] = color
				rcnt1 += 1
			end
		end

		# // *** 右方向にある駒を調べる *** //
		flg = 0
		cnt1 = x
		cnt2 = y
		while (cnt1 < (@mMasuCnt-1)) do
			if (@mMasuSts[cnt2][cnt1+1] != @reversiConst.REVERSI_STS_NONE && @mMasuSts[cnt2][cnt1+1] != color) then
				# // *** プレイヤー以外の色の駒があるなら *** //
				cnt1 += 1
			elsif (@mMasuSts[cnt2][cnt1+1] == color) then
				flg = 1
				break
			elsif (@mMasuSts[cnt2][cnt1+1] == @reversiConst.REVERSI_STS_NONE) then
				break
			end
		end
		if (flg == 1) then
			# // *** 駒をひっくり返す *** //
			rcnt1 = cnt1
			while (rcnt1 > x) do
				@mMasuSts[cnt2][rcnt1] = color
				rcnt1 -= 1
			end
		end

		# // *** 上方向にある駒を調べる *** //
		flg = 0
		cnt1 = x
		cnt2 = y
		while (cnt2 > 0) do
			if (@mMasuSts[cnt2-1][cnt1] != @reversiConst.REVERSI_STS_NONE && @mMasuSts[cnt2-1][cnt1] != color) then
				# // *** プレイヤー以外の色の駒があるなら *** //
				cnt2 -= 1
			elsif (@mMasuSts[cnt2-1][cnt1] == color) then
				flg = 1
				break
			elsif (@mMasuSts[cnt2-1][cnt1] == @reversiConst.REVERSI_STS_NONE) then
				break
			end
		end
		if (flg == 1) then
			# // *** 駒をひっくり返す *** //
			rcnt1 = cnt2
			while (rcnt1 < y) do
				@mMasuSts[rcnt1][cnt1] = color
				rcnt1 += 1
			end
		end

		# // *** 下方向にある駒を調べる *** //
		flg = 0
		cnt1 = x
		cnt2 = y
		while (cnt2 < (@mMasuCnt-1)) do
			if (@mMasuSts[cnt2+1][cnt1] != @reversiConst.REVERSI_STS_NONE && @mMasuSts[cnt2+1][cnt1] != color) then
				# // *** プレイヤー以外の色の駒があるなら *** //
				cnt2 += 1
			elsif (@mMasuSts[cnt2+1][cnt1] == color) then
				flg = 1
				break
			elsif (@mMasuSts[cnt2+1][cnt1] == @reversiConst.REVERSI_STS_NONE) then
				break
			end
		end
		if (flg == 1) then
			# // *** 駒をひっくり返す *** //
			rcnt1 = cnt2
			while (rcnt1 > y) do
				@mMasuSts[rcnt1][cnt1] = color
				rcnt1 -= 1
			end
		end

		# // *** 左上方向にある駒を調べる *** //
		flg = 0
		cnt1 = x
		cnt2 = y
		while (cnt2 > 0 && cnt1 > 0) do
			if (@mMasuSts[cnt2-1][cnt1-1] != @reversiConst.REVERSI_STS_NONE && @mMasuSts[cnt2-1][cnt1-1] != color) then
				#// *** プレイヤー以外の色の駒があるなら *** //
				cnt2 -= 1
				cnt1 -= 1
			elsif (@mMasuSts[cnt2-1][cnt1-1] == color) then
				flg = 1
				break
			elsif (@mMasuSts[cnt2-1][cnt1-1] == @reversiConst.REVERSI_STS_NONE) then
				break
			end
		end
		if (flg == 1) then
			# // *** 駒をひっくり返す *** //
			rcnt1 = cnt2
			rcnt2 = cnt1
			while ((rcnt1 < y) && (rcnt2 < x)) do
				@mMasuSts[rcnt1][rcnt2] = color
				rcnt1 += 1
				rcnt2 += 1
			end
		end

		# // *** 左下方向にある駒を調べる *** //
		flg = 0
		cnt1 = x
		cnt2 = y
		while (cnt2 < (@mMasuCnt-1) && cnt1 > 0) do
			if (@mMasuSts[cnt2+1][cnt1-1] != @reversiConst.REVERSI_STS_NONE && @mMasuSts[cnt2+1][cnt1-1] != color) then
				# // *** プレイヤー以外の色の駒があるなら *** //
				cnt2 += 1
				cnt1 -= 1
			elsif (@mMasuSts[cnt2+1][cnt1-1] == color) then
				flg = 1
				break
			elsif (@mMasuSts[cnt2+1][cnt1-1] == @reversiConst.REVERSI_STS_NONE) then
				break
			end
		end
		if (flg == 1) then
			# // *** 駒をひっくり返す *** //
			rcnt1 = cnt2
			rcnt2 = cnt1
			while ((rcnt1 > y) && (rcnt2 < x)) do
				@mMasuSts[rcnt1][rcnt2] = color
				rcnt1 -= 1
				rcnt2 += 1
			end
		end

		# // *** 右上方向にある駒を調べる *** //
		flg = 0
		cnt1 = x
		cnt2 = y
		while (cnt2 > 0 && cnt1 < (@mMasuCnt-1)) do
			if (@mMasuSts[cnt2-1][cnt1+1] != @reversiConst.REVERSI_STS_NONE && @mMasuSts[cnt2-1][cnt1+1] != color) then
				# // *** プレイヤー以外の色の駒があるなら *** //
				cnt2 -= 1
				cnt1 += 1
			elsif (@mMasuSts[cnt2-1][cnt1+1] == color) then
				flg = 1
				break
			elsif (@mMasuSts[cnt2-1][cnt1+1] == @reversiConst.REVERSI_STS_NONE) then
				break
			end
		end
		if (flg == 1) then
			# // *** 駒をひっくり返す *** //
			rcnt1 = cnt2
			rcnt2 = cnt1
			while ((rcnt1 < y) && (rcnt2 > x)) do
				@mMasuSts[rcnt1][rcnt2] = color
				rcnt1 += 1
				rcnt2 -= 1
			end
		end

		# // *** 右下方向にある駒を調べる *** //
		flg = 0
		cnt1 = x
		cnt2 = y
		while (cnt2 < (@mMasuCnt-1) && cnt1 < (@mMasuCnt-1)) do
			if (@mMasuSts[cnt2+1][cnt1+1] != @reversiConst.REVERSI_STS_NONE && @mMasuSts[cnt2+1][cnt1+1] != color) then
				# // *** プレイヤー以外の色の駒があるなら *** //
				cnt2 += 1
				cnt1 += 1
			elsif (@mMasuSts[cnt2+1][cnt1+1] == color) then
				flg = 1
				break
			elsif (@mMasuSts[cnt2+1][cnt1+1] == @reversiConst.REVERSI_STS_NONE) then
				break
			end
		end
		if (flg == 1) then
			# // *** 駒をひっくり返す *** //
			rcnt1 = cnt2
			rcnt2 = cnt1
			while((rcnt1 > y) && (rcnt2 > x)) do
				@mMasuSts[rcnt1][rcnt2] = color
				rcnt1 -= 1
				rcnt2 -= 1
			end
		end
	end

	# パラメーター範囲チェック
	#
	# @param para チェックパラメーター
	# @param min パラメーター最小値
	# @param max パラメーター最大値
	# @return 0 : 成功 それ以外 : 失敗
	def checkPara(para, min, max)
		ret = -1
		if (min <= para && para <= max) then
			ret = 0
		end
		return ret
	end
end