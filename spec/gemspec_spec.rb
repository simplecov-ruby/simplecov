# frozen_string_literal: true

require "fileutils"
require "open3"
require "tmpdir"
require "support/captured_runs"

RSpec.describe "gemspec sanity" do
  let(:build) do
    CapturedRuns.once(:gemspec_build) do
      Bundler.with_original_env do
        Open3.capture3("gem build simplecov.gemspec")
      end
    ensure
      FileUtils.rm_f(Dir.glob("simplecov-*.gem"))
    end
  end

  it "has no warnings" do
    expect(build[1]).not_to include("WARNING")
  end

  it "succeeds" do
    expect(build[2]).to be_success
  end

  it "depends on Prism, which Ruby 4.1 stopped shipping as a default gem" do
    spec = Gem::Specification.load(File.expand_path("../simplecov.gemspec", __dir__))

    expect(spec.runtime_dependencies.map { |dependency| [dependency.name, dependency.requirement.to_s] })
      .to eq([["prism", ">= 1.5, < 3"]])
  end

  context "with another version of SimpleCov first on the load path" do
    let(:other_lib) { Dir.mktmpdir }
    let(:script) { File.join(other_lib, "print_version.rb") }

    before do
      FileUtils.mkdir_p(File.join(other_lib, "simplecov"))
      File.write(File.join(other_lib, "simplecov/version.rb"), %(module SimpleCov\n  VERSION = "0.0.0"\nend\n))
      File.write(script, "print Gem::Specification.load(#{File.expand_path("../simplecov.gemspec", __dir__).dump}).version")
    end

    after { FileUtils.rm_rf(other_lib) }

    it "keeps its own version" do
      version, = Open3.capture2({"BUNDLER_SETUP" => nil, "RUBYOPT" => nil}, RbConfig.ruby, "-I", other_lib, script)

      expect(version).to eq(SimpleCov::VERSION)
    end
  end
end
