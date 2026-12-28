# frozen_string_literal: true

require "open3"

# Splits the subjects mutant selects for a diff across CI runners.
#
# Mutant matches each subject's line range against the diff, so a comment
# removed above a method marks every method below it as touched: a formatting
# pass over the tree selects most of the library. Sharding is what keeps that
# case inside a job timeout instead of running for hours on one runner.
module MutantShard
  extend self

  # Mutant 0.17 lists bare names. Later versions put the number of mutations
  # before each name.
  LISTED_SUBJECT = /\A *(?:\d+ )?(SimpleCov\S*)$/

  def subjects_since(ref)
    output, status = Open3.capture2("bundle", "exec", "mutant", "environment", "subject", "list", "--since", ref)
    raise "mutant could not list the subjects touched since #{ref}" unless status.success?

    output.lines.filter_map { |line| line[LISTED_SUBJECT, 1] }
  end

  # Round robin rather than contiguous slices. Mutant lists subjects sorted, so
  # a namespace lands together and the expensive ones cluster: every
  # `SimpleCov::CLI::Diff` subject shells out, and contiguous slicing would put
  # them all in one shard, which is the shard that times out. Taking every
  # TOTAL-th subject spreads a slow namespace across every runner instead.
  def shard(subjects, index, total)
    subjects.select.with_index { |_subject, position| position % total == index }
  end
end
