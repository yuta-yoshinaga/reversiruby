# A board that only knows the stones and the rules, for work that the Reversi
# class is too slow for. The stones are in one array with a border around them,
# so that a line of stones always ends inside the array.
class ReversiBoard
	# An empty square.
	NONE = 0
	# A black stone. White is 2.
	BLACK = 1
	# The border around the board.
	OUTSIDE = -1

	# How many squares a side has.
	attr_reader :size
	# The places of all squares in the array.
	attr_reader :squares
	# The array with the stones and the border.
	attr_reader :stones

	# Colors are 1 and 2, as in ReversiConst.
	def self.opponent(color) = 3 - color

	# Sets up the opening.
	def initialize(size)
		@size = size
		@stride = size + 2
		@stones = Array.new(@stride * @stride, OUTSIDE)
		@squares = (0...size).flat_map { |y| (0...size).map { |x| at(y, x) } }
		@squares.each { |square| @stones[square] = NONE }
		@steps = [-@stride - 1, -@stride, -@stride + 1, -1, 1, @stride - 1, @stride, @stride + 1]
		middle = size >> 1
		@stones[at(middle - 1, middle - 1)] = @stones[at(middle, middle)] = BLACK
		@stones[at(middle - 1, middle)] = @stones[at(middle, middle - 1)] = ReversiBoard.opponent(BLACK)
	end

	# A board with these stones, given as rows.
	def self.from_rows(rows)
		board = new(rows.size)
		board.squares.zip(rows.flatten) { |square, stone| board.stones[square] = stone }
		board
	end

	# The place of a square in the array.
	def at(y, x) = (y + 1) * @stride + x + 1

	# The stone at a place, or NONE.
	def stone(y, x) = @stones[at(y, x)]

	# The stones as rows.
	def rows = Array.new(@size) { |y| @stones[at(y, 0), @size] }

	# Whether the color can place a stone on the square.
	def legal?(square, color)
		stones = @stones
		return false if stones[square] != NONE
		other = 3 - color
		steps = @steps
		k = 0
		while k < 8
			step = steps[k]
			i = square + step
			if stones[i] == other
				i += step while stones[i] == other
				return true if stones[i] == color
			end
			k += 1
		end
		false
	end

	# Whether the color has a legal move.
	def can_move?(color) = @squares.any? { |square| legal?(square, color) }

	# Places a stone and returns the squares it turned. An illegal move returns nil and changes nothing.
	def play(square, color)
		stones = @stones
		return nil if stones[square] != NONE
		other = 3 - color
		steps = @steps
		flipped = nil
		k = 0
		while k < 8
			step = steps[k]
			i = square + step
			if stones[i] == other
				i += step while stones[i] == other
				if stones[i] == color
					flipped ||= []
					i -= step
					while i != square
						stones[i] = color
						flipped << i
						i -= step
					end
				end
			end
			k += 1
		end
		stones[square] = color if flipped
		flipped
	end

	# Undoes a play that returned flipped.
	def take_back(square, color, flipped)
		stones = @stones
		other = 3 - color
		i = flipped.length - 1
		while i >= 0
			stones[flipped[i]] = other
			i -= 1
		end
		stones[square] = NONE
	end

	# Plays the squares [y, x] from the opening and returns the board, the moves as
	# [color, y, x], and the color to move next. A color without a legal move passes.
	# It returns nil when a move is illegal.
	def self.replay(size, squares)
		board = new(size)
		color = BLACK
		moves = squares.map do |y, x|
			return nil unless y.between?(0, size - 1) && x.between?(0, size - 1)
			square = board.at(y, x)
			unless board.play(square, color)
				return nil if board.can_move?(color)
				color = opponent(color)
				return nil unless board.play(square, color)
			end
			move = [color, y, x]
			color = opponent(color)
			move
		end
		color = opponent(color) unless board.can_move?(color)
		[board, moves, color]
	end
end
