#!/usr/bin/env ruby
# frozen_string_literal: true

require "fileutils"
require "open3"
require "tmpdir"

REPOSITORY_ROOT = File.expand_path("..", __dir__).freeze
VALIDATOR_PATH = File.join(REPOSITORY_ROOT, "scripts", "validate_issue_forms.rb").freeze
FORM_PATH = File.join(".github", "ISSUE_TEMPLATE", "bug_report.yml").freeze

CASES = {
  "whitespace form name" => ["name: Bug report", "name: '   '"],
  "whitespace form description" => ["description: Report a reproducible problem", "description: '   '"],
  "whitespace form title" => ['title: "[Bug]: "', "title: '   '"],
}.freeze

CASES.each do |name, (original, replacement)|
  Dir.mktmpdir("validate-issue-forms") do |directory|
    FileUtils.cp_r(File.join(REPOSITORY_ROOT, ".github"), directory)
    form_path = File.join(directory, FORM_PATH)
    File.write(form_path, File.read(form_path).sub(original, replacement))

    output, status = Open3.capture2e("ruby", VALIDATOR_PATH, chdir: directory)
    abort "#{name}: validator accepted whitespace-only required field" if status.success?
    abort "#{name}: missing expected error\n#{output}" unless output.include?("missing")
  end

  puts "#{name}: rejected"
end
