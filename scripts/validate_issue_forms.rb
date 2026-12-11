#!/usr/bin/env ruby
# frozen_string_literal: true

require "uri"
require "ipaddr"
require "yaml"

USAGE = "Usage: ruby scripts/validate_issue_forms.rb".freeze

if ARGV == ["--help"] || ARGV == ["-h"]
  puts USAGE
  exit
end

abort USAGE unless ARGV.empty?

repository_root = if File.directory?(File.join(Dir.pwd, ".github", "ISSUE_TEMPLATE"))
                    Dir.pwd
                  else
                    File.expand_path("..", __dir__)
                  end
GITHUB_DIRECTORY = File.join(repository_root, ".github").freeze
TEMPLATE_DIRECTORY = File.join(GITHUB_DIRECTORY, "ISSUE_TEMPLATE").freeze
CONFIG_PATH = File.join(TEMPLATE_DIRECTORY, "config.yml").freeze
FORM_FILES = Dir[File.join(TEMPLATE_DIRECTORY, "*.{yml,yaml}")].reject do |path|
  File.basename(path) == "config.yml"
end.sort.freeze
FORM_TYPES = %w[checkboxes dropdown input markdown textarea].freeze
FORM_KEYS = %w[name description title type labels projects assignees body].freeze
BODY_ENTRY_KEYS = %w[type id attributes validations].freeze
CHECKBOX_OPTION_KEYS = %w[label required].freeze
ATTRIBUTE_KEYS = {
  "checkboxes" => %w[label description options],
  "dropdown" => %w[label description options multiple default],
  "input" => %w[label description placeholder value],
  "markdown" => %w[value],
  "textarea" => %w[label description placeholder value render]
}.freeze
TEXT_ATTRIBUTE_KEYS = {
  "checkboxes" => %w[label description],
  "dropdown" => %w[label description],
  "input" => %w[label description placeholder value],
  "textarea" => %w[label description placeholder value render]
}.freeze
INVISIBLE_TEXT_CHARACTERS = "\u061C\u200B\u200C\u200D\u200E\u200F\u202A\u202B\u202C\u202D\u202E\u2060\u2066\u2067\u2068\u2069\uFEFF".freeze

def find_symlink_within(directory)
  Dir.children(directory).sort.each do |entry|
    path = File.join(directory, entry)
    return path if File.symlink?(path)
    next unless File.directory?(path)

    nested_symlink = find_symlink_within(path)
    return nested_symlink if nested_symlink
  end
  nil
rescue Errno::EACCES
  abort "#{directory}: permission denied"
end

abort "#{GITHUB_DIRECTORY}: symbolic links are not allowed" if File.symlink?(GITHUB_DIRECTORY)
abort "#{TEMPLATE_DIRECTORY}: symbolic links are not allowed" if File.symlink?(TEMPLATE_DIRECTORY)
abort "#{TEMPLATE_DIRECTORY}: missing issue template directory" unless File.directory?(TEMPLATE_DIRECTORY)
symlinked_template_path = find_symlink_within(TEMPLATE_DIRECTORY)
abort "#{symlinked_template_path}: symbolic links are not allowed" if symlinked_template_path

abort "No issue forms found." if FORM_FILES.empty?
abort "#{CONFIG_PATH}: missing required issue template configuration" unless File.exist?(CONFIG_PATH) || File.symlink?(CONFIG_PATH)
abort "#{CONFIG_PATH}: symbolic links are not allowed" if File.symlink?(CONFIG_PATH)
abort "#{CONFIG_PATH}: must be a regular file" unless File.file?(CONFIG_PATH)


def duplicate_mapping_keys(node)
  duplicates = []
  if node.is_a?(Psych::Nodes::Mapping)
    keys = node.children.each_slice(2).select { |key, _value| key.is_a?(Psych::Nodes::Scalar) }.map(&:first).map(&:value)
    duplicates.concat(keys.group_by(&:itself).map { |key, occurrences| key if occurrences.length > 1 }.compact)
  end

  node.children.each { |child| duplicates.concat(duplicate_mapping_keys(child)) } if node.respond_to?(:children) && node.children
  duplicates
end


def load_yaml(path)
  contents = File.read(path)
  documents = YAML.parse_stream(contents).children
  abort "#{path}: must contain exactly one YAML document" unless documents.one?

  duplicate_keys = duplicate_mapping_keys(documents.first.root)
  abort "#{path}: contains duplicate YAML mapping keys: #{duplicate_keys.join(', ')}" unless duplicate_keys.empty?

  YAML.safe_load(contents, permitted_classes: [], aliases: false)
rescue Psych::Exception => error
  abort "#{path}: invalid YAML: #{error.message}"
rescue Errno::EACCES
  abort "#{path}: permission denied"
