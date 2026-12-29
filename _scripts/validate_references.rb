require "date"
require "jekyll"
require "set"
require "yaml"

class ReferenceValidator
  ID_PATTERN = /\A([BPGDM])-(\d{8})-(\d{2,})\z/
  INCLUDE_PATTERN = /\{%-?\s*include\s+reference-(link|list)\.html\s+(.*?)\s*-?%\}/m

  attr_reader :errors, :warnings

  def initialize(root)
    @root = File.expand_path(root)
    @errors = []
    @warnings = []
  end

  def validate
    entries = content_paths.filter_map { |path| read_entry(path) }
    other_sources = (source_paths - content_paths).filter_map { |path| read_entry(path) }
    by_id = {}
    entries.each do |entry|
      id = entry[:data]["reference-id"]
      validate_id(entry, id)
      next unless id.is_a?(String)
      if by_id.key?(id)
        errors << "#{entry[:path]}: duplicate ID #{id} (also #{by_id[id][:path]})"
      else
        by_id[id] = entry
      end
    end

    config = Jekyll.configuration(
      "source" => @root,
      "destination" => File.join(@root, "_site"),
      "config" => File.join(@root, "_config.yml"),
      "quiet" => true
    )
    site = Jekyll::Site.new(config)
    site.reset
    site.read
    visible_items = (site.posts.docs + site.collections.fetch("portfolio").docs +
      site.collections.fetch("memos").docs + site.pages)
      .select { |item| item.data["published"] != false }
    visible = visible_items.filter_map { |item| item.data["reference-id"] }.to_set
    visible_paths = visible_items.map(&:relative_path).to_set

    (entries + other_sources).each do |entry|
      references_in(entry).uniq.each do |id|
        unless id.is_a?(String) && by_id.key?(id)
          errors << "#{entry[:path]}: unknown reference #{id.inspect}"
          next
        end
        if visible_paths.include?(entry[:path]) && !visible.include?(id)
          warnings << "#{entry[:path]}: reference #{id} targets unpublished or non-output content"
        end
      end
    end
    self
  end

  private

  def content_paths
    Dir.chdir(@root) do
      Dir.glob("{_posts/*,_portfolio/*,_memos/*,wiki/**/*.{md,markdown,html}}")
        .select do |path|
          File.file?(path) && path.match?(/\.(md|markdown|html)\z/i) &&
            !(path.start_with?("wiki/") && File.basename(path).match?(/\Aindex[.-]/i))
        end.sort
    end
  end

  def source_paths
    Dir.chdir(@root) do
      Dir.glob("{*.html,*.md,series/**/*.{html,md,markdown},wiki/**/*.{html,md,markdown}}")
        .select { |path| File.file?(path) }.sort
    end
  end

  def read_entry(path)
    text = File.read(File.join(@root, path))
    front = text[/\A---[ \t]*\r?\n(.*?)^---[ \t]*\r?$/m, 1]
    unless front
      errors << "#{path}: missing or invalid front matter"
      return
    end
    data = YAML.safe_load(front, permitted_classes: [Date, Time], aliases: true)
    unless data.is_a?(Hash)
      errors << "#{path}: front matter must be a mapping"
      return
    end
    id = data["reference-id"]
    type = if id.is_a?(String) && id.start_with?("M-")
             "M"
           elsif path.start_with?("_posts/")
             "B"
           elsif path.start_with?("_portfolio/")
             "P"
           elsif path.start_with?("_memos/")
             "M"
           elsif data["layout"] == "book"
             "D"
           elsif data["layout"] == "memo"
             "M"
           else
             "G"
           end
    { path: path, text: text, data: data, type: type }
  rescue Psych::Exception => e
    errors << "#{path}: invalid YAML: #{e.message}"
    nil
  end

  def validate_id(entry, id)
    match = id.is_a?(String) && ID_PATTERN.match(id)
    unless match && match[1] == entry[:type] && format("%02d", match[3].to_i) == match[3]
      errors << "#{entry[:path]}: missing or invalid #{entry[:type]} reference-id #{id.inspect}"
      return
    end
    Date.strptime(match[2], "%Y%m%d")
  rescue Date::Error
    errors << "#{entry[:path]}: invalid date in reference-id #{id.inspect}"
  end

  def references_in(entry)
    values = array_field(entry, "references")
    if entry[:data].key?("linked-notes")
      errors << "#{entry[:path]}: legacy linked-notes must be migrated to references"
    end
    entry[:text].scan(INCLUDE_PATTERN) do |kind, arguments|
      if kind == "link"
        match = arguments.match(/(?:\A|\s)id\s*=\s*(["'])(.*?)\1/)
        if match
          values << match[2]
        else
          errors << "#{entry[:path]}: reference-link requires a literal quoted id"
        end
      else
        match = arguments.match(/(?:\A|\s)ids\s*=\s*page\.([A-Za-z_][\w-]*)/)
        if match
          values.concat(array_field(entry, match[1]))
        else
          errors << "#{entry[:path]}: reference-list requires ids=page.FIELD"
        end
      end
    end
    values
  end

  def array_field(entry, field)
    value = entry[:data][field]
    return [] if value.nil?
    unless value.is_a?(Array)
      errors << "#{entry[:path]}: #{field} must be a YAML array"
      return []
    end
    value.dup
  end
end

if $PROGRAM_NAME == __FILE__
  validator = ReferenceValidator.new(File.expand_path("..", __dir__)).validate
  validator.warnings.each { |warning| warn "WARNING: #{warning}" }
  validator.errors.each { |error| warn "ERROR: #{error}" }
  abort "Reference validation failed (#{validator.errors.size} errors)" unless validator.errors.empty?
  puts "Reference validation passed (#{validator.warnings.size} warnings)"
end
