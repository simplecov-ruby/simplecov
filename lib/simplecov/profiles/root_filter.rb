# frozen_string_literal: true

SimpleCov.profiles.define "root_filter" do
  skip do |src|
    File.expand_path(src.filename) !~ SimpleCov::UselessResultsRemover.root_regex
  end
end
