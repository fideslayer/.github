#!/usr/bin/env ruby
# frozen_string_literal: true

require "fileutils"
require "open3"
require "tmpdir"
require "timeout"

REPOSITORY_ROOT = File.expand_path("..", __dir__).freeze
VALIDATOR_PATH = File.join(REPOSITORY_ROOT, "scripts", "validate_issue_forms.rb").freeze
FORM_PATH = File.join(".github", "ISSUE_TEMPLATE", "bug_report.yml").freeze
CONFIG_PATH = File.join(".github", "ISSUE_TEMPLATE", "config.yml").freeze

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  yaml_form_path = form_path.sub(/\.yml\z/, ".yaml")
  FileUtils.mv(form_path, yaml_form_path)

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "YAML extension: validator rejected a valid form\n#{output}" unless status.success?
  abort "YAML extension: validator skipped the form\n#{output}" unless output.include?("#{yaml_form_path}: valid")

  File.write(yaml_form_path, File.read(yaml_form_path).sub("id: expected", "id: repository"))
  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "YAML extension: validator accepted duplicate ids" if status.success?
  abort "YAML extension: missing form path\n#{output}" unless output.include?(yaml_form_path)
  abort "YAML extension: missing duplicate-id error\n#{output}" unless output.include?("contains duplicate ids: repository")
end

puts "YAML extension: valid form accepted and invalid form rejected"

%w[--help -h].each do |argument|
  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, argument)
  abort "validator help #{argument}: expected success\n#{output}" unless status.success?
  abort "validator help #{argument}: missing usage\n#{output}" unless output == "Usage: ruby scripts/validate_issue_forms.rb\n"
end

puts "validator help flags: accepted"

Dir.mktmpdir("validate-issue-forms-help") do |directory|
  scripts_directory = File.join(directory, "scripts")
  FileUtils.mkdir_p(scripts_directory)
  validator_path = File.join(scripts_directory, "validate_issue_forms.rb")
  FileUtils.cp(VALIDATOR_PATH, validator_path)

  %w[--help -h].each do |argument|
    output, status = Open3.capture2e("ruby", validator_path, argument, chdir: directory)
    abort "validator help #{argument} without templates: expected success\n#{output}" unless status.success?
    abort "validator help #{argument} without templates: missing usage\n#{output}" unless output == "Usage: ruby scripts/validate_issue_forms.rb\n"
  end
end

puts "validator help flags without templates: accepted"

%w[--help -h].each do |argument|
  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, argument, "unexpected")
  abort "validator help #{argument} with extra argument: expected failure" if status.success?
  abort "validator help #{argument} with extra argument: missing usage\n#{output}" unless output == "Usage: ruby scripts/validate_issue_forms.rb\n"
end

puts "validator help flags with extra arguments: rejected"

["--unknown", "unexpected", ""].each do |argument|
  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, argument)
  abort "unsupported validator argument #{argument.inspect}: expected failure" if status.success?
  abort "unsupported validator argument #{argument.inspect}: missing usage\n#{output}" unless output == "Usage: ruby scripts/validate_issue_forms.rb\n"
end

puts "unsupported validator arguments: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior",
      "type: checkboxes\n    id: expected\n    attributes:\n      label: Expected behavior\n      options:\n        - label: I have checked the expected behavior\n          required: \"true\""
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "non-boolean checkbox required option: validator accepted an invalid requirement" if status.success?
  expected_error = "checkbox option required must be a boolean"
  abort "non-boolean checkbox required option: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "non-boolean checkbox required option: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior",
      "type: checkboxes\n    id: expected\n    attributes:\n      label: Expected behavior\n      options:\n        - label: I have checked the expected behavior\n          required: 1"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "numeric checkbox required option: validator accepted an invalid requirement" if status.success?
  expected_error = "checkbox option required must be a boolean"
  abort "numeric checkbox required option: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "numeric checkbox required option: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior",
      "type: checkboxes\n    id: expected\n    attributes:\n      label: Expected behavior\n      options:\n        - label: I have checked the expected behavior\n          unexpected: true"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "unknown checkbox option key: validator accepted an unsupported setting" if status.success?
  expected_error = "checkbox option contains unknown keys: unexpected"
  abort "unknown checkbox option key: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "unknown checkbox option key: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior",
      "type: checkboxes\n    id: expected\n    attributes:\n      label: Expected behavior\n      options:\n        - label: I have checked the expected behavior\n          required: false"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "optional checkbox required option: validator rejected a boolean false value\n#{output}" unless status.success?
end

puts "optional checkbox required option: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior",
      "type: checkboxes\n    id: expected\n    attributes:\n      label: Expected behavior\n      options:\n        - label: I have checked the expected behavior\n          required: true"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "required checkbox option: validator rejected a boolean true value\n#{output}" unless status.success?
end

puts "required checkbox option: accepted"

