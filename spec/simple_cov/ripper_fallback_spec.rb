# frozen_string_literal: true

require "helper"

# Every answer here is one Prism gives too, wherever it loads.
RSpec.describe SimpleCov::RipperFallback do
  before { skip "TruffleRuby's Ripper is built on Prism" if RUBY_ENGINE == "truffleruby" }

  describe ".comments" do
    let(:source) do
      <<~RUBY
        x = "é" # first
        # second
        y = "# not a comment"
        =begin
        nor this
        =end
        z = <<~TEXT # third
          # nor this
        TEXT
      RUBY
    end

    it "answers the line, byte column, and text of each comment" do
      expect(described_class.comments(source)).to eq([[1, 9, "# first"], [2, 0, "# second"], [7, 12, "# third"]])
    end

    it "agrees with Prism", :prism do
      expect(described_class.comments(source)).to eq(SimpleCov::Directive.send(:prism_comments, source))
    end
  end

  describe ".array_values" do
    let(:parser) { SimpleCov::SourceFile::RubyDataParser }

    {
      "[:if, 0, -2]" => [:if, 0, -2],
      '[:"a b", :"a\\"b"]' => [:"a b", :'a"b'],
      '["", "Foo", "a\\"b"]' => ["", "Foo", 'a"b'],
      "[Foo, Foo::Bar::Baz]" => ["Foo", "Foo::Bar::Baz"],
      '["#<Class:0x1>"::Foo]' => ["#<Class:0x1>::Foo"],
      "[]" => []
    }.each do |input, expected|
      it "reads #{input}" do
        expect(described_class.array_values(input)).to eq(expected)
      end

      it "agrees with Prism on #{input}", :prism do
        expect(parser.array_values(input)).to eq(expected)
      end
    end

    ["42", "[1]; [2]", "[", ""].each do |input|
      it "answers nil for #{input.inspect}, which is not one array literal" do
        expect(described_class.array_values(input)).to be_nil
      end
    end

    it "raises on a literal outside the grammar, naming the node" do
      expect { described_class.array_values("[1.5]") }
        .to raise_error(ArgumentError, /\Aunexpected element: \[:@float, "1\.5", /)
    end
  end
end
