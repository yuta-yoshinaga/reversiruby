# Lists the objects without a description, and fails when there is one. `yard stats` is
# not enough: YARD writes a sentence for an attribute without one, and a return value
# for a method such as legal?, and then counts them as described.
require "yard"

YARD::Registry.load!(ARGV.fetch(0))
objects = YARD::Registry.all(:class, :module, :constant, :method)
missing = objects.select do |object|
  text = object.docstring.to_s.strip
  text.empty? || text.match?(/\A(Returns the value of|Sets the) attribute \w+\.?\z/)
end
missing.each { |object| puts "#{object.file}:#{object.line}: #{object.path} has no description" }
puts "#{objects.size} objects, #{missing.size} without a description"
exit 1 if objects.empty? || missing.any?
