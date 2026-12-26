# frozen_string_literal: true

$LOAD_PATH.push File.expand_path("lib", __dir__)

# spec/sandbox/minitest_basic_spec.rb sets this variable. To reproduce #877 it
# needs a gemspec that doesn't (indirectly) define a SimpleCov module.
require "simplecov/version" unless ENV.key?("SIMPLECOV_NO_REQUIRE_VERSION")

Gem::Specification.new do |gem|
  gem.name = "simplecov"
  # Keep the constant inside this assignment, and the assignment an if or a
  # ternary. Dependabot evaluates the gemspec without lib/, and it replaces
  # SimpleCov::VERSION only here and only in the forms it knows.
  gem.version = ENV.key?("SIMPLECOV_NO_REQUIRE_VERSION") ? ENV["SIMPLECOV_NO_REQUIRE_VERSION"] : SimpleCov::VERSION
  gem.platform = Gem::Platform::RUBY
  gem.authors = [
    "Erik Berlin",
    "Benjamin Fleischer",
    "Akira Matsuda",
    "Christoph Olszowka",
    "Tobias Pfeiffer",
    "David Rodríguez",
    "Xavier Shay"
  ]
  gem.email = [
    "sferik@gmail.com",
    "github@benjaminfleischer.com",
    "ronnie@dio.jp",
    "christoph@olszowka.de",
    "pragtob@gmail.com",
    "deivid.rodriguez@gmail.com",
    "xavier@rhnh.net"
  ]
  gem.homepage = "https://github.com/simplecov-ruby/simplecov"
  gem.summary = "Code coverage for Ruby"
  gem.description = "Code coverage for Ruby with a powerful configuration library " \
                    "and automatic merging of coverage across test suites"
  gem.license = "MIT"
  gem.metadata = {
    "bug_tracker_uri" => "https://github.com/simplecov-ruby/simplecov/issues",
    "changelog_uri" => "https://github.com/simplecov-ruby/simplecov/blob/main/CHANGELOG.md",
    "documentation_uri" => "https://www.rubydoc.info/gems/simplecov/#{gem.version}",
    "mailing_list_uri" => "https://groups.google.com/forum/#!forum/simplecov",
    "source_code_uri" => "https://github.com/simplecov-ruby/simplecov/tree/v#{gem.version}",
    "rubygems_mfa_required" => "true"
  }

  gem.required_ruby_version = ">= 3.4"

  # Prism is a default gem on Ruby 3.4 and 4.0, so this adds nothing to
  # install there. Ruby 4.1 ships it as a bundled gem instead, which a bundle
  # can load only when something in it depends on Prism. It still loads lazily,
  # so a Ruby that cannot load it (JRuby on Windows) only loses the features
  # that need it.
  gem.add_dependency "prism", ">= 1.5", "< 3"

  # The changelog is intentionally not packaged — it grows every release and is
  # the gem's largest avoidable payload. The `changelog_uri` metadata above
  # points readers at the GitHub copy instead.
  # sig/internal holds skeleton signatures for internal classes so Steep can
  # type-check the whole codebase; only the public API signature file ships.
  # The schemas/ directory is also not packaged. Nothing reads it at runtime,
  # the JSON formatter refers consumers to the canonical schema URL on GitHub.
  gem.files = Dir["lib/**/*.*", "exe/*", "man/*", "LICENSE", "README.md", "sig/simplecov.rbs"]
  gem.bindir = "exe"
  gem.executables = ["simplecov"]
  gem.require_paths = ["lib"]
end