end


def canonical_percent_encoding(component)
  component.gsub(/%([0-9A-Fa-f]{2})/) do |match|
    decoded_character = Regexp.last_match(1).to_i(16).chr
    decoded_character.match?(/[A-Za-z0-9._~-]/) ? decoded_character : match.upcase
  end
end


def canonical_contact_link_host(host)
  ip_address = IPAddr.new(host)
  ip_address.ipv6? ? "[#{ip_address}]" : host
rescue IPAddr::InvalidAddressError
  host
end


def remove_dot_segments(path)
  segments = []
  path.split("/", -1).each do |segment|
    case segment
    when "."
      next
    when ".."
      segments.pop unless segments.empty? || segments == [""]
    else
      segments << segment
    end
  end

  normalized_path = segments.join("/")
  normalized_path = "/" if normalized_path.empty? && path.start_with?("/")
  normalized_path += "/" if [".", ".."].include?(path.split("/", -1).last) && !normalized_path.end_with?("/")
  normalized_path
end


def canonical_contact_link_url(url)
  url.query = nil if url.query == ""
  url.fragment = nil if url.fragment == ""
  url.host = canonical_contact_link_host(url.host.delete_suffix("."))
  url.path = remove_dot_segments(canonical_percent_encoding(url.path))
  url.query = canonical_percent_encoding(url.query) if url.query
  url.fragment = canonical_percent_encoding(url.fragment) if url.fragment
  url.normalize.to_s
end


