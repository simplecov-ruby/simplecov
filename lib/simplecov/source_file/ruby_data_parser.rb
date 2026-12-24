# frozen_string_literal: true

require_relative "../static_coverage_extractor"

module SimpleCov
  class SourceFile
    # `Coverage.result` reports condition and method keys as Ruby arrays. When
    # the resultset is round-tripped through JSON those array keys become their
    # stringified inspect form, so this parser walks the literal back into a
    # real Array without using `eval` (#801). The grammar covers symbols,
    # strings, integers, unary minus, and constant paths: every shape Coverage
    # ever emits.
    module RubyDataParser
      extend self

      # String parses are memoized: `Combine::BranchesCombiner` and
      # `Combine::MethodsCombiner` derive a merge identity from every key of
      # both sides on every pairwise merge, so collating N resultsets parses
      # each key string N-1 times, and parsing dominates the wall time of a
      # large collate. The set of unique keys is bounded by the project's
      # branch and method count, so a permanent cache stays small.
      #
      # Cached arrays are frozen element-wise, String class names included:
      # every caller destructures without mutating, and sharing one array
      # across callers must stay that way. The cache key needs no such care,
      # since `Hash#[]=` dups and freezes String keys on its own.
      def call(structure)
        return structure if structure.is_a?(Array)

        parse_cache[structure] ||= parse_array_string(structure).each(&:freeze).freeze
      end

      def parse_cache
        @parse_cache ||= {} #: Hash[String, untyped]
      end

      # Parses a string like '[:if, 0, 3, 4, 3, 21]' or
      # '["ClassName", :method1, 2, 2, 5, 5]' back into a Ruby array.
      def parse_array_string(str)
        # As plain Ruby first: pre-quoting `#<...>` inspect segments would corrupt
        # `"#<Class:Foo>"` strings that are valid Ruby literals, exactly the
        # shape simplecov-on-simplecov method-coverage keys take.
        array_values(str) || array_values(quote_inspected_class_segments(str)) ||
          raise(ArgumentError, "expected array literal: #{str.inspect}")
      end

      # The values in an array literal, or nil when `str` isn't one array literal
      # and nothing else.
      def array_values(str)
        return RipperFallback.array_values(str) unless StaticCoverageExtractor.prism_loaded?

        result = Prism.parse(str)
        return if result.failure?

        first_statement, *extra = result.value.statements.body
        return unless extra.empty? && first_statement.instance_of?(Prism::ArrayNode)

        first_statement.elements.map { |element| parse_element(element) }
      end

      def parse_element(node)
        case node
        when Prism::IntegerNode then node.value
        when Prism::SymbolNode then unescape_ruby(node.value_loc.slice).to_sym
        when Prism::StringNode then unescape_ruby(node.content_loc.slice)
        when Prism::ConstantReadNode then node.slice # `Foo`
        when Prism::ConstantPathNode then const_path(node) # `Foo::Bar`
        else
          raise ArgumentError, "unexpected element: #{node&.slice.inspect}"
        end
      end

      # A constant path's namespace is an element in its own right, so
      # `Foo::Bar::Baz` comes back together one segment at a time.
      def const_path(node)
        "#{parse_element(node.parent)}::#{node.name}"
      end

      # Undoes the same backslash-prefix escapes the previous hand-rolled parser
      # undid: `\X` -> `X` for any X.
      def unescape_ruby(raw)
        raw.gsub(/\\(.)/) { Regexp.last_match(1) }
      end

      # Method coverage keys can contain inspect-format class references like
      # `#<Class:Foo>`, which aren't valid Ruby syntax. Wrapping them in quotes
      # lets Prism parse the surrounding array literal. The pattern recurses
      # because singleton methods on instances nest one inspect segment inside
      # another (`#<Class:#<Object:0x...>>`), and stopping at the first `>`
      # leaves a dangling `>` that fails both passes.
      def quote_inspected_class_segments(str)
        str.gsub(/#<(?:[^<>]|\g<0>)+>/) { |segment| %("#{segment.gsub('"', '\\"')}") }
      end
    end
  end
end
