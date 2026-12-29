# Looks for the best move with alpha-beta search, one move deeper each time.
#
# A budget limits the squares it looks at. It counts work instead of time, so
# that the CPU plays alike on every machine. In production the speed depends on
# YJIT, which Rails turns on there.
class ReversiSearch
	# How many squares the strong CPU looks at for a move.
	BUDGET = 300_000
	# The fairly strong CPU gets a small part that grows with the board. One budget for
	# all boards would make it weak on a large board and nearly perfect on a small one.
	FAIR_BUDGET_PER_SQUARE = 100

	# More than every value of a board.
	INFINITY = 1 << 30
	# A stone more at the end of the game outweighs every estimate.
	STONE_VALUE = 100_000
	# The value of a move more to choose from.
	MOBILITY_VALUE = 6
	# The value of the squares beside a corner once the corner is taken.
	SAFE_VALUE = 8

	# The budget for a move of the CPU, where turn counts its moves in one reply from 0. The CPU
	# moves again while the player has to pass, so the budgets shrink to keep the reply quick.
	def self.budget(size, turn, fair)
		(fair ? [BUDGET, FAIR_BUDGET_PER_SQUARE * size * size].min : BUDGET) >> turn
	end

	# Prepares a search on the board that stops when the budget is used up.
	def initialize(board, budget)
		@board = board
		@stones = board.stones
		@budget = budget
		@exhausted = false
		@values = Array.new(@stones.size, 0)
		@corners = Array.new(@stones.size) # the corner beside a square, or nil
		board.size.times { |y| board.size.times { |x| rate(y, x) } }
		# The most valuable squares first, so that the search can skip more of the others.
		@squares = board.squares.sort_by.with_index { |square, i| [-@values[square], i] }
		@count = @squares.size
	end

	# Returns the moves that lead to the best position for color. They are the result of the
	# last depth that the budget allowed to finish. The shallowest depth always finishes.
	def best(moves, color)
		order = moves
		result = moves
		@squares.count { |square| @stones[square] == 0 }.times do |depth|
			equal = []
			value = -INFINITY
			order.each do |move|
				flipped = @board.play(move, color)
				# The window lets a move that is just as good through.
				score = -search(3 - color, depth, -INFINITY, 1 - value)
				@board.take_back(move, color, flipped)
				return result if @exhausted && depth > 0
				if score > value
					value = score
					equal = []
				end
				equal << move if score == value
			end
			result = equal
			break if @exhausted
			order = result + (order - result)
		end
		result
	end

	private

	# Rates a square by its distance to the edges, for boards of any size. A stone beside an
	# empty corner helps the opponent to take that corner.
	def rate(y, x)
		last = @board.size - 1
		near, far = [[y, last - y].min, [x, last - x].min].minmax
		square = @board.at(y, x)
		@values[square] =
			if far == 0 then 100
			elsif far == 1 then near == 1 ? -50 : -25
			elsif near == 0 then 8
			elsif near == 1 then -2
			else 1
			end
		@corners[square] = @board.at(y > 1 ? last : 0, x > 1 ? last : 0) if far == 1
	end

	# The value of the board for color, who moves next.
	def search(color, depth, alpha, beta)
		return estimate(color) if depth == 0
		spend
		return 0 if @exhausted # best ignores this search
		board = @board
		stones = @stones
		squares = @squares
		count = @count
		other = 3 - color
		value = -INFINITY
		moved = false
		k = 0
		while k < count
			square = squares[k]
			k += 1
			next if stones[square] != 0
			flipped = board.play(square, color)
			next unless flipped
			moved = true
			score = -search(other, depth - 1, -beta, -alpha)
			board.take_back(square, color, flipped)
			return 0 if @exhausted
			value = score if score > value
			alpha = value if value > alpha
			break if alpha >= beta
		end
		return value if moved
		return -search(other, depth, -beta, -alpha) if board.can_move?(other)
		lead(color) * STONE_VALUE
	end

	# Counts the squares of one look at the board, and notes when the budget is used up.
	def spend
		@budget -= @count
		@exhausted = true if @budget < 0
	end

	# Rates the squares both colors hold and the number of moves they can choose from.
	def estimate(color)
		spend
		board = @board
		stones = @stones
		squares = @squares
		count = @count
		other = 3 - color
		value = 0
		own_moves = 0
		other_moves = 0
		k = 0
		while k < count
			square = squares[k]
			stone = stones[square]
			if stone == 0
				own_moves += 1 if board.legal?(square, color)
				other_moves += 1 if board.legal?(square, other)
			else
				corner = @corners[square]
				worth = corner && stones[corner] != 0 ? SAFE_VALUE : @values[square]
				value += stone == color ? worth : -worth
			end
			k += 1
		end
		return lead(color) * STONE_VALUE if own_moves == 0 && other_moves == 0
		value + MOBILITY_VALUE * (own_moves - other_moves)
	end

	# How many stones more color has.
	def lead(color)
		@stones.count(color) - @stones.count(3 - color)
	end
end
