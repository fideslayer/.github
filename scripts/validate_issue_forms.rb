#!/usr/bin/env ruby
# frozen_string_literal: true

require "yaml"

FORM_FILES = Dir[".github/ISSUE_TEMPLATE/*.{yml,yaml}"].reject do |path|
  File.basename(path) == "config.yml"
end.sort.freeze

abort "No issue forms found." if FORM_FILES.empty?

FORM_FILES.each do |path|
  form = YAML.safe_load(File.read(path), permitted_classes: [], aliases: false)
  errors = []

  abort "#{path}: must contain a YAML mapping" unless form.is_a?(Hash)

  %w[name description title body].each do |field|
    errors << "missing #{field.inspect}" if form[field].nil? || form[field].to_s.empty?
  end
  errors << "body must be an array" unless form["body"].is_a?(Array)
  errors << "labels must be an array" if form.key?("labels") && !form["labels"].is_a?(Array)

  ids = form.fetch("body", []).each_with_object([]) do |item, collected_ids|
    unless item.is_a?(Hash)
      errors << "body entries must be mappings"
      next
    end

    type = item["type"]
    next if type == "markdown"

    id = item["id"]
    errors << "#{type || 'body'} entry is missing an id" if id.to_s.empty?
    errors << "#{id.inspect} is missing an attribute label" if item.dig("attributes", "label").to_s.empty?
    collected_ids << id unless id.to_s.empty?
  end

  id_counts = ids.each_with_object(Hash.new(0)) { |id, counts| counts[id] += 1 }
  duplicate_ids = id_counts.select { |_, count| count > 1 }.keys
  errors << "contains duplicate ids: #{duplicate_ids.join(', ')}" unless duplicate_ids.empty?
  abort "#{path}: #{errors.join('; ')}" unless errors.empty?

  puts "#{path}: valid"
end
