# frozen_string_literal: true

require "time"

module SimpleCov
  module Formatter
    class HTMLFormatter
      module ViewerDataValidator
        META_STRINGS = %w[simplecov_version command_name project_name timestamp].freeze
        COVERAGE_FLAGS = {
          "line_coverage" => "lines",
          "branch_coverage" => "branches",
          "method_coverage" => "methods"
        }.freeze
        STAT_FIELDS = %w[covered missed total percent strength].freeze
        FILE_STAT_FIELDS = (COVERAGE_FLAGS.values.flat_map do |criterion|
          %W[#{criterion}_covered_percent covered_#{criterion} missed_#{criterion} total_#{criterion}]
        end + %w[omitted_lines]).freeze
        BRANCH_FIELDS = {"type" => String, "start_line" => Integer, "end_line" => Integer, "report_line" => Integer}.freeze
        METHOD_FIELDS = {"name" => String, "start_line" => Integer, "end_line" => Integer}.freeze
        private_constant :META_STRINGS, :COVERAGE_FLAGS, :STAT_FIELDS, :FILE_STAT_FIELDS, :BRANCH_FIELDS, :METHOD_FIELDS

        class << self
          def call(data)
            %w[meta total coverage groups].each { |key| validate_section!(data, key) }
            meta = data.fetch("meta")
            validate_meta!(meta)
            validate_statistics!(data.fetch("total"), meta, "total")
            data.fetch("coverage").each { |filename, file| validate_file!(filename, file) }
            data.fetch("groups").each { |name, group| validate_group!(name, group, meta) }
            validate_contexts!(data)
            validate_production!(data)
            data
          end

          private

          def validate_section!(data, key)
            return if data[key].instance_of?(Hash)

            raise CoverageJSON::Error, "#{key.inspect} must be an object"
          end

          def validate_file!(filename, file)
            unless file.instance_of?(Hash)
              raise CoverageJSON::Error, "coverage entry #{filename.inspect} must be an object"
            end

            validate_source!(filename, file["source"])
            validate_file_statistics!(filename, file)
            validate_entries!(filename, file, "branches", BRANCH_FIELDS, "branches with a type")
            validate_entries!(filename, file, "methods", METHOD_FIELDS, "methods with a name")
          end

          def validate_source!(filename, source)
            return if source.instance_of?(Array) && source.all?(String)

            raise CoverageJSON::Error,
              "coverage entry #{filename.inspect} must include an array of source strings; " \
              "regenerate with source_in_json true"
          end

          def validate_file_statistics!(filename, file)
            FILE_STAT_FIELDS.each do |field|
              value = file[field]
              next if value.nil? || value.is_a?(Numeric)

              raise CoverageJSON::Error, "coverage entry #{filename.inspect}.#{field} must be a numeric"
            end
          end

          def validate_entries!(filename, file, key, fields, described)
            entries = file[key]
            return if entries.nil? || (entries.instance_of?(Array) && entries.all? { |entry| entry?(entry, fields) })

            raise CoverageJSON::Error,
              "coverage entry #{filename.inspect}.#{key} must list #{described}, line numbers, and a hit count"
          end

          def entry?(entry, fields)
            entry.instance_of?(Hash) && fields.all? { |field, type| entry[field].instance_of?(type) } &&
              hit_count?(entry["coverage"])
          end

          def hit_count?(coverage)
            coverage.instance_of?(Integer) || coverage.eql?("ignored")
          end

          def validate_contexts!(data)
            contexts = data["contexts"]
            valid = contexts.nil? || (contexts.instance_of?(Array) && contexts.all?(String))
            raise CoverageJSON::Error, '"contexts" must be an array of strings' unless valid

            count = Array(contexts).size
            data.fetch("coverage").each { |filename, file| validate_context_table!(filename, file["contexts"], count) }
          end

          def validate_context_table!(filename, table, count)
            return if table.nil? || (table.instance_of?(Hash) && table.all? do |key, value|
              context_entry?(key, value, count)
            end)

            raise CoverageJSON::Error,
              "coverage entry #{filename.inspect} contexts must map recorded context indices to hex bitmaps"
          end

          def context_entry?(key, value, count)
            key.instance_of?(String) && key.match?(/\A\d+\z/) && Integer(key) < count &&
              value.instance_of?(String) && value.match?(/\A\h+\z/)
          end

          def validate_production!(data)
            production = data["production"]
            return if production.nil?

            raise CoverageJSON::Error, '"production" must be an object' unless production.instance_of?(Hash)

            files = validate_type!(production, "files", Hash, "production")
            files.each { |filename, entry| validate_production_file!(filename, entry) }
          end

          def validate_production_file!(filename, entry)
            unless production_lines?(entry)
              raise CoverageJSON::Error,
                "production entry #{filename.inspect} must list sorted line numbers"
            end
            last_seen = entry["last_seen"]
            return if last_seen.nil? || last_seen.instance_of?(String)

            raise CoverageJSON::Error, "production entry #{filename.inspect} last_seen must be a string"
          end

          def production_lines?(entry)
            lines = entry["lines"] if entry.instance_of?(Hash)
            lines.instance_of?(Array) && lines.all? { |line| line.instance_of?(Integer) && line.positive? }
          end

          def validate_meta!(meta)
            META_STRINGS.each { |key| validate_type!(meta, key, String, "meta") }
            validate_command_names!(meta)
            Time.iso8601(meta.fetch("timestamp"))
            COVERAGE_FLAGS.each_key { |key| validate_boolean!(meta, key) }
          rescue ArgumentError
            raise CoverageJSON::Error, "meta.timestamp must be an ISO 8601 date-time"
          end

          def validate_command_names!(meta)
            names = meta["command_names"]
            return if names.nil? || (names.instance_of?(Array) && names.all?(String))

            raise CoverageJSON::Error, "meta.command_names must be an array of strings"
          end

          def validate_statistics!(statistics, meta, location)
            COVERAGE_FLAGS.each do |flag, criterion|
              next unless meta.fetch(flag)

              values = validate_type!(statistics, criterion, Hash, location)
              STAT_FIELDS.each { |field| validate_type!(values, field, Numeric, "#{location}.#{criterion}") }
            end
          end

          def validate_group!(name, group, meta)
            raise CoverageJSON::Error, "group #{name.inspect} must be an object" unless group.instance_of?(Hash)

            files = group["files"]
            unless files.instance_of?(Array) && files.all?(String)
              raise CoverageJSON::Error, "group #{name.inspect}.files must be an array of strings"
            end

            validate_statistics!(group, meta, "group #{name.inspect}")
          end

          def validate_type!(object, key, type, location)
            value = object[key]
            return value if value.is_a?(type)

            raise CoverageJSON::Error, "#{location}.#{key} must be a #{type.name.downcase}"
          end

          def validate_boolean!(meta, key)
            return if [true, false].include?(meta[key])

            raise CoverageJSON::Error, "meta.#{key} must be a boolean"
          end
        end
      end
    end
  end
end
