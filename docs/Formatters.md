# Formatters and output

The bundled HTML and JSON formatters, third-party formatters, the coverage.json schema, and output diagnostics.

*Part of the [SimpleCov](../README.md) documentation.*

## Formatters

### HTML report appearance

The bundled HTML formatter produces a self-contained report with file-list and
source-file views. Its Light/Dark and Colorblind controls apply to both views
and remember their settings in the browser.

#### Light mode

| File list | Source file |
|---|---|
| ![SimpleCov file list in light mode](https://github.com/user-attachments/assets/19cbbf09-e42e-49c2-9adc-2427f321cb7f) | ![SimpleCov source file in light mode](https://github.com/user-attachments/assets/c168597d-a82c-453a-825b-3fb229979c5e) |

#### Dark mode

| File list | Source file |
|---|---|
| ![SimpleCov file list in dark mode](https://github.com/user-attachments/assets/2d28e785-397b-4d60-8356-74dab76ce2b7) | ![SimpleCov source file in dark mode](https://github.com/user-attachments/assets/fef35405-ea86-48a1-93e0-0e6d61b27bc4) |

#### Colorblind mode

Colorblind mode swaps covered and missed for blue and orange, the pairing
red/green colour vision cannot separate, and applies the same swap to the
coverage bands.

| File list | Source file |
|---|---|
| ![SimpleCov file list in light colorblind mode](https://github.com/user-attachments/assets/dc8ab29a-1709-49be-9779-c002b8401eb2) | ![SimpleCov source file in light colorblind mode](https://github.com/user-attachments/assets/bd30476c-c95c-4262-9096-d57de1e78f63) |

#### Both together

The two controls are independent, so colorblind mode carries its blue/orange
palette into dark mode as well.

| File list | Source file |
|---|---|
| ![SimpleCov file list in dark colorblind mode](https://github.com/user-attachments/assets/6c73456f-c767-45c8-8f02-14da8ad9fd2e) | ![SimpleCov source file in dark colorblind mode](https://github.com/user-attachments/assets/c5018cf0-cf17-440e-9884-7258597e81b7) |

### Using your own formatter

```ruby
SimpleCov.formatter = SimpleCov::Formatter::HTMLFormatter
```

`SimpleCov.result.format!` instantiates a configured formatter class, then calls `#format(result)`, where `result` is a
`SimpleCov::Result`. A ready-built formatter instance receives `#format` directly, which lets constructor options carry
through to report generation. Do whatever you wish with it.

### Passing options to formatters

Anywhere a formatter class is accepted, a ready-built instance works too — that's how you reach constructor options.
The built-in HTML and JSON formatters take `silent: true` to suppress the "Coverage report generated" status line on
stderr, and `output_dir:` to write the report somewhere other than `SimpleCov.coverage_path`:

```ruby
SimpleCov.start do
  formatter SimpleCov::Formatter::HTMLFormatter.new(silent: true)
end
```

Instances mix freely with classes in `formatters` lists as well.

### Using multiple formatters

The bundled formatters are named by symbol, so the common combinations need no constants at all:

```ruby
SimpleCov.start do
  formats :html, :json
end
```

`:html`, `:json`, `:simple`, and `:baseline` are the built-in names. Other formatters ship as separate gems you'll
need to add and require — for example, [simplecov-cobertura](https://github.com/jessebs/simplecov-cobertura) for the
Cobertura XML that many CI services consume — and their classes (or ready-built instances, for constructor options)
mix freely beside the names:

```ruby
require "simplecov-cobertura"

SimpleCov.start do
  formats :html, SimpleCov::Formatter::CoberturaFormatter
end
```

The constant-spelled form remains equivalent:

```ruby
SimpleCov.formatters = [
  SimpleCov::Formatter::HTMLFormatter,
  SimpleCov::Formatter::CoberturaFormatter,
]
```

### JSON formatter

`SimpleCov::Formatter::JSONFormatter` emits JSON — useful for CI consumption or reporting to external services.

```ruby
SimpleCov.formatter = SimpleCov::Formatter::JSONFormatter
```

By default `coverage.json` carries the full source-text array for every file, which makes the payload self-contained
but dominates the file size on larger projects. Tools that read the project's source files directly from disk can opt
out of that field with:

```ruby
SimpleCov.start do
  source_in_json false
end
```

The HTML report always retains the source array in its embedded data — the client-side viewer renders source from
there. The setting only affects the side-file `coverage.json`. When the source is omitted, `meta.commit` (the git
commit SHA the report was generated against) lets tools recover the exact source lines from repository history.

> The JSON formatter was originally a separate gem,
> [simplecov_json_formatter](https://github.com/codeclimate-community/simplecov_json_formatter). It is now built in and
> loaded by default; existing code that does `require "simplecov_json_formatter"` will continue to work.

### Baseline formatter

`SimpleCov::Formatter::BaselineFormatter` auto-ratchets the
[per-file coverage baseline](Configuration.md#per-file-baseline-ratchet) at the end of every run, for teams that want
floors to tighten continuously instead of by deliberate `simplecov ratchet` invocations:

```ruby
SimpleCov.start do
  formats :html, :baseline
end
```

The semantics are exactly the CLI's: the first run generates `.simplecov_baseline.yml` with a floor for every reported
file, later runs raise the floors of files that improved, keep the floors of files that regressed (naming them in the
status line), prune entries for deleted files, and never add entries for new files. The file is rewritten only when a
floor actually moved, so a run that changes nothing leaves the working tree clean, and the exit checks still judge the
run against the floors as they were when it started. The trade-off of the auto mode is that floors tighten without a
human in the loop. The diff still lands in the working tree for the next commit to carry.

### JSON Schema for `coverage.json`

`coverage.json` is a public contract, described by a JSON Schema (2020-12) so downstream tools can validate it,
generate types, or pin to a known shape. Every emitted document carries a top-level `$schema` URL pointing at the
versioned canonical, plus a human-readable `meta.schema_version` (`"major.minor"`).

The **versioned canonical** lives at [`schemas/coverage-v1.4.schema.json`](../schemas/coverage-v1.4.schema.json) and
long-lived integrations should pin to it. Once a SimpleCov release ships with a given versioned schema file, that file
is immutable: bug fixes, additions, or shape changes ship as a new versioned file (a minor or major bump), never as a
silent rewrite of an already-released one. Schemas may still be corrected in-place between gem releases — i.e., the
schema file as it currently exists on `main` may change before the next gem release, but the schema for any published
gem version stays frozen. A convenience alias at [`schemas/coverage.schema.json`](../schemas/coverage.schema.json) always
tracks the latest and may shift when a new SimpleCov release bumps the schema.

The schema version is independent of the gem version:

- Additive changes (new fields) bump the **minor** segment. Existing consumers keep working.
- Removals or shape changes bump the **major** segment, and ship as a new `schemas/coverage-vX.0.schema.json` file so
  v1.x consumers stay valid.

The current version is **1.4**. 1.1 added the optional per-test context data recorded under
[`track_tests`](Configuration.md#tracking-which-test-covers-each-line): a document-level `contexts` array of ids and,
per file, hex bitmaps of the lines each context executed, present exactly when the formatted result carried a
complete context map. 1.2 added the optional `history` array (the recorded run history with this run appended). 1.3
added the optional `production` section: the window and per-file lines a
[production coverage store](Production.md) accumulated, present exactly when
[`production_coverage`](Production.md#seeing-the-cross-in-the-html-and-json-reports) names a readable store at report
time. 1.4 added the optional `contexts_dropped` string, saying why a run that tracked tests carries no `contexts`
(tests that ran concurrently in threads, or a merge that mixed results with and without a map), and documents that
a bare test file path in `contexts`, beside ids pointing into the same file, is what that file ran outside its tests
(its loading, and under RSpec its groups' `before(:all)` hooks) rather than a test. Top-level structure:

```jsonc
{
  "$schema":  "https://raw.githubusercontent.com/simplecov-ruby/simplecov/main/schemas/coverage-v1.4.schema.json",
  "meta":     { /* schema_version, simplecov_version, command_name, project_name, timestamp, root, commit, line_coverage, branch_coverage, method_coverage */ },
  "total":    { /* aggregate stats for lines (and branches / methods when enabled) */ },
  "coverage": { "<project-relative path>": { /* per-file lines, source, branches, methods, contexts, etc. */ } },
  "contexts": [ /* recorded context ids (with track_tests: test definition locations); present only when recorded */ ],
  "contexts_dropped": "/* why a tracked run carries no contexts; present only when a map was dropped */",
  "history":  [ /* recorded runs, oldest first, this run last; present only when past runs are recorded */ ],
  "production": { /* window + per-file lines and last_seen stamps from a production store; present only when configured */ },
  "groups":   { "<group name>": { /* per-group stats + files */ } },
  "errors":   { /* minimum_coverage, minimum_coverage_by_file, minimum_coverage_by_group, maximum_coverage, maximum_coverage_drop violations */ }
}
```

#### Context ids

The strings in `contexts` are part of the contract too. A tool that matches them against its own list of tests has to
expect every form below. Paths are relative to `meta.root`, or absolute for a file outside it.

| Recorded | Form | Example |
| --- | --- | --- |
| RSpec example | `path:line` | `spec/user_spec.rb:42` |
| RSpec example that shares its line, or a shared example | `path[rspec id]` | `spec/user_spec.rb[1:2:1]` |
| Minitest test | `path:line` | `test/user_test.rb:17` |
| Minitest test that shares its line | `path:line[Class#method]` | `test/user_test.rb:21[UserTest#test_admin]` |
| Minitest test without a source location | `Class#method` | `UserTest#test_sourceless` |
| Test file | `path` | `spec/user_spec.rb` |

- An RSpec shared example is recorded under the spec file that includes it, never the file that defines it.
- A bare test file path is what that file ran outside its tests: its loading, and under RSpec its groups'
  `before(:all)` hooks. Any test in the file may depend on that, so a tool that selects tests should take the path to
  mean all of them. Under `track_tests granularity: :file` it is the only form, and stands for the tests as well.
- An id passed to `SimpleCov.track_test` is recorded as given, except that `granularity: :file` cuts what follows the
  path in the forms above.

A new form, or a change to when one of these is used, ships as a new schema version and is listed in the changelog.

### Build on `coverage.json`, not `.resultset.json`

`coverage.json` is the public API for tools built on SimpleCov. It carries the versioned schema described above, and
a published schema version never changes shape underneath a consumer that pinned to it.

`.resultset.json` is not an API. It is the private, hidden cache SimpleCov uses to merge results across processes and
runs. Its shape follows SimpleCov's internal needs and can change in any release, minor or patch, without notice or a
changelog entry. Nothing validates it, nothing versions it, and the [`simplecov merge`](CLI.md) and `collate` commands
are the only supported way to touch it.

If your tool needs data that `coverage.json` does not carry, open an issue describing the data and what the tool does
with it. Additions to `coverage.json` are cheap: they bump the schema's minor version and leave existing consumers
untouched, so a reasonable request is likely to land. Reading the resultset instead is not a shortcut, because no
accommodation is made for tools that depend on it. A release that reshapes `.resultset.json` ships when SimpleCov
needs it to, regardless of how widely used a tool built on the old shape has become.

### More formatters, editor integrations, and hosted services

  * [Open Source formatter and integration plugins for SimpleCov](Alternate_Formatters.md)
  * [Editor Integration](Editor_Integration.md)
  * [Hosted (commercial) services](Commercial_Services.md)

## Output and diagnostics

### Errors and exit statuses

If an error is raised, SimpleCov prints a message to `STDERR` with the exit status, to aid debugging:

```
SimpleCov failed with exit 1
```

Disable this message with:

```ruby
SimpleCov.print_errors false
```

### Color output

When color is enabled, SimpleCov highlights coverage percentages in its `STDERR` diagnostics by band (green for
`>= 90%`, yellow for `>= 75%`, red below) and prints the "SimpleCov failed with exit ..." summary in red. By default,
color is on only when `STDERR` is a TTY. Two environment variables override that:

- `NO_COLOR=1` (any non-empty value) disables color even when stderr is a TTY. Honors the
  [no-color.org](https://no-color.org) convention.
- `FORCE_COLOR=1` (any non-empty value) enables color even when stderr is not a TTY. Useful when stderr is piped through
  a wrapper that itself renders ANSI in a terminal (`parallel_tests --combine-stderr`, log multiplexers, some CI runners).

`NO_COLOR` wins if both are set.

For programmatic control, use `SimpleCov.color`. An explicit `true` or `false` wins over the env vars and TTY detection:

```ruby
SimpleCov.color true   # always on
SimpleCov.color false  # always off
SimpleCov.color :auto  # default behavior: NO_COLOR/FORCE_COLOR/TTY
```

