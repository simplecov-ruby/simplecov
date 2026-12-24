# frozen_string_literal: true

require "ripper"

module SimpleCov
  # Reads with Ripper what SimpleCov otherwise reads with Prism, for a Ruby whose
  # Prism cannot load (JRuby on Windows). `Directive` and `RubyDataParser` have to
  # answer there too: ignoring a directive would quietly change the coverage a
  # project reports, and a stored branch or method key has no other reading.
  #
  # Nothing loads this file where Prism loads.
  module RipperFallback
    extend self

    # The line, byte column, and text of each `#` comment.
    def comments(source)
      Ripper.lex(source).filter_map do |(line_number, column), type, text|
        [line_number, column, text.chomp] if type.equal?(:on_comment)
      end
    end

    # The values in an array literal, or nil when `str` isn't one array literal
    # and nothing else.
    def array_values(str)
      # Ripper wraps what it parsed in a `:program` node holding the statements,
      # and answers nil for input Ruby can't parse at all.
      _program, statements = Ripper.sexp(str)
      first_statement, *extra = statements
      type, elements = first_statement
      return unless extra.empty? && type.equal?(:array)

      Array(elements).map { |element| value(element) }
    end

    private

    # Each `when` already knows the node's shape, so the values read straight out
    # of it rather than through a second dispatch.
    def value(node)
      case node.fetch(0)
      when :@int then Integer(node.fetch(1))
      when :unary then -Integer(node.fetch(2).fetch(1)) # `-2`
      when :symbol_literal, :dyna_symbol then literal_text(node).to_sym
      when :string_literal then literal_text(node)
      when :var_ref then node.fetch(1).fetch(1) # `Foo`
      when :const_path_ref then "#{value(node.fetch(1))}::#{node.fetch(2).fetch(1)}" # `Foo::Bar`
      else
        raise ArgumentError, "unexpected element: #{node}"
      end
    end

    # Ripper may emit zero, one, or many fragments under a literal depending on
    # its form. A symbol's text sits where a string's does, one node deeper.
    def literal_text(node)
      SourceFile::RubyDataParser.unescape_ruby(node.fetch(1)[1..].map { |fragment| fragment.fetch(1) }.join)
    end
  end
end
