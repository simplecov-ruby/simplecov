# frozen_string_literal: true

module SimpleCov
  class TestTracker
    # Counts calls to the in-root one-line methods that line coverage misses.
    # A body such as `def label = name.to_s` fires no line event, so its line's
    # count stands still when it is called. Each such method is watched by a
    # TracePoint targeted at it alone, which costs nothing anywhere else, where
    # method coverage would make every peek copy every method of every file.
    class OneLiners
      UNCALLED = Hash.new(0).freeze

      def initialize(root_regex:)
        @root_regex = root_regex
        @counts = Hash.new(UNCALLED) #: Hash[String, Hash[Integer, Integer]]
        @watches = [] #: Array[TracePoint]
      end

      # Watches the files compiled from now on. JRuby has no instruction
      # sequences to target, so it watches nothing.
      def start
        return unless defined?(RubyVM::InstructionSequence)

        compiled = TracePoint.new(:script_compiled) { |tp| watch(tp.instruction_sequence) }
        compiled.enable
        @compiled = compiled
      end

      def stop
        @compiled&.disable
        @watches.each(&:disable)
      end

      # `snapshot` with the call counts by line of each file whose watched
      # methods were called, under `:one_liners`. A peek is frozen, so this
      # answers a new Hash. The counts are handed out frozen, and `called`
      # copies them before it counts again, so a snapshot keeps the counts it
      # was given without copying every file's on every peek. A file in the
      # older lines-only form, a bare Array, is left as it is.
      def add_to(snapshot)
        return snapshot if @counts.empty?

        added = @counts.filter_map do |path, counts|
          coverage = snapshot[path]
          [path, {**coverage, one_liners: counts.freeze}] if coverage.instance_of?(Hash)
        end
        snapshot.merge(added.to_h)
      end

      private

      # simplecov:disable — Coverage does not count code run inside a TracePoint callback
      def watch(iseq)
        path = iseq.path
        return unless @root_regex.match?(path)

        each_unseen_one_liner(iseq) do |method, line|
          watch = TracePoint.new(:call) { called(path, line) }
          watch.enable(target: method)
          @watches << watch
        end
      end

      def called(path, line)
        counts = @counts[path]
        counts = @counts[path] = counts.dup if counts.frozen?
        counts[line] += 1
      end

      # A method's events start with `:call`, where a block's start with
      # `:b_call`. One that starts and returns on its first line and has no
      # `:line` event of its own is one whose calls line coverage does not
      # count.
      def each_unseen_one_liner(iseq, &)
        iseq.each_child do |child| # steep:ignore UnexpectedBlockGiven
          events = child.trace_points
          line, event = events.first
          yield child, line if event.equal?(:call) && events.all? { |at, kind| at.equal?(line) && !kind.equal?(:line) }
          each_unseen_one_liner(child, &)
        end
      end
      # simplecov:enable
    end
  end
end
