# frozen_string_literal: true

require "helper"

RSpec.describe SimpleCov::TestTracker::OneLiners, if: defined?(RubyVM::InstructionSequence) do
  subject(:one_liners) { described_class.new(root_regex: root_regex) }

  let(:dir) { Dir.mktmpdir }
  let(:root_regex) { /\A#{Regexp.escape(dir)}/ }
  let(:path) { File.join(dir, "widget.rb") }
  let(:other_path) { File.join(dir, "other.rb") }
  let(:snapshot) { {path => {lines: [1, 1, 1, 1, 1, nil, 1, 1, nil, 1, nil]}, other_path => {lines: [1]}}.freeze }

  def counts(snapshot) = snapshot.fetch(path).fetch(:one_liners)

  def write_widget
    File.write(path, <<~RUBY)
      class OneLinersWidget
        def label = name.to_s
        def name = :widget
        def chained = (nil || name) && true
        def multi
          name
        end
        def empty
        end
        define_method(:blank) {}
      end
    RUBY
  end

  before do
    stub_const("OneLinersWidget", Class.new)
    write_widget
    one_liners.start
    load path
  end

  after do
    one_liners.stop
    FileUtils.rm_rf(dir)
  end

  describe "#add_to" do
    it "adds the call counts of a watched file to its coverage, and leaves the others as they were" do
      2.times { OneLinersWidget.new.label }

      expect(one_liners.add_to(snapshot))
        .to eq(path => {lines: snapshot.fetch(path).fetch(:lines), one_liners: {2 => 2, 3 => 2}}, other_path => {lines: [1]})
    end

    it "leaves out a one-liner whose call fires a line event, a multi-line method, and a block" do
      OneLinersWidget.new.chained
      OneLinersWidget.new.multi
      OneLinersWidget.new.empty
      OneLinersWidget.new.blank

      expect(counts(one_liners.add_to(snapshot))).to eq(3 => 2)
    end

    it "keeps the counts a snapshot was given when the method is called again" do
      OneLinersWidget.new.name
      taken = one_liners.add_to(snapshot)
      OneLinersWidget.new.name

      expect([counts(taken), counts(one_liners.add_to(snapshot))]).to eq([{3 => 1}, {3 => 2}])
    end

    it "hands out the same counts again while nothing was called" do
      OneLinersWidget.new.name
      taken = one_liners.add_to(snapshot)

      expect(counts(one_liners.add_to(snapshot))).to be(counts(taken))
    end

    it "counts every call since the last snapshot in one copy" do
      2.times { OneLinersWidget.new.name }
      copy = one_liners.instance_variable_get(:@counts).fetch(path)
      OneLinersWidget.new.name

      expect(one_liners.instance_variable_get(:@counts).fetch(path)).to be(copy)
    end

    it "answers the snapshot itself while nothing watched was called" do
      expect(one_liners.add_to(snapshot)).to be(snapshot)
    end

    it "leaves out a watched file the snapshot does not have" do
      OneLinersWidget.new.name

      expect(one_liners.add_to({other_path => {lines: [1]}})).to eq(other_path => {lines: [1]})
    end

    it "leaves a file in the lines-only Array form as it is" do
      OneLinersWidget.new.name

      expect(one_liners.add_to({path => [1, 1, 1]})).to eq(path => [1, 1, 1])
    end
  end

  describe "#stop" do
    before { one_liners.stop }

    it "stops counting the methods it watched" do
      OneLinersWidget.new.name

      expect(one_liners.add_to(snapshot)).to be(snapshot)
    end

    it "stops watching the files compiled after it" do
      load path
      OneLinersWidget.new.name

      expect(one_liners.add_to(snapshot)).to be(snapshot)
    end

    it "does nothing for one that never started" do
      expect { described_class.new(root_regex: root_regex).stop }.not_to raise_error
    end
  end

  context "with the file outside the root" do
    let(:root_regex) { %r{\A/nowhere/} }

    it "watches none of its methods" do
      OneLinersWidget.new.label

      expect(one_liners.add_to(snapshot)).to be(snapshot)
    end
  end

  context "without instruction sequences to target, as on JRuby" do
    subject(:one_liners) do
      hide_const("RubyVM::InstructionSequence")
      described_class.new(root_regex: root_regex)
    end

    it "watches nothing" do
      OneLinersWidget.new.label

      expect(one_liners.add_to(snapshot)).to be(snapshot)
    end
  end
end
