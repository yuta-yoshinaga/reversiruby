# Writes a game as text for the cookie, and reads it back. The text holds the
# settings and the moves; everything else follows from them. The player can edit
# it, so reading rejects everything that cannot happen in a game.
#
# FORMAT names the order of the fields. Add a new one for other fields and keep
# reading the one before it, so that a deploy does not end the games in progress.
module ReversiSave
	# The number of the format that dump writes.
	FORMAT = "1"
	# The settings in the text, in this order.
	FIELDS = ["mMode", "mType", "mPlayer", "mAssist", "mGameSpd", "mEndAnim", "mMasuCnt", "mEndDrawInterVal", "mEndInterVal"].freeze

	# Returns the text for a game.
	def self.dump(game)
		settings = FIELDS.map { |name| game.mSetting.public_send(name) }
		moves = game.moves.map { |_, y, x| y.to_s(36) + x.to_s(36) }.join
		[FORMAT, *settings, game.mUndone, moves].join(".")
	end

	# Returns the game, or nil when the text does not hold one.
	def self.load(text)
		return nil unless text.is_a?(String) && text.ascii_only?
		format, *numbers, undone, moves = text.split(".", -1)
		return nil unless format == FORMAT && numbers.size == FIELDS.size && ["0", "1"].include?(undone)
		return nil unless numbers.all? { |number| number.match?(/\A\d{1,5}\z/) } && moves.match?(/\A([0-9a-z]{2})*\z/)

		game = ReversiPlay.new
		FIELDS.zip(numbers.map(&:to_i)) do |name, number|
			return nil unless ReversiSetting::ALLOWED.fetch(name).cover?(number)
			game.mSetting.public_send("#{name}=", number)
		end
		return nil unless game.restore(moves.scan(/../).map { |square| square.chars.map { |digit| digit.to_i(36) } })
		game.mUndone = undone.to_i
		game
	end
end
