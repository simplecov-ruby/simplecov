# frozen_string_literal: true

require "helper"

RSpec.describe SimpleCov::TestTracker do
  let(:documented) do
    guide = File.read(File.expand_path("../../docs/Formatters.md", __dir__))
    section = guide[/^#### Context ids$.*?(?=^##)/m].to_s
    section.scan(/^\| ([^|]+?) +\| `[^`]+` +\| `([^`]+)` +\|$/).to_h
  end

  let(:minitest_case) do
    Class.new do
      def self.to_s = "UserTest"

      class_eval "def test_name = nil", File.join(SimpleCov.root, "test/user_test.rb"), 17 # rubocop:disable Style/EvalWithLocation
      class_eval "def test_admin = nil", File.join(SimpleCov.root, "test/user_test.rb"), 21 # rubocop:disable Style/EvalWithLocation
    end
  end

  let(:recorded) do
    {
      "RSpec example" => rspec_id("[1:1]", "./spec/user_spec.rb:42"),
      "RSpec example that shares its line, or a shared example" => rspec_id("[1:2:1]", "./spec/support/shared.rb:3", shared: true),
      "Minitest test" => minitest_id(:test_name),
      "Minitest test that shares its line" => sharing_a_line { minitest_id(:test_admin) },
      "Minitest test without a source location" => minitest_id(:test_sourceless),
      "Test file" => described_class.rspec_path("./spec/user_spec.rb", rspec_metadata)
    }
  end

  def rspec_metadata
    {file_path: "./spec/user_spec.rb", absolute_file_path: File.join(SimpleCov.root, "spec/user_spec.rb")}
  end

  def rspec_id(id, location, shared: false)
    metadata = {location: location, shared_group_inclusion_backtrace: shared ? [:inclusion] : [], **rspec_metadata}
    described_class.rspec_example_id(
      instance_double(RSpec::Core::Example, id: "./spec/user_spec.rb#{id}", metadata: metadata)
    )
  end

  def minitest_id(name) = described_class.minitest_id(minitest_case, name)

  def sharing_a_line
    allow(described_class).to receive(:minitest_tests).and_return([[minitest_case, :test_admin]] * 2)
    described_class.note_minitest_tests
    yield
  ensure
    allow(described_class).to receive(:minitest_tests).and_return([])
    described_class.note_minitest_tests
  end

  it "records every form listed in docs/Formatters.md, as it is listed there" do
    expect(recorded).to eq(documented)
  end
end
