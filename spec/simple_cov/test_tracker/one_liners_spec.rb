# frozen_string_literal: true

require "helper"

RSpec.describe SimpleCov::TestTracker::OneLiners, if: defined?(RubyVM::InstructionSequence) do
  subject(:one_liners) { described_class.new(root_regex: root_regex) }

  let(:dir) { Dir.mktmpdir }
  let(:root_regex) { /\A#{Regexp.escape(dir)}/ }
  let(:path) { File.join(dir, "widget.rb") }
  let(:other_path) { File.join(dir, "other.rb") }
  let(:files) { {path => {lines: [1]}, other_path => {lines: [1]}}.freeze }

  # The lines `add_called` sets for what the block calls.
  def called(changed = {}, files: self.files)
    mark = one_liners.mark
    yield
    one_liners.add_called(changed, mark, files)
  end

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

  describe "#add_called" do
    it "sets the line of each watched method called since the mark" do
      expect(called { 2.times { OneLinersWidget.new.label } }).to eq(path => 0b110)
    end

    it "leaves out a one-liner whose call fires a line event, a multi-line method, and a block" do
      widget = OneLinersWidget.new

      expect(called { %i[chained multi empty blank].each { |name| widget.public_send(name) } }).to eq(path => 0b100)
    end

    it "keeps the lines and the files already set" do
      expect(called({path => 0b101, other_path => 0b1}) { OneLinersWidget.new.label })
        .to eq(path => 0b111, other_path => 0b1)
    end

    it "answers the very bitmaps it was given" do
      changed = {} #: Hash[String, Integer]

      expect(called(changed) { OneLinersWidget.new.name }).to be(changed)
    end

    it "leaves out a file that `files` does not have" do
      expect(called(files: {other_path => {lines: [1]}}) { OneLinersWidget.new.name }).to eq({})
    end

    it "leaves out what was called before the mark" do
      OneLinersWidget.new.name

      expect(called { nil }).to eq({})
    end

    it "adds up what was called over the marks taken in between" do
      calls = [-> { OneLinersWidget.new.name }, -> { one_liners.mark }, -> { OneLinersWidget.new.label }]

      expect(called { calls.each(&:call) }).to eq(path => 0b110)
    end
  end

  it "notes each call once" do
    called = one_liners.mark.called
    allow(called).to receive(:[]=)
    OneLinersWidget.new.name

    expect(called).to have_received(:[]=).once.with(path, 0b100)
  end

  describe "#mark" do
    it "answers the same mark while nothing watched was called" do
      opening = one_liners.mark

      expect(one_liners.mark).to be(opening)
    end

    it "answers a new one, with no calls, after a call" do
      opening = one_liners.mark
      OneLinersWidget.new.name
      closing = one_liners.mark

      expect([opening.called, opening.following, closing.called]).to match([{path => 0b100}, be(closing), {}])
    end
  end

  describe "#stop" do
    before { one_liners.stop }

    it "stops counting the methods it watched" do
      expect(called { OneLinersWidget.new.name }).to eq({})
    end

    it "stops watching the files compiled after it" do
      load path

      expect(called { OneLinersWidget.new.name }).to eq({})
    end

    it "does nothing for one that never started" do
      expect { described_class.new(root_regex: root_regex).stop }.not_to raise_error
    end
  end

  context "with the file outside the root" do
    let(:root_regex) { %r{\A/nowhere/} }

    it "watches none of its methods" do
      expect(called { OneLinersWidget.new.label }).to eq({})
    end
  end

  context "without instruction sequences to target, as on JRuby" do
    subject(:one_liners) do
      hide_const("RubyVM::InstructionSequence")
      described_class.new(root_regex: root_regex)
    end

    it "watches nothing" do
      expect(called { OneLinersWidget.new.label }).to eq({})
    end
  end
end