def valid_contact_link_host?(host)
  return false if host.delete(".").empty? || host.start_with?(".") || host.include?("..")
  return false if host.delete_suffix(".").length > 253

  begin
    ip_address = IPAddr.new(host)
    return true if ip_address.ipv4? || ip_address.ipv6?
  rescue IPAddr::InvalidAddressError
    return false if host.match?(/\A[0-9.]+\z/)
  end

  host.split(".").all? do |label|
    /\A[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?\z/.match?(label)
  end
end


def visible_string?(value)
  value.is_a?(String) && !value.delete(INVISIBLE_TEXT_CHARACTERS).match?(/\A[[:space:]]*\z/)
end


def normalized_visible_text(value)
  value.delete(INVISIBLE_TEXT_CHARACTERS).strip.downcase
end


config = load_yaml(CONFIG_PATH)
abort "#{CONFIG_PATH}: must contain a YAML mapping" unless config.is_a?(Hash)

config_errors = []
unknown_config_keys = config.keys - %w[blank_issues_enabled contact_links]
config_errors << "contains unknown keys: #{unknown_config_keys.join(', ')}" unless unknown_config_keys.empty?
config_errors << "blank_issues_enabled must be a boolean" unless [true, false].include?(config["blank_issues_enabled"])
contact_links = config["contact_links"]
config_errors << "contact_links must be an array" unless contact_links.is_a?(Array)
contact_link_names = []
contact_link_urls = []

if contact_links.is_a?(Array)
  contact_links.each_with_index do |link, index|
    unless link.is_a?(Hash)
      config_errors << "contact_links[#{index}] must be a mapping"
      next
    end

    unknown_link_keys = link.keys - %w[name url about]
    unless unknown_link_keys.empty?
      config_errors << "contact_links[#{index}] contains unknown keys: #{unknown_link_keys.join(', ')}"
    end
    %w[name about].each do |field|
      config_errors << "contact_links[#{index}].#{field} must be a non-empty string" unless visible_string?(link[field])
    end
    config_errors << "contact_links[#{index}].url must be a non-empty string" unless link["url"].is_a?(String) && !link["url"].strip.empty?

    contact_link_names << link["name"] if visible_string?(link["name"])

    next unless link["url"].is_a?(String) && !link["url"].strip.empty?

    begin
      url = URI.parse(link["url"])
      valid_percent_encoding = [url.path, url.query, url.fragment].compact.none? { |component| component.match?(/%(?![0-9A-Fa-f]{2})/) }
      valid_port = url.port.is_a?(Integer) && url.port.between?(1, 65_535)
      host = url.host.to_s
      valid_host = valid_contact_link_host?(host)
      raw_authority = link["url"].sub(/\A[^:]+:\/\//, "").split(/[\/?#]/, 2).first
      valid_https_url = url.is_a?(URI::HTTPS) && valid_host && url.userinfo.nil? && !raw_authority.include?("@") && valid_percent_encoding && valid_port
    rescue URI::InvalidURIError
      valid_https_url = false
    end
    config_errors << "contact_links[#{index}].url must be an absolute HTTPS URL" unless valid_https_url
    if valid_https_url
      contact_link_urls << canonical_contact_link_url(url)
    end
  end
end

contact_link_url_counts = contact_link_urls.each_with_object(Hash.new(0)) do |url, counts|
  counts[url] += 1
end
duplicate_contact_link_names = contact_link_names.group_by { |name| normalized_visible_text(name) }.values.map do |names|
  names.first if names.length > 1
end.compact
unless duplicate_contact_link_names.empty?
  config_errors << "contact_links contains duplicate names: #{duplicate_contact_link_names.join(', ')}"
end
duplicate_contact_link_urls = contact_link_url_counts.select { |_, count| count > 1 }.keys
unless duplicate_contact_link_urls.empty?
  config_errors << "contact_links contains duplicate URLs: #{duplicate_contact_link_urls.join(', ')}"
end

abort "#{CONFIG_PATH}: #{config_errors.join('; ')}" unless config_errors.empty?
puts "#{CONFIG_PATH}: valid"

form_names = []
FORM_FILES.each do |path|
  abort "#{path}: symbolic links are not allowed" if File.symlink?(path)
  abort "#{path}: must be a regular file" unless File.file?(path)

  form = load_yaml(path)
  errors = []

  abort "#{path}: must contain a YAML mapping" unless form.is_a?(Hash)

  unknown_form_keys = form.keys - FORM_KEYS
  errors << "contains unknown keys: #{unknown_form_keys.join(', ')}" unless unknown_form_keys.empty?
  %w[name description title].each do |field|
    errors << "missing #{field.inspect}" unless visible_string?(form[field])
  end
  if form.key?("type")
    errors << "type must be a non-empty string" unless visible_string?(form["type"])
  end
  if form["name"].is_a?(String) && !form["name"].strip.empty?
    errors << "name must be more than 3 characters" unless form["name"].strip.length > 3
    duplicate_name = form_names.find { |name| normalized_visible_text(name) == normalized_visible_text(form["name"]) }
    errors << "contains duplicate names: #{duplicate_name}" if duplicate_name
    form_names << form["name"]
  end
  errors << "body must be a non-empty array" unless form["body"].is_a?(Array) && form["body"].any?
  if form.key?("labels")
    labels = form["labels"]
    normalized_labels = labels.is_a?(String) ? labels.split(",", -1) : labels
    valid_labels = normalized_labels.is_a?(Array) && normalized_labels.any? && normalized_labels.all? { |label| visible_string?(label) }
    errors << "labels must be an array of non-empty strings or a non-empty comma-delimited string" unless valid_labels
    if valid_labels && normalized_labels.map { |label| normalized_visible_text(label) }.uniq.length != normalized_labels.length
      errors << "labels must contain distinct non-empty strings"
    end
  end
  if form.key?("projects")
    projects = form["projects"]
    project_references = projects.is_a?(String) ? projects.split(",", -1) : projects
    valid_projects = project_references.is_a?(Array) && project_references.any? && project_references.all? do |project|
      project.is_a?(String) && /\A[A-Za-z0-9-]+\/[1-9]\d*\z/.match?(project.strip)
    end
    errors << "projects must be a non-empty PROJECT-OWNER/PROJECT-NUMBER string or array" unless valid_projects
    if valid_projects && project_references.map { |project| project.strip.downcase }.uniq.length != project_references.length
      errors << "projects must contain distinct PROJECT-OWNER/PROJECT-NUMBER references"
    end
  end
  if form.key?("assignees")
    assignees = form["assignees"]
    valid_assignees = assignees.is_a?(String) && visible_string?(assignees) && assignees.split(",", -1).all? { |assignee| visible_string?(assignee) }
    valid_assignees ||= assignees.is_a?(Array) && assignees.any? && assignees.all? { |assignee| visible_string?(assignee) }
    errors << "assignees must be an array of non-empty strings or a non-empty comma-delimited string" unless valid_assignees
    normalized_assignees = assignees.is_a?(String) ? assignees.split(",", -1) : assignees
    if valid_assignees && normalized_assignees.map { |assignee| normalized_visible_text(assignee) }.uniq.length != normalized_assignees.length
      errors << "assignees must contain distinct non-empty strings"
    end
  end

  body_entries = form["body"].is_a?(Array) ? form["body"] : []
  ids = body_entries.each_with_object([]) do |item, collected_ids|
    unless item.is_a?(Hash)
      errors << "body entries must be mappings"
      next
    end

    unknown_entry_keys = item.keys - BODY_ENTRY_KEYS
    errors << "body entry contains unknown keys: #{unknown_entry_keys.join(', ')}" unless unknown_entry_keys.empty?

    type = item["type"]
    errors << "#{type.inspect} is not a supported issue form entry type" unless FORM_TYPES.include?(type)
    attributes = item["attributes"]
    errors << "#{type.inspect} entry attributes must be a mapping" unless attributes.is_a?(Hash)
    if FORM_TYPES.include?(type) && attributes.is_a?(Hash)
      unknown_attribute_keys = attributes.keys - ATTRIBUTE_KEYS.fetch(type)
      errors << "#{type} entry attributes contain unknown keys: #{unknown_attribute_keys.join(', ')}" unless unknown_attribute_keys.empty?
      TEXT_ATTRIBUTE_KEYS.fetch(type, []).each do |key|
        next unless attributes.key?(key)

        errors << "#{item['id'].inspect} #{type} #{key} must be a string" unless attributes[key].is_a?(String)
      end
      if type == "textarea" && attributes.key?("render") && !visible_string?(attributes["render"])
        errors << "#{item['id'].inspect} textarea render must be a non-empty string"
      end
    end
    if type == "markdown"
      value = attributes.is_a?(Hash) ? attributes["value"] : nil
      errors << "markdown entry value must be a non-empty string" unless visible_string?(value)
      errors << "markdown entries must not define ids" if item.key?("id")
      errors << "markdown entries must not define validations" if item.key?("validations")
      next
    end

    id = item["id"]
    errors << "#{type || 'body'} entry id must be a non-empty string" unless id.is_a?(String) && !id.strip.empty?
    if id.is_a?(String) && !id.strip.empty? && !/\A[A-Za-z0-9_-]+\z/.match?(id)
      errors << "#{id.inspect} entry id must contain only alphanumeric characters, hyphens, or underscores"
    end
    label = attributes.is_a?(Hash) ? attributes["label"] : nil
    errors << "#{id.inspect} is missing an attribute label" unless visible_string?(label)

    if type == "dropdown"
      attributes = item["attributes"]
      options = attributes.is_a?(Hash) ? attributes["options"] : nil
      valid_options = options.is_a?(Array) && options.any? &&
        options.all? { |option| visible_string?(option) } &&
        options.map { |option| normalized_visible_text(option) }.uniq.length == options.length
      errors << "#{id.inspect} dropdown options must be a non-empty array of distinct non-empty strings" unless valid_options

      if attributes.is_a?(Hash) && attributes.key?("default")
        default = attributes["default"]
        valid_default = default.is_a?(Integer) && default >= 0 && options.is_a?(Array) && default < options.length
        errors << "#{id.inspect} dropdown default must be an index of an option" unless valid_default
      end
      if attributes.is_a?(Hash) && attributes.key?("multiple") && ![true, false].include?(attributes["multiple"])
        errors << "#{id.inspect} dropdown multiple must be a boolean"
      end
    end

    if type == "checkboxes"
      options = attributes.is_a?(Hash) ? attributes["options"] : nil
      option_labels = options.select { |option| option.is_a?(Hash) }.map { |option| option["label"] } if options.is_a?(Array)
      valid_options = options.is_a?(Array) && options.any? &&
        options.all? { |option| option.is_a?(Hash) && visible_string?(option["label"]) } &&
        option_labels.map { |label| normalized_visible_text(label) }.uniq.length == option_labels.length
      errors << "#{id.inspect} checkbox options must be a non-empty array of mappings with distinct non-empty labels" unless valid_options
      if options.is_a?(Array)
        options.each do |option|
          next unless option.is_a?(Hash)

          unknown_option_keys = option.keys - CHECKBOX_OPTION_KEYS
          errors << "#{id.inspect} checkbox option contains unknown keys: #{unknown_option_keys.join(', ')}" unless unknown_option_keys.empty?
        end
      end
      if options.is_a?(Array) && options.any? { |option| option.is_a?(Hash) && option.key?("required") && ![true, false].include?(option["required"]) }
        errors << "#{id.inspect} checkbox option required must be a boolean"
      end
    end

    if item.key?("validations")
      validations = item["validations"]
      errors << "#{id.inspect} validations must be a mapping" unless validations.is_a?(Hash)
      if validations.is_a?(Hash)
        allowed_validation_keys = ["required"]
        unknown_validation_keys = validations.keys - allowed_validation_keys
        errors << "#{id.inspect} validations contains unknown keys: #{unknown_validation_keys.join(', ')}" unless unknown_validation_keys.empty?
        if validations.key?("required") && ![true, false].include?(validations["required"])
          errors << "#{id.inspect} validations.required must be a boolean"
        end
      end
    end

    collected_ids << id if id.is_a?(String) && !id.strip.empty?
  end

  id_counts = ids.each_with_object(Hash.new(0)) { |id, counts| counts[id] += 1 }
  duplicate_ids = id_counts.select { |_, count| count > 1 }.keys
  errors << "contains duplicate ids: #{duplicate_ids.join(', ')}" unless duplicate_ids.empty?
  abort "#{path}: #{errors.join('; ')}" unless errors.empty?

  puts "#{path}: valid"
end