CASES = {
  "whitespace form name" => ["name: Bug report", "name: '   '", "missing"],
  "zero-width form name" => ["name: Bug report", "name: \"\\u200B\\u200C\\u200D\\u2060\"", "missing"],
  "whitespace form description" => ["description: Report a reproducible problem", "description: '   '", "missing"],
  "zero-width form description" => ["description: Report a reproducible problem", "description: \"\\u200B\"", "missing"],
  "non-string form description" => ["description: Report a reproducible problem", "description: 1", "missing"],
  "whitespace form title" => ['title: "[Bug]: "', "title: '   '", "missing"],
  "zero-width form title" => ['title: "[Bug]: "', "title: \"\\uFEFF\"", "missing"],
  "whitespace form label" => ["  - bug", "  - '   '", "labels must be an array of non-empty strings or a non-empty comma-delimited string"],
  "non-breaking-space form label" => ["  - bug", "  - \"\\u00A0\"", "labels must be an array of non-empty strings or a non-empty comma-delimited string"],
  "zero-width form label" => ["  - bug", "  - \"\\u200B\\u200C\\u200D\\u2060\\uFEFF\"", "labels must be an array of non-empty strings or a non-empty comma-delimited string"],
  "bidirectional form label" => ["  - bug", "  - \"\\u200E\\u2066\\u202A\"", "labels must be an array of non-empty strings or a non-empty comma-delimited string"],
  "zero-width duplicate form label" => ["  - bug", "  - bug\n  - \"b\\u200Bug\"", "labels must contain distinct non-empty strings"],
  "non-string form label" => ["  - bug", "  - 1", "labels must be an array of non-empty strings or a non-empty comma-delimited string"],
  "non-string form id" => ["id: repository", "id: 1", "entry id must be a non-empty string"],
  "whitespace attribute label" => ["label: Affected repository", "label: '   '", "is missing an attribute label"],
  "zero-width attribute label" => ["label: Affected repository", "label: \"\\u200B\"", "is missing an attribute label"],
  "non-string form assignees" => ['title: "[Bug]: "', "title: \"[Bug]: \"\nassignees: 1", "assignees must be an array of non-empty strings or a non-empty comma-delimited string"],
  "empty scalar assignees" => ['title: "[Bug]: "', "title: \"[Bug]: \"\nassignees: \"\"", "assignees must be an array of non-empty strings or a non-empty comma-delimited string"],
  "whitespace scalar assignees" => ['title: "[Bug]: "', "title: \"[Bug]: \"\nassignees: \"   \"", "assignees must be an array of non-empty strings or a non-empty comma-delimited string"],
  "invisible scalar assignees" => ['title: "[Bug]: "', "title: \"[Bug]: \"\nassignees: \"\u200B\"", "assignees must be an array of non-empty strings or a non-empty comma-delimited string"],
  "empty assignee array" => ['title: "[Bug]: "', "title: \"[Bug]: \"\nassignees: []", "assignees must be an array of non-empty strings or a non-empty comma-delimited string"],
  "empty comma-delimited assignee" => ['title: "[Bug]: "', "title: \"[Bug]: \"\nassignees: octocat,   ", "assignees must be an array of non-empty strings or a non-empty comma-delimited string"],
}.freeze

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub('title: "[Bug]: "', "title: \"[Bug]: \"\nprojects: 1"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "invalid projects value: validator accepted an unsupported project reference" if status.success?
  expected_error = "projects must be a non-empty PROJECT-OWNER/PROJECT-NUMBER string or array"
  abort "invalid projects value: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "invalid projects value: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  original = File.read(form_path)
  modified = original.sub('title: "[Bug]: "', "title: \"[Bug]: \"\nprojects: []")
  abort "empty project list: fixture anchor missing" if modified == original
  File.write(form_path, modified)

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "empty project list: validator accepted an empty array" if status.success?
  expected_error = "projects must be a non-empty PROJECT-OWNER/PROJECT-NUMBER string or array"
  abort "empty project list: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "empty project list: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub('title: "[Bug]: "', "title: \"[Bug]: \"\nprojects: fideslayer/0"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "zero project number: validator accepted an invalid project reference" if status.success?
  expected_error = "projects must be a non-empty PROJECT-OWNER/PROJECT-NUMBER string or array"
  abort "zero project number: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "zero project number: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub('title: "[Bug]: "', "title: \"[Bug]: \"\nprojects: fideslayer/1"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "valid projects value: validator rejected a supported project reference\n#{output}" unless status.success?
end

puts "valid projects value: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub('title: "[Bug]: "', "title: \"[Bug]: \"\nprojects:\n  - fideslayer/1\n  - fideslayer/2"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "project list: validator rejected supported project references\n#{output}" unless status.success?
end

puts "project list: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub('title: "[Bug]: "', "title: \"[Bug]: \"\nprojects: fideslayer/1, fideslayer/2"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "comma-delimited projects: validator rejected supported project references\n#{output}" unless status.success?
end

puts "comma-delimited projects: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub('title: "[Bug]: "', "title: \"[Bug]: \"\nprojects: fideslayer/1, "))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "empty comma-delimited project: validator accepted an invalid project reference" if status.success?
  expected_error = "projects must be a non-empty PROJECT-OWNER/PROJECT-NUMBER string or array"
  abort "empty comma-delimited project: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "empty comma-delimited project: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub('title: "[Bug]: "', "title: \"[Bug]: \"\nprojects: fideslayer/1, FIDESLAYER/1"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "duplicate comma-delimited projects: validator accepted redundant project references" if status.success?
  expected_error = "projects must contain distinct PROJECT-OWNER/PROJECT-NUMBER references"
  abort "duplicate comma-delimited projects: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "duplicate comma-delimited projects: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub('title: "[Bug]: "', "title: \"[Bug]: \"\nprojects:\n  - fideslayer/1\n  - fideslayer/1"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "duplicate project list: validator accepted repeated project references" if status.success?
  expected_error = "projects must contain distinct PROJECT-OWNER/PROJECT-NUMBER references"
  abort "duplicate project list: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "duplicate project list: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub('title: "[Bug]: "', "title: \"[Bug]: \"\nprojects:\n  - fideslayer/1\n  - FIDESLAYER/1"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "case-variant duplicate project list: validator accepted repeated project references" if status.success?
  expected_error = "projects must contain distinct PROJECT-OWNER/PROJECT-NUMBER references"
  abort "case-variant duplicate project list: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "case-variant duplicate project list: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub('title: "[Bug]: "', "title: \"[Bug]: \"\nprojects:\n  - fideslayer/1\n  - invalid"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "invalid project list: validator accepted an unsupported project reference\n#{output}" if status.success?
  expected_error = "projects must be a non-empty PROJECT-OWNER/PROJECT-NUMBER string or array"
  abort "invalid project list: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "invalid project list: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub("type: input", "type: unsupported"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "unsupported entry type: validator accepted an invalid issue form" if status.success?
  expected_error = "is not a supported issue form entry type"
  abort "unsupported entry type: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "unsupported entry type: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub("type: input", "type: []"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "non-scalar entry type: validator accepted an invalid issue form" if status.success?
  expected_error = "is not a supported issue form entry type"
  abort "non-scalar entry type: missing expected error\n#{output}" unless output.include?(expected_error)
  abort "non-scalar entry type: validator crashed\n#{output}" if output.include?("NoMethodError")
end

puts "non-scalar entry type: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub("type: textarea\n    id: expected", "type: upload\n    id: expected"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "unsupported upload entry type: validator accepted an unsupported issue form entry" if status.success?
  expected_error = "\"upload\" is not a supported issue form entry type"
  abort "unsupported upload entry type: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "unsupported upload entry type: rejected"

output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: File.join(REPOSITORY_ROOT, "scripts"))
abort "working-directory independence: validator rejected valid issue forms\n#{output}" unless status.success?

puts "working-directory independence: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  template_directory = File.join(directory, ".github", "ISSUE_TEMPLATE")
  File.symlink("bug_report.yml", File.join(template_directory, "duplicate.yml"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "symbolic issue form: validator accepted a linked template" if status.success?
  expected_error = "duplicate.yml: symbolic links are not allowed"
  abort "symbolic issue form: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "symbolic issue form: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  template_directory = File.join(directory, ".github", "ISSUE_TEMPLATE")
  config_path = File.join(template_directory, "config.yml")
  File.rename(config_path, File.join(template_directory, "config-target.yml"))
  File.symlink("config-target.yml", config_path)

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "symbolic issue form configuration: validator accepted a linked configuration" if status.success?
  expected_error = "config.yml: symbolic links are not allowed"
  abort "symbolic issue form configuration: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "symbolic issue form configuration: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  template_directory = File.join(directory, ".github", "ISSUE_TEMPLATE")
  nested_directory = File.join(directory, "nested-target")
  FileUtils.mkdir(nested_directory)
  FileUtils.cp(File.join(template_directory, "bug_report.yml"), File.join(nested_directory, "nested.yml"))
  File.symlink(nested_directory, File.join(template_directory, "nested"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "symlinked nested issue form directory: validator accepted a linked directory" if status.success?
  expected_error = "nested: symbolic links are not allowed"
  abort "symlinked nested issue form directory: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "symlinked nested issue form directory: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  unreadable_directory = File.join(directory, ".github", "ISSUE_TEMPLATE", "unreadable")
  FileUtils.mkdir(unreadable_directory)
  File.chmod(0o000, unreadable_directory)

  begin
    output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
    abort "unreadable issue form directory: validator accepted an unreadable directory" if status.success?
    abort "unreadable issue form directory: leaked a Ruby backtrace\n#{output}" if output.include?(".rb:")
    expected_error = "unreadable: permission denied"
    abort "unreadable issue form directory: missing expected error\n#{output}" unless output.include?(expected_error)
  ensure
    File.chmod(0o700, unreadable_directory)
  end
end

puts "unreadable issue form directory: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  template_directory = File.join(directory, ".github", "ISSUE_TEMPLATE")
  real_template_directory = File.join(directory, "real-template")
  FileUtils.mv(template_directory, real_template_directory)
  File.symlink(real_template_directory, template_directory)

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "symbolic issue template directory: validator accepted a linked directory" if status.success?
  expected_error = "ISSUE_TEMPLATE: symbolic links are not allowed"
  abort "symbolic issue template directory: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "symbolic issue template directory: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  File.symlink(File.join(REPOSITORY_ROOT, ".github"), File.join(directory, ".github"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "symbolic .github directory: validator accepted a linked parent directory" if status.success?
  expected_error = ".github: symbolic links are not allowed"
  abort "symbolic .github directory: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "symbolic .github directory: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub("type: input", "type: [input"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "invalid form YAML: validator accepted malformed YAML" if status.success?
  expected_error = "bug_report.yml: invalid YAML:"
  abort "invalid form YAML: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "invalid form YAML: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(config_path, "#{File.read(config_path)}---\nblank_issues_enabled: false\ncontact_links: []\n")

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "multiple YAML documents: validator accepted an invalid issue template configuration" if status.success?
  expected_error = "config.yml: must contain exactly one YAML document"
  abort "multiple YAML documents: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "multiple YAML documents: rejected"

[CONFIG_PATH, FORM_PATH].each do |relative_path|
  { "empty" => "", "comment-only" => "# No YAML document\n\n" }.each do |description, contents|
    name = "#{description} YAML #{File.basename(relative_path)}"
    Dir.mktmpdir("validate-issue-forms") do |directory|
      FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
      File.write(File.join(directory, relative_path), contents)

      output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
      abort "#{name}: validator accepted a file without a YAML document" if status.success?
      expected_error = "#{File.basename(relative_path)}: must contain exactly one YAML document"
      abort "#{name}: missing expected error\n#{output}" unless output.include?(expected_error)
    end

    puts "#{name}: rejected"
  end
end

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, "#{File.read(form_path)}---\nname: Duplicate document\n")

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "multiple form YAML documents: validator accepted an invalid issue form" if status.success?
  expected_error = "bug_report.yml: must contain exactly one YAML document"
  abort "multiple form YAML documents: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "multiple form YAML documents: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(config_path, File.read(config_path).sub("blank_issues_enabled: false", "blank_issues_enabled: false\nblank_issues_enabled: true"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "duplicate YAML mapping key: validator accepted an ambiguous issue template configuration" if status.success?
  expected_error = "contains duplicate YAML mapping keys: blank_issues_enabled"
  abort "duplicate YAML mapping key: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "duplicate YAML mapping key: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub("name: Bug report", "name: Bug report\nname: Duplicate bug report"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "duplicate form YAML mapping key: validator accepted an ambiguous issue form" if status.success?
  expected_error = "contains duplicate YAML mapping keys: name"
  abort "duplicate form YAML mapping key: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "duplicate form YAML mapping key: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "validations:\n      required: true",
      "validations:\n      required: true\n      required: false"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "nested duplicate YAML mapping key: validator accepted an ambiguous issue form" if status.success?
  expected_error = "contains duplicate YAML mapping keys: required"
  abort "nested duplicate YAML mapping key: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "nested duplicate YAML mapping key: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub("  - bug", "  - bug\n  - Bug"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "case-variant duplicate form labels: validator accepted redundant labels" if status.success?
  expected_error = "labels must contain distinct non-empty strings"
  abort "case-variant duplicate form labels: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "case-variant duplicate form labels: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub("value: |\n        Please remove secrets and personal data before submitting.", "value: \"\"")
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "blank markdown value: validator accepted an invalid issue form" if status.success?
  expected_error = "markdown entry value must be a non-empty string"
  abort "blank markdown value: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "blank markdown value: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub("value: |\n        Please remove secrets and personal data before submitting.", "value: \"\\u200B\\u2060\"")
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "invisible markdown value: validator accepted an unusable issue form message" if status.success?
  expected_error = "markdown entry value must be a non-empty string"
  abort "invisible markdown value: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "invisible markdown value: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub("value: |\n        Please remove secrets and personal data before submitting.", "value: true")
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "non-string markdown value: validator accepted an invalid issue form" if status.success?
  expected_error = "markdown entry value must be a non-empty string"
  abort "non-string markdown value: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "non-string markdown value: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub("type: markdown\n    attributes:", "type: markdown\n    validations:\n      required: true\n    attributes:")
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "markdown validations: validator accepted an invalid issue form" if status.success?
  expected_error = "markdown entries must not define validations"
  abort "markdown validations: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "markdown validations: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub("type: markdown\n    attributes:", "type: markdown\n    id: disclosure\n    attributes:")
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "markdown id: validator accepted an invalid issue form" if status.success?
  expected_error = "markdown entries must not define ids"
  abort "markdown id: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "markdown id: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub("type: textarea\n    id: expected", "type: dropdown\n    id: expected"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "dropdown options: validator accepted a dropdown without choices" if status.success?
  expected_error = "dropdown options must be a non-empty array of distinct non-empty strings"
  abort "dropdown options: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "dropdown options: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior",
      "type: dropdown\n    id: expected\n    attributes:\n      label: Expected behavior\n      options:\n        - \"\\u200B\""
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "invisible dropdown option: validator accepted an invalid choice" if status.success?
  expected_error = "dropdown options must be a non-empty array of distinct non-empty strings"
  abort "invisible dropdown option: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "invisible dropdown option: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior",
      "type: dropdown\n    id: expected\n    attributes:\n      label: Expected behavior\n      options:\n        - stable\n        - stable"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "duplicate dropdown options: validator accepted duplicate choices" if status.success?
  expected_error = "dropdown options must be a non-empty array of distinct non-empty strings"
  abort "duplicate dropdown options: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "duplicate dropdown options: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior",
      "type: dropdown\n    id: expected\n    attributes:\n      label: Expected behavior\n      options:\n        - stable\n        - Stable"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "case-variant duplicate dropdown options: validator accepted duplicate choices" if status.success?
  expected_error = "dropdown options must be a non-empty array of distinct non-empty strings"
  abort "case-variant duplicate dropdown options: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "case-variant duplicate dropdown options: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior",
      "type: dropdown\n    id: expected\n    attributes:\n      label: Expected behavior\n      options:\n        - stable\n      default: 1"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "out-of-range dropdown default: validator accepted an invalid default index" if status.success?
  expected_error = "dropdown default must be an index of an option"
  abort "out-of-range dropdown default: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "out-of-range dropdown default: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior",
      "type: dropdown\n    id: expected\n    attributes:\n      label: Expected behavior\n      options:\n        - stable\n      default: -1"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "negative dropdown default: validator accepted an invalid default index" if status.success?
  expected_error = "dropdown default must be an index of an option"
  abort "negative dropdown default: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "negative dropdown default: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior",
      "type: dropdown\n    id: expected\n    attributes:\n      label: Expected behavior\n      options:\n        - stable\n      default: \"0\""
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "non-integer dropdown default: validator accepted a string index" if status.success?
  expected_error = "dropdown default must be an index of an option"
  abort "non-integer dropdown default: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "non-integer dropdown default: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior",
      "type: dropdown\n    id: expected\n    attributes:\n      label: Expected behavior\n      options:\n        - stable\n      default: 0.0"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "floating-point dropdown default: validator accepted a non-integer index" if status.success?
  expected_error = "dropdown default must be an index of an option"
  abort "floating-point dropdown default: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "floating-point dropdown default: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior",
      "type: dropdown\n    id: expected\n    attributes:\n      label: Expected behavior\n      options:\n        - stable\n      default: 0"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "in-range dropdown default: validator rejected a valid default index\n#{output}" unless status.success?
end

puts "in-range dropdown default: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior",
      "type: dropdown\n    id: expected\n    attributes:\n      label: Expected behavior\n      options:\n        - stable\n        - preview\n      default: 1"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "last-option dropdown default: validator rejected a valid positive index\n#{output}" unless status.success?
end

puts "last-option dropdown default: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior",
      "type: dropdown\n    id: expected\n    attributes:\n      label: Expected behavior\n      options:\n        - stable\n      multiple: \"false\""
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "non-boolean dropdown multiple: validator accepted an invalid setting" if status.success?
  expected_error = "dropdown multiple must be a boolean"
  abort "non-boolean dropdown multiple: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "non-boolean dropdown multiple: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior",
      "type: dropdown\n    id: expected\n    attributes:\n      label: Expected behavior\n      options:\n        - stable\n      multiple: 1"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "numeric dropdown multiple: validator accepted an invalid setting" if status.success?
  expected_error = "dropdown multiple must be a boolean"
  abort "numeric dropdown multiple: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "numeric dropdown multiple: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior",
      "type: dropdown\n    id: expected\n    attributes:\n      label: Expected behavior\n      options:\n        - stable\n      multiple: false"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "boolean dropdown multiple: validator rejected a valid setting\n#{output}" unless status.success?
end

puts "boolean dropdown multiple: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior",
      "type: dropdown\n    id: expected\n    attributes:\n      label: Expected behavior\n      options:\n        - stable\n      multiple: true"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "multi-select dropdown: validator rejected a valid setting\n#{output}" unless status.success?
end

puts "multi-select dropdown: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub("type: textarea\n    id: expected", "type: checkboxes\n    id: expected"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "checkbox options: validator accepted checkboxes without choices" if status.success?
  expected_error = "checkbox options must be a non-empty array of mappings with distinct non-empty labels"
  abort "checkbox options: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "checkbox options: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior",
      "type: checkboxes\n    id: expected\n    attributes:\n      label: Expected behavior\n      options:\n        - label: \"\\u200B\""
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "invisible checkbox option: validator accepted an invalid choice" if status.success?
  expected_error = "checkbox options must be a non-empty array of mappings with distinct non-empty labels"
  abort "invisible checkbox option: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "invisible checkbox option: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior",
      "type: checkboxes\n    id: expected\n    attributes:\n      label: Expected behavior\n      options:\n        - I have checked the expected behavior"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "non-mapping checkbox option: validator accepted an invalid choice" if status.success?
  expected_error = "checkbox options must be a non-empty array of mappings with distinct non-empty labels"
  abort "non-mapping checkbox option: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "non-mapping checkbox option: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior",
      "type: checkboxes\n    id: expected\n    attributes:\n      label: Expected behavior\n      options:\n        - label: I have checked the expected behavior"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "checkbox options: validator rejected valid choices\n#{output}" unless status.success?
end

puts "checkbox options: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior",
      "type: checkboxes\n    id: expected\n    attributes:\n      label: Expected behavior\n      options:\n        - label: I have checked the expected behavior\n        - label: I have checked the expected behavior"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "duplicate checkbox options: validator accepted duplicate choices" if status.success?
  expected_error = "checkbox options must be a non-empty array of mappings with distinct non-empty labels"
  abort "duplicate checkbox options: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "duplicate checkbox options: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior",
      "type: checkboxes\n    id: expected\n    attributes:\n      label: Expected behavior\n      options:\n        - label: I have checked the expected behavior\n        - label: I Have Checked The Expected Behavior"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "case-variant duplicate checkbox options: validator accepted duplicate choices" if status.success?
  expected_error = "checkbox options must be a non-empty array of mappings with distinct non-empty labels"
  abort "case-variant duplicate checkbox options: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "case-variant duplicate checkbox options: rejected"

CASES.each do |name, (original, replacement, expected_error)|
  Dir.mktmpdir("validate-issue-forms") do |directory|
    FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
    form_path = File.join(directory, FORM_PATH)
    contents = File.read(form_path)
    abort "#{name}: fixture setup failed: missing #{original.inspect} in #{FORM_PATH}" unless contents.include?(original)
    File.write(form_path, contents.sub(original, replacement))

    output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
    abort "#{name}: validator accepted an invalid issue form" if status.success?
    abort "#{name}: missing expected error\n#{output}" unless output.include?(expected_error)
  end

  puts "#{name}: rejected"
end

CONFIG_CASES = {
  "non-boolean blank issues enabled" => ["blank_issues_enabled: false", "blank_issues_enabled: \"false\"", "blank_issues_enabled must be a boolean"],
  "whitespace contact link name" => ["name: FidesLayer documentation", "name: '   '", "contact_links[0].name must be a non-empty string"],
  "zero-width contact link name" => ["name: FidesLayer documentation", "name: \"\\u200B\"", "contact_links[0].name must be a non-empty string"],
  "bidirectional contact link name" => ["name: FidesLayer documentation", "name: \"\\u200E\\u2066\\u202A\"", "contact_links[0].name must be a non-empty string"],
  "non-string contact link name" => ["name: FidesLayer documentation", "name: true", "contact_links[0].name must be a non-empty string"],
  "non-HTTPS contact link URL" => ["url: https://docs.fideslayer.com", "url: http://docs.fideslayer.com", "contact_links[0].url must be an absolute HTTPS URL"],
  "relative contact link URL" => ["url: https://docs.fideslayer.com", "url: /support", "contact_links[0].url must be an absolute HTTPS URL"],
  "mailto contact link URL" => ["url: https://docs.fideslayer.com", "url: mailto:support@example.com", "contact_links[0].url must be an absolute HTTPS URL"],
  "scheme-relative contact link URL" => ["url: https://docs.fideslayer.com", "url: //docs.fideslayer.com", "contact_links[0].url must be an absolute HTTPS URL"],
  "dot-only contact link URL host" => ["url: https://docs.fideslayer.com", "url: https://.", "contact_links[0].url must be an absolute HTTPS URL"],
  "empty-label contact link URL host" => ["url: https://docs.fideslayer.com", "url: https://docs..fideslayer.com", "contact_links[0].url must be an absolute HTTPS URL"],
  "leading-hyphen contact link URL host" => ["url: https://docs.fideslayer.com", "url: https://-docs.fideslayer.com", "contact_links[0].url must be an absolute HTTPS URL"],
  "trailing-hyphen contact link URL host" => ["url: https://docs.fideslayer.com", "url: https://docs-.fideslayer.com", "contact_links[0].url must be an absolute HTTPS URL"],
  "underscore contact link URL host" => ["url: https://docs.fideslayer.com", "url: https://docs_fideslayer.com", "contact_links[0].url must be an absolute HTTPS URL"],
  "non-string contact link URL" => ["url: https://docs.fideslayer.com", "url: true", "contact_links[0].url must be a non-empty string"],
  "credential-bearing contact link URL" => ["url: https://docs.fideslayer.com", "url: https://user:password@docs.fideslayer.com", "contact_links[0].url must be an absolute HTTPS URL"],
  "empty-userinfo contact link URL" => ["url: https://docs.fideslayer.com", "url: https://@docs.fideslayer.com", "contact_links[0].url must be an absolute HTTPS URL"],
  "malformed contact link URL path" => ["url: https://docs.fideslayer.com", "url: https://docs.fideslayer.com/%zz", "contact_links[0].url must be an absolute HTTPS URL"],
  "malformed contact link URL query" => ["url: https://docs.fideslayer.com", "url: https://docs.fideslayer.com?query=%zz", "contact_links[0].url must be an absolute HTTPS URL"],
  "whitespace contact link about" => ["about: Read the documentation before opening a support issue.", "about: '   '", "contact_links[0].about must be a non-empty string"],
  "zero-width contact link about" => ["about: Read the documentation before opening a support issue.", "about: \"\\u200B\"", "contact_links[0].about must be a non-empty string"],
  "non-string contact link about" => ["about: Read the documentation before opening a support issue.", "about: 1", "contact_links[0].about must be a non-empty string"],
}.freeze

CONFIG_CASES.each do |name, (original, replacement, expected_error)|
  Dir.mktmpdir("validate-issue-forms") do |directory|
    FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
    config_path = File.join(directory, CONFIG_PATH)
    contents = File.read(config_path)
    abort "#{name}: fixture setup failed: missing #{original.inspect} in #{CONFIG_PATH}" unless contents.include?(original)
    File.write(config_path, contents.sub(original, replacement))

    output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
    abort "#{name}: validator accepted an invalid issue template configuration" if status.success?
    abort "#{name}: missing expected error\n#{output}" unless output.include?(expected_error)
  end

  puts "#{name}: rejected"
end

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(config_path, File.read(config_path).sub("url: https://docs.fideslayer.com", "url: https://docs.fideslayer.com#section%20one"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "percent-encoded contact link fragment: validator rejected a valid URL\n#{output}" unless status.success?
end

puts "percent-encoded contact link fragment: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(config_path, File.read(config_path).sub("https://docs.fideslayer.com", "https://docs.fideslayer.com/%FF"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "percent-encoded contact link octet: validator rejected a valid URL\n#{output}" unless status.success?
end

puts "percent-encoded contact link octet: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(config_path, "blank_issues_enabled: false\ncontact_links: documentation\n")

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "non-array contact links: validator accepted an invalid issue template configuration" if status.success?
  expected_error = "contact_links must be an array"
  abort "non-array contact links: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "non-array contact links: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(config_path, "blank_issues_enabled: false\ncontact_links: []\n")

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "empty contact links: validator rejected a valid issue template configuration\n#{output}" unless status.success?
end

puts "empty contact links: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  hostname = Array.new(4, "a" * 63).join(".")
  File.write(config_path, File.read(config_path).sub("https://docs.fideslayer.com", "https://#{hostname}"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "overlong contact link host: validator accepted a hostname longer than 253 characters" if status.success?
  expected_error = "contact_links[0].url must be an absolute HTTPS URL"
  abort "overlong contact link host: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "overlong contact link host: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  hostname = ["a" * 63, "b" * 63, "c" * 63, "d" * 61].join(".")
  abort "maximum contact link host: expected a 253-character hostname" unless hostname.length == 253
  File.write(config_path, File.read(config_path).sub("https://docs.fideslayer.com", "https://#{hostname}"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "maximum contact link host: validator rejected a valid 253-character hostname\n#{output}" unless status.success?
end

puts "maximum contact link host: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  hostname_label = "a" * 63
  abort "maximum contact link label: expected a 63-character hostname label" unless hostname_label.length == 63
  File.write(config_path, File.read(config_path).sub("https://docs.fideslayer.com", "https://#{hostname_label}.com"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "maximum contact link label: validator rejected a valid 63-character hostname label\n#{output}" unless status.success?
end

puts "maximum contact link label: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  hostname = "a" * 64
  File.write(config_path, File.read(config_path).sub("https://docs.fideslayer.com", "https://#{hostname}.com"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "overlong contact link label: validator accepted a hostname label longer than 63 characters" if status.success?
  expected_error = "contact_links[0].url must be an absolute HTTPS URL"
  abort "overlong contact link label: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "overlong contact link label: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(config_path, "#{File.read(config_path)}unexpected: true\n")

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "unknown configuration key: validator accepted an unsupported setting" if status.success?
  expected_error = "contains unknown keys: unexpected"
  abort "unknown configuration key: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "unknown configuration key: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(config_path, "#{File.read(config_path)}1: true\n")

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "non-string configuration key: validator accepted an unsupported setting" if status.success?
  expected_error = "contains unknown keys: 1"
  abort "non-string configuration key: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "non-string configuration key: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, "#{File.read(form_path)}unexpected: true\n")

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "unknown form key: validator accepted an unsupported setting" if status.success?
  expected_error = "contains unknown keys: unexpected"
  abort "unknown form key: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "unknown form key: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub("id: repository", "id: repository\n    unexpected: true")
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "unknown body entry key: validator accepted an unsupported setting" if status.success?
  expected_error = "body entry contains unknown keys: unexpected"
  abort "unknown body entry key: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "unknown body entry key: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub("label: Affected repository", "label: Affected repository\n      unexpected: true")
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "unknown input attribute key: validator accepted an unsupported setting" if status.success?
  expected_error = "input entry attributes contain unknown keys: unexpected"
  abort "unknown input attribute key: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "unknown input attribute key: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior",
      "type: dropdown\n    id: expected\n    attributes:\n      label: Expected behavior\n      placeholder: e.g. stable\n      options:\n        - stable"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "input-only attribute key on dropdown: validator accepted an unsupported setting" if status.success?
  expected_error = "dropdown entry attributes contain unknown keys: placeholder"
  abort "input-only attribute key on dropdown: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "input-only attribute key on dropdown: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(config_path, "contact_links: []\n")

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "missing blank issues setting: validator accepted an incomplete issue template configuration" if status.success?
  expected_error = "blank_issues_enabled must be a boolean"
  abort "missing blank issues setting: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "missing blank issues setting: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(config_path, "blank_issues_enabled: false\ncontact_links:\n  - documentation\n")

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "non-mapping contact link: validator accepted an invalid issue template configuration" if status.success?
  expected_error = "contact_links[0] must be a mapping"
  abort "non-mapping contact link: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "non-mapping contact link: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    File.read(config_path).sub(
      "about: Read the documentation before opening a support issue.",
      "about: Read the documentation before opening a support issue.\n    unexpected: true"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "unknown contact link key: validator accepted an unsupported setting" if status.success?
  expected_error = "contact_links[0] contains unknown keys: unexpected"
  abort "unknown contact link key: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "unknown contact link key: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Documentation\n    url: https://docs.fideslayer.com\n    about: Read the docs.\n  - name: Duplicate documentation\n    url: https://docs.fideslayer.com\n    about: This must be rejected.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "duplicate contact link URL: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://docs.fideslayer.com"
  abort "duplicate contact link URL: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "duplicate contact link URL: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Documentation\n    url: https://docs.fideslayer.com\n    about: Read the docs.\n  - name: Documentation\n    url: https://github.com/fideslayer/.github/blob/main/SUPPORT.md\n    about: Read the support guidance.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "duplicate contact link name: validator accepted ambiguous routing" if status.success?
  expected_error = "contact_links contains duplicate names: Documentation"
  abort "duplicate contact link name: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "duplicate contact link name: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Documentation\n    url: https://docs.fideslayer.com\n    about: Read the docs.\n  - name: documentation\n    url: https://github.com/fideslayer/.github/blob/main/SUPPORT.md\n    about: Read the support guidance.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "case-variant duplicate contact link name: validator accepted ambiguous routing" if status.success?
  expected_error = "contact_links contains duplicate names: Documentation"
  abort "case-variant duplicate contact link name: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "case-variant duplicate contact link name: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Documentation\n    url: https://docs.fideslayer.com\n    about: First link.\n  - name: Duplicate documentation\n    url: HTTPS://docs.fideslayer.com\n    about: Same destination with a case-variant scheme.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "case-variant duplicate contact link URL: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://docs.fideslayer.com"
  abort "case-variant duplicate contact link URL: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "case-variant duplicate contact link URL: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Documentation\n    url: https://docs.fideslayer.com\n    about: First link.\n  - name: Dotted documentation\n    url: https://docs.fideslayer.com.\n    about: Same DNS destination with a trailing dot.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "trailing-dot duplicate contact link URL: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://docs.fideslayer.com/"
  abort "trailing-dot duplicate contact link URL: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "trailing-dot duplicate contact link URL: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Documentation\n    url: https://docs.fideslayer.com\n    about: First link.\n  - name: Empty-query documentation\n    url: https://docs.fideslayer.com?\n    about: Same destination with an empty query.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "empty-query duplicate contact link URL: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://docs.fideslayer.com/"
  abort "empty-query duplicate contact link URL: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "empty-query duplicate contact link URL: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Documentation\n    url: https://docs.fideslayer.com\n    about: First link.\n  - name: Empty-fragment documentation\n    url: https://docs.fideslayer.com#\n    about: Same destination with an empty fragment.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "empty-fragment duplicate contact link URL: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://docs.fideslayer.com/"
  abort "empty-fragment duplicate contact link URL: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "empty-fragment duplicate contact link URL: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Team documentation\n    url: https://docs.fideslayer.com/~team\n    about: First link.\n  - name: Encoded team documentation\n    url: https://docs.fideslayer.com/%7Eteam\n    about: Same destination with an encoded unreserved path character.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "encoded-unreserved duplicate contact link URL: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://docs.fideslayer.com/~team"
  abort "encoded-unreserved duplicate contact link URL: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "encoded-unreserved duplicate contact link URL: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Compressed IPv6 documentation\n    url: https://[2001:db8::1]\n    about: First representation.\n  - name: Expanded IPv6 documentation\n    url: https://[2001:0db8:0:0:0:0:0:1]\n    about: Same IPv6 destination.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "equivalent IPv6 contact link URLs: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://[2001:db8::1]/"
  abort "equivalent IPv6 contact link URLs: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "equivalent IPv6 contact link URLs: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(config_path, File.read(config_path).sub("https://docs.fideslayer.com", "https://192.0.2.1"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "IPv4 contact link URL: validator rejected a supported IPv4 host\n#{output}" unless status.success?
end

puts "IPv4 contact link URL: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(config_path, File.read(config_path).sub("https://docs.fideslayer.com", "https://[::ffff:192.0.2.1]"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "IPv4-mapped IPv6 contact link URL: validator rejected a supported IPv6 host\n#{output}" unless status.success?
end

puts "IPv4-mapped IPv6 contact link URL: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub("validations:\n      required: true", "validations:\n      required: \"true\"")
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "non-boolean required validation: validator accepted a string" if status.success?
  expected_error = "validations.required must be a boolean"
  abort "non-boolean required validation: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "non-boolean required validation: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub("validations:\n      required: true", "validations:\n      required: false"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "optional validation: validator rejected a boolean false value\n#{output}" unless status.success?
end

puts "optional validation: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub("validations:\n      required: true", "validations: []")
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "non-mapping validation: validator accepted an array" if status.success?
  expected_error = "validations must be a mapping"
  abort "non-mapping validation: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "non-mapping validation: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub("validations:\n      required: true", "validations:\n      required: true\n      unexpected: true")
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "unknown validation key: validator accepted an unsupported setting" if status.success?
  expected_error = "validations contains unknown keys: unexpected"
  abort "unknown validation key: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "unknown validation key: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links: &links\n  - name: Docs\n    url: https://docs.fideslayer.com\n    about: Docs\nextra: *links\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "YAML alias: validator accepted an invalid issue template configuration" if status.success?
  # Psych 3 (Ruby 3.0 and older) reports "Unknown alias"; Psych 4+ reports "Alias parsing was not enabled".
  expected_errors = [
    "config.yml: invalid YAML: Unknown alias: links",
    "config.yml: invalid YAML: Alias parsing was not enabled",
  ]
  abort "YAML alias: missing expected error\n#{output}" unless expected_errors.any? { |error| output.include?(error) }
end

puts "YAML alias: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub("id: expected", "id: repository"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "duplicate form ids: validator accepted duplicate ids" if status.success?
  expected_error = "contains duplicate ids: repository"
  abort "duplicate form ids: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "duplicate form ids: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  original = File.read(form_path)
  modified = original.sub("id: actual", "id: repository")
  abort "non-adjacent duplicate form ids: fixture anchor missing" if modified == original
  File.write(form_path, modified)

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "non-adjacent duplicate form ids: validator accepted duplicate ids" if status.success?
  expected_error = "contains duplicate ids: repository"
  abort "non-adjacent duplicate form ids: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "non-adjacent duplicate form ids: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub("id: repository", "id: first name"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "invalid form id: validator accepted spaces in an issue form id" if status.success?
  expected_error = "entry id must contain only alphanumeric characters, hyphens, or underscores"
  abort "invalid form id: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "invalid form id: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub('title: "[Bug]: "', "title: \"[Bug]: \"\nassignees: octocat, hubot"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "comma-delimited assignees: validator rejected a valid issue form\n#{output}" unless status.success?
end

puts "comma-delimited assignees: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub('title: "[Bug]: "', "title: \"[Bug]: \"\nassignees: octocat, OCTOCAT"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "duplicate comma-delimited assignees: validator accepted redundant assignees" if status.success?
  expected_error = "assignees must contain distinct non-empty strings"
  abort "duplicate comma-delimited assignees: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "duplicate comma-delimited assignees: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub('title: "[Bug]: "', "title: \"[Bug]: \"\nassignees:\n  - octocat\n  - OCTOCAT"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "duplicate assignee array: validator accepted redundant assignees" if status.success?
  expected_error = "assignees must contain distinct non-empty strings"
  abort "duplicate assignee array: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "duplicate assignee array: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub('title: "[Bug]: "', "title: \"[Bug]: \"\nassignees:\n  - octocat\n  - hubot"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "assignee array: validator rejected a valid issue form\n#{output}" unless status.success?
end

puts "assignee array: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  feature_form_path = File.join(directory, ".github", "ISSUE_TEMPLATE", "feature_request.yml")
  File.write(feature_form_path, File.read(feature_form_path).sub("name: Feature request", "name: Bug report"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "duplicate form names: validator accepted ambiguous issue form names" if status.success?
  expected_error = "contains duplicate names: Bug report"
  abort "duplicate form names: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "duplicate form names: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  feature_form_path = File.join(directory, ".github", "ISSUE_TEMPLATE", "feature_request.yml")
  File.write(feature_form_path, File.read(feature_form_path).sub("name: Feature request", "name: bug report"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "case-variant duplicate form names: validator accepted ambiguous issue form names" if status.success?
  expected_error = "contains duplicate names: Bug report"
  abort "case-variant duplicate form names: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "case-variant duplicate form names: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub("name: Bug report", "name: Bug"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "short form name: validator accepted a form name with three characters" if status.success?
  expected_error = "name must be more than 3 characters"
  abort "short form name: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "short form name: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub("name: Bug report", "name: Bugs"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "minimum-length form name: validator rejected a form name with four characters\n#{output}" unless status.success?
end

puts "minimum-length form name: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub("labels:\n  - bug", "labels: 1"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "non-string form labels: validator accepted a numeric label value" if status.success?
  expected_error = "labels must be an array of non-empty strings or a non-empty comma-delimited string"
  abort "non-string form labels: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "non-string form labels: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub("labels:\n  - bug", "labels: []"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "empty form labels: validator accepted an empty label list" if status.success?
  expected_error = "labels must be an array of non-empty strings or a non-empty comma-delimited string"
  abort "empty form labels: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "empty form labels: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub("labels:\n  - bug", "labels: bug, enhancement"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "comma-delimited form labels: validator rejected a supported label list\n#{output}" unless status.success?
end

puts "comma-delimited form labels: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub("labels:\n  - bug", "labels: bug, "))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "empty comma-delimited form label: validator accepted an invalid label list" if status.success?
  expected_error = "labels must be an array of non-empty strings or a non-empty comma-delimited string"
  abort "empty comma-delimited form label: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "empty comma-delimited form label: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub("labels:\n  - bug", "labels: bug, Bug"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "duplicate comma-delimited form labels: validator accepted redundant labels" if status.success?
  expected_error = "labels must contain distinct non-empty strings"
  abort "duplicate comma-delimited form labels: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "duplicate comma-delimited form labels: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    "name: Bug report\ndescription: Report a reproducible problem\ntitle: \"[Bug]: \"\nbody: []\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "empty form body: validator accepted an issue form without entries" if status.success?
  expected_error = "body must be a non-empty array"
  abort "empty form body: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "empty form body: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    "name: Bug report\ndescription: Report a reproducible problem\ntitle: \"[Bug]: \"\nbody: false\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "non-array form body: validator accepted an invalid issue form" if status.success?
  expected_error = "body must be a non-empty array"
  abort "non-array form body: missing expected error\n#{output}" unless output.include?(expected_error)
  abort "non-array form body: validator crashed\n#{output}" if output.include?("NoMethodError")
end

puts "non-array form body: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    "name: Bug report\ndescription: Report a reproducible problem\ntitle: \"[Bug]: \"\nbody:\n  - true\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "non-mapping body entry: validator accepted an invalid issue form" if status.success?
  expected_error = "body entries must be mappings"
  abort "non-mapping body entry: missing expected error\n#{output}" unless output.include?(expected_error)
  abort "non-mapping body entry: validator crashed\n#{output}" if output.include?("NoMethodError")
end

puts "non-mapping body entry: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "label: Expected behavior",
      "label: Expected behavior\n      render: true"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "non-string textarea render: validator accepted an invalid rendering mode" if status.success?
  expected_error = "textarea render must be a string"
  abort "non-string textarea render: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "non-string textarea render: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "label: Expected behavior",
      "label: Expected behavior\n      render: \"   \""
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "blank textarea render: validator accepted an empty rendering mode" if status.success?
  expected_error = "textarea render must be a non-empty string"
  abort "blank textarea render: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "blank textarea render: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "label: Expected behavior",
      "label: Expected behavior\n      render: \"\""
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "empty textarea render: validator accepted an empty rendering mode" if status.success?
  expected_error = "textarea render must be a non-empty string"
  abort "empty textarea render: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "empty textarea render: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "label: Expected behavior",
      "label: Expected behavior\n      render: \"\\u200B\\u2060\""
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "invisible textarea render: validator accepted an unusable rendering mode" if status.success?
  expected_error = "textarea render must be a non-empty string"
  abort "invisible textarea render: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "invisible textarea render: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    <<~YAML
      #{File.read(form_path)}
        - type: checkboxes
          id: consent
          attributes:
            label: Consent
            description: true
            options:
              - label: I agree
        - type: dropdown
          id: severity
          attributes:
            label: Severity
            description: false
            options:
              - Low
    YAML
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "non-string choice descriptions: validator accepted invalid descriptions" if status.success?
  expected_errors = ["checkboxes description must be a string", "dropdown description must be a string"]
  missing_errors = expected_errors.reject { |expected_error| output.include?(expected_error) }
  abort "non-string choice descriptions: missing expected errors\n#{output}" unless missing_errors.empty?
end

puts "non-string choice descriptions: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior\n      description: What did you expect to happen?",
      "type: checkboxes\n    id: expected\n    attributes:\n      label: Confirmation\n      description: Select every applicable confirmation.\n      options:\n        - label: I have checked the expected behavior"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "checkbox description: validator rejected a supported string description\n#{output}" unless status.success?
end

puts "checkbox description: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: textarea\n    id: expected\n    attributes:\n      label: Expected behavior\n      description: What did you expect to happen?",
      "type: checkboxes\n    id: expected\n    attributes:\n      label: Confirmation\n      description: Select every applicable confirmation.\n      options:\n        - label: I have checked the expected behavior\n          required: true"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "required checkbox description: validator rejected a supported checkbox configuration\n#{output}" unless status.success?
end

puts "required checkbox description: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub("placeholder: e.g. fideslayer/web", "placeholder: true")
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "non-string input placeholder: validator accepted an invalid placeholder" if status.success?
  expected_error = "input placeholder must be a string"
  abort "non-string input placeholder: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "non-string input placeholder: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub('title: "[Bug]: "', "title: \"[Bug]: \"\ntype: bug"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "issue type: validator rejected a supported top-level issue type\n#{output}" unless status.success?
end

puts "issue type: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub('title: "[Bug]: "', "title: \"[Bug]: \"\ntype: '   '"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "blank issue type: validator accepted an invalid top-level issue type" if status.success?
  expected_error = "type must be a non-empty string"
  abort "blank issue type: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "blank issue type: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub('title: "[Bug]: "', "title: \"[Bug]: \"\ntype: \"\\u200B\""))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "invisible issue type: validator accepted an invalid top-level issue type" if status.success?
  expected_error = "type must be a non-empty string"
  abort "invisible issue type: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "invisible issue type: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(form_path, File.read(form_path).sub('title: "[Bug]: "', "title: \"[Bug]: \"\ntype: 1"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "non-string issue type: validator accepted an invalid top-level issue type" if status.success?
  expected_error = "type must be a non-empty string"
  abort "non-string issue type: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "non-string issue type: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "label: Expected behavior",
      "label: Expected behavior\n      render: shell"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "textarea render mode: validator rejected a valid rendering mode\n#{output}" unless status.success?
end

puts "textarea render mode: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "label: Expected behavior",
      "label: Expected behavior\n      value: The expected behavior is documented."
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "textarea default value: validator rejected a valid default value\n#{output}" unless status.success?
end

puts "textarea default value: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "placeholder: e.g. fideslayer/web",
      "placeholder: e.g. fideslayer/web\n      value: fideslayer/web"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "input default value: validator rejected a valid default value\n#{output}" unless status.success?
end

puts "input default value: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub("placeholder: e.g. fideslayer/web", "placeholder: e.g. fideslayer/web\n      value: 1")
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "non-string input value: validator accepted an invalid default value" if status.success?
  expected_error = "input value must be a string"
  abort "non-string input value: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "non-string input value: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "label: Expected behavior",
      "label: Expected behavior\n      value: 1"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "non-string textarea value: validator accepted an invalid default value" if status.success?
  expected_error = "textarea value must be a string"
  abort "non-string textarea value: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "non-string textarea value: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub("placeholder: e.g. fideslayer/web", "placeholder: e.g. fideslayer/web\n      value: \"\"")
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "empty-string input value: validator rejected a valid default value\n#{output}" unless status.success?
end

puts "empty-string input value: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "label: Expected behavior",
      "label: Expected behavior\n      value: \"\""
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "empty-string textarea value: validator rejected a valid default value\n#{output}" unless status.success?
end

puts "empty-string textarea value: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path)
      .sub("type: textarea\n    id: expected", "type: upload\n    id: expected")
      .sub(
        "description: What did you expect to happen?\n    validations:",
        "description: What did you expect to happen?\n    validations:\n      accept: .png,.log"
      )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "unsupported upload accept validation: validator accepted an unsupported validation key" if status.success?
  expected_error = "validations contains unknown keys: accept"
  abort "unsupported upload accept validation: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "unsupported upload accept validation: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Team documentation\n    url: https://docs.fideslayer.com/guide?view=~team\n    about: First link.\n  - name: Encoded team documentation\n    url: https://docs.fideslayer.com/guide?view=%7Eteam\n    about: Same destination with an encoded unreserved query character.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "encoded-unreserved duplicate contact link query: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://docs.fideslayer.com/guide?view=~team"
  abort "encoded-unreserved duplicate contact link query: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "encoded-unreserved duplicate contact link query: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Team documentation\n    url: https://docs.fideslayer.com/guide#view=~team\n    about: First link.\n  - name: Encoded team documentation\n    url: https://docs.fideslayer.com/guide#view=%7Eteam\n    about: Same destination with an encoded unreserved fragment character.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "encoded-unreserved duplicate contact link fragment: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://docs.fideslayer.com/guide#view=~team"
  abort "encoded-unreserved duplicate contact link fragment: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "encoded-unreserved duplicate contact link fragment: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Encoded slash documentation\n    url: https://docs.fideslayer.com/guide#section=%2Foverview\n    about: First link.\n  - name: Lowercase encoded slash documentation\n    url: https://docs.fideslayer.com/guide#section=%2foverview\n    about: Same destination with a lowercase percent escape.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "percent-escape case duplicate contact link fragment: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://docs.fideslayer.com/guide#section=%2Foverview"
  abort "percent-escape case duplicate contact link fragment: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "percent-escape case duplicate contact link fragment: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Encoded slash documentation\n    url: https://docs.fideslayer.com/guide?section=%2Foverview\n    about: First link.\n  - name: Lowercase encoded slash documentation\n    url: https://docs.fideslayer.com/guide?section=%2foverview\n    about: Same destination with a lowercase percent escape.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "percent-escape case duplicate contact link query: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://docs.fideslayer.com/guide?section=%2Foverview"
  abort "percent-escape case duplicate contact link query: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "percent-escape case duplicate contact link query: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    File.read(config_path).sub("url: https://docs.fideslayer.com", "url: https://docs.fideslayer.com:99999")
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "out-of-range contact link port: validator accepted an invalid HTTPS URL" if status.success?
  expected_error = "contact_links[0].url must be an absolute HTTPS URL"
  abort "out-of-range contact link port: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "out-of-range contact link port: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    File.read(config_path).sub("url: https://docs.fideslayer.com", "url: https://docs.fideslayer.com:0")
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "zero contact link port: validator accepted an invalid HTTPS URL" if status.success?
  expected_error = "contact_links[0].url must be an absolute HTTPS URL"
  abort "zero contact link port: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "zero contact link port: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    File.read(config_path).sub("url: https://docs.fideslayer.com", "url: https://docs.fideslayer.com:65535")
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "maximum contact link port: validator rejected a valid HTTPS URL\n#{output}" unless status.success?
end

puts "maximum contact link port: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    File.read(config_path).sub("url: https://docs.fideslayer.com", "url: https://docs.fideslayer.com#fragment=%zz")
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "malformed contact link fragment: validator accepted an invalid HTTPS URL" if status.success?
  expected_error = "contact_links[0].url must be an absolute HTTPS URL"
  abort "malformed contact link fragment: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "malformed contact link fragment: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "#{File.read(config_path)}\n  - name: Default-port duplicate documentation\n    url: https://docs.fideslayer.com:443\n    about: The same destination with an explicit HTTPS default port.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "default-port duplicate contact link URL: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://docs.fideslayer.com/"
  abort "default-port duplicate contact link URL: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "default-port duplicate contact link URL: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "#{File.read(config_path)}\n  - name: Leading-zero default-port duplicate documentation\n    url: https://docs.fideslayer.com:0443\n    about: The same destination with a leading-zero HTTPS default port.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "leading-zero default-port duplicate contact link URL: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://docs.fideslayer.com/"
  abort "leading-zero default-port duplicate contact link URL: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "leading-zero default-port duplicate contact link URL: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Canonical non-default port documentation\n    url: https://docs.fideslayer.com:444/\n    about: First link.\n  - name: Leading-zero non-default port documentation\n    url: https://docs.fideslayer.com:0444/\n    about: Same destination with a leading-zero non-default port.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "leading-zero non-default-port duplicate contact link URL: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://docs.fideslayer.com:444/"
  abort "leading-zero non-default-port duplicate contact link URL: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "leading-zero non-default-port duplicate contact link URL: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "#{File.read(config_path)}\n  - name: Empty-port duplicate documentation\n    url: https://docs.fideslayer.com:/\n    about: The same destination with an empty explicit port.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "empty-port duplicate contact link URL: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://docs.fideslayer.com/"
  abort "empty-port duplicate contact link URL: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "empty-port duplicate contact link URL: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Documentation\n    url: https://docs.fideslayer.com/guide\n    about: First link.\n  - name: Dot-segment documentation\n    url: https://docs.fideslayer.com/guide/../guide\n    about: The same destination with a dot segment.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "dot-segment duplicate contact link URL: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://docs.fideslayer.com/guide"
  abort "dot-segment duplicate contact link URL: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "dot-segment duplicate contact link URL: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Documentation\n    url: https://docs.fideslayer.com/guide\n    about: First link.\n  - name: Encoded dot-segment documentation\n    url: https://docs.fideslayer.com/guide/%2e%2e/guide\n    about: The same destination with an encoded dot segment.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "encoded dot-segment duplicate contact link URL: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://docs.fideslayer.com/guide"
  abort "encoded dot-segment duplicate contact link URL: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "encoded dot-segment duplicate contact link URL: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Encoded slash documentation\n    url: https://docs.fideslayer.com/guide%2Foverview\n    about: First link.\n  - name: Lowercase encoded slash documentation\n    url: https://docs.fideslayer.com/guide%2foverview\n    about: Same destination with a lowercase percent escape.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "percent-escape case duplicate contact link path: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://docs.fideslayer.com/guide%2Foverview"
  abort "percent-escape case duplicate contact link path: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "percent-escape case duplicate contact link path: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Documentation\n    url: https://docs.fideslayer.com\n    about: First link.\n  - name: Case-variant documentation\n    url: https://DOCS.FIDESLAYER.COM\n    about: Same destination with a case-variant host.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "case-variant duplicate contact link host: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://docs.fideslayer.com/"
  abort "case-variant duplicate contact link host: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "case-variant duplicate contact link host: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Documentation\n    url: https://docs.fideslayer.com/guide/\n    about: First link.\n  - name: Trailing-dot-segment documentation\n    url: https://docs.fideslayer.com/guide/.\n    about: Same destination with a trailing dot segment.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "trailing dot-segment duplicate contact link URL: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://docs.fideslayer.com/guide/"
  abort "trailing dot-segment duplicate contact link URL: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "trailing dot-segment duplicate contact link URL: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(config_path, File.read(config_path).sub("https://docs.fideslayer.com", "HTTPS://docs.fideslayer.com"))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "uppercase HTTPS contact link URL: validator rejected a case-insensitive HTTPS scheme\n#{output}" unless status.success?
end

puts "uppercase HTTPS contact link URL: accepted"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Dotted IPv4-mapped IPv6 documentation\n    url: https://[::ffff:192.0.2.1]\n    about: First representation.\n  - name: Hexadecimal IPv4-mapped IPv6 documentation\n    url: https://[::ffff:c000:201]\n    about: Same destination.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "equivalent IPv4-mapped IPv6 contact link URLs: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://[::ffff:192.0.2.1]/"
  abort "equivalent IPv4-mapped IPv6 contact link URLs: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "equivalent IPv4-mapped IPv6 contact link URLs: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Encoded slash fragment documentation\n    url: https://docs.fideslayer.com/guide#%2Foverview\n    about: First link.\n  - name: Lowercase encoded slash fragment documentation\n    url: https://docs.fideslayer.com/guide#%2foverview\n    about: Same destination with a lowercase percent escape in the fragment.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "percent-escape case duplicate contact link plain fragment: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://docs.fideslayer.com/guide#%2Foverview"
  abort "percent-escape case duplicate contact link plain fragment: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "percent-escape case duplicate contact link plain fragment: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: IPv6 documentation\n    url: https://[2001:db8::1]\n    about: First link.\n  - name: Explicit default-port IPv6 documentation\n    url: https://[2001:db8::1]:443\n    about: Same destination with the explicit HTTPS default port.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "default-port duplicate IPv6 contact link URL: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://[2001:db8::1]/"
  abort "default-port duplicate IPv6 contact link URL: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "default-port duplicate IPv6 contact link URL: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    <<~YAML
      #{File.read(form_path)}
        - type: input
          id: scalar_attributes
          attributes: not a mapping
    YAML
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "scalar body entry attributes: validator accepted a non-mapping attributes value" if status.success?
  abort "scalar body entry attributes: validator crashed instead of reporting an error\n#{output}" if output.include?("(TypeError)")
  expected_errors = ["\"input\" entry attributes must be a mapping", "is missing an attribute label"]
  missing_errors = expected_errors.reject { |expected_error| output.include?(expected_error) }
  abort "scalar body entry attributes: missing expected errors\n#{output}" unless missing_errors.empty?
end

puts "scalar body entry attributes: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.write(
    form_path,
    File.read(form_path).sub(
      "type: markdown\n    attributes:\n      value: |\n        Please remove secrets and personal data before submitting.",
      "type: markdown\n    attributes: not a mapping"
    )
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "scalar markdown entry attributes: validator accepted a non-mapping attributes value" if status.success?
  abort "scalar markdown entry attributes: validator crashed instead of reporting an error\n#{output}" if output.include?("(TypeError)")
  expected_errors = ["\"markdown\" entry attributes must be a mapping", "markdown entry value must be a non-empty string"]
  missing_errors = expected_errors.reject { |expected_error| output.include?(expected_error) }
  abort "scalar markdown entry attributes: missing expected errors\n#{output}" unless missing_errors.empty?
end

puts "scalar markdown entry attributes: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Documentation\n    url: https://docs.fideslayer.com/guide\n    about: First link.\n  - name: Mixed encoded dot documentation\n    url: https://docs.fideslayer.com/guide/.%2e/guide\n    about: Same destination with a mixed literal and encoded dot segment.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "mixed encoded dot-segment duplicate contact link URL: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://docs.fideslayer.com/guide"
  abort "mixed encoded dot-segment duplicate contact link URL: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "mixed encoded dot-segment duplicate contact link URL: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Encoded octet documentation\n    url: https://docs.fideslayer.com/guides/%FF\n    about: First link.\n  - name: Lowercase encoded octet documentation\n    url: https://docs.fideslayer.com/guides/%ff\n    about: Same destination with a lowercase percent escape.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "percent-encoded octet duplicate contact link URL: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://docs.fideslayer.com/guides/%FF"
  abort "percent-encoded octet duplicate contact link URL: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "percent-encoded octet duplicate contact link URL: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Encoded octet query documentation\n    url: https://docs.fideslayer.com/guides?path=%FF\n    about: First link.\n  - name: Lowercase encoded octet query documentation\n    url: https://docs.fideslayer.com/guides?path=%ff\n    about: Same destination with a lowercase percent escape.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "percent-encoded octet duplicate contact link query: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://docs.fideslayer.com/guides?path=%FF"
  abort "percent-encoded octet duplicate contact link query: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "percent-encoded octet duplicate contact link query: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  File.write(
    config_path,
    "blank_issues_enabled: false\ncontact_links:\n  - name: Root dot-segment documentation\n    url: https://docs.fideslayer.com/%2e%2e/a\n    about: First link.\n  - name: Root documentation\n    url: https://docs.fideslayer.com/a\n    about: Same destination after removing a root-level encoded dot segment.\n"
  )

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "root dot-segment duplicate contact link URL: validator crashed instead of reporting an error\n#{output}" if output.include?("(URI::InvalidComponentError)")
  abort "root dot-segment duplicate contact link URL: validator accepted redundant routing" if status.success?
  expected_error = "contact_links contains duplicate URLs: https://docs.fideslayer.com/a"
  abort "root dot-segment duplicate contact link URL: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "root dot-segment duplicate contact link URL: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  FileUtils.rm(File.join(directory, CONFIG_PATH))

  output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  abort "missing configuration: validator accepted incomplete issue templates" if status.success?
  expected_error = "config.yml: missing required issue template configuration"
  abort "missing configuration: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "missing configuration: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  config_path = File.join(directory, CONFIG_PATH)
  FileUtils.rm(config_path)
  File.mkfifo(config_path)

  output, status = Timeout.timeout(5) do
    Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  end
  abort "non-regular configuration: validator accepted a FIFO" if status.success?
  expected_error = "config.yml: must be a regular file"
  abort "non-regular configuration: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "non-regular configuration: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  fifo_path = File.join(directory, ".github", "ISSUE_TEMPLATE", "untrusted.yml")
  File.mkfifo(fifo_path)

  output, status = Timeout.timeout(5) do
    Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
  end
  abort "non-regular issue form: validator accepted a FIFO" if status.success?
  expected_error = "untrusted.yml: must be a regular file"
  abort "non-regular issue form: missing expected error\n#{output}" unless output.include?(expected_error)
end

puts "non-regular issue form: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
  form_path = File.join(directory, FORM_PATH)
  File.chmod(0o000, form_path)

  begin
    output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
    abort "unreadable issue form: validator accepted an unreadable form" if status.success?
    abort "unreadable issue form: leaked a Ruby backtrace\n#{output}" if output.include?(".rb:")
    expected_error = "bug_report.yml: permission denied"
    abort "unreadable issue form: missing expected error\n#{output}" unless output.include?(expected_error)
  ensure
    File.chmod(0o644, form_path)
  end
end

puts "unreadable issue form: rejected"

Dir.mktmpdir("validate-issue-forms") do |directory|
  FileUtils.mkdir_p(File.join(directory, "scripts"))
  validator_path = File.join(directory, "scripts", "validate_issue_forms.rb")
  FileUtils.cp(VALIDATOR_PATH, validator_path)

  output, status = Open3.capture2e("ruby", validator_path, chdir: directory)
  abort "missing issue template directory: validator accepted a missing directory" if status.success?
  expected_error = ".github/ISSUE_TEMPLATE: missing issue template directory"
  abort "missing issue template directory: missing expected error\n#{output}" unless output.include?(expected_error)
  abort "missing issue template directory: validator raised an exception\n#{output}" if output.include?("Errno::ENOENT")
end

puts "missing issue template directory: rejected"
