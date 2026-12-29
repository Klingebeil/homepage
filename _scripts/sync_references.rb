require "date"
require "optparse"
require "psych"

class ReferenceSynchronizer
  ID_PATTERN = /\A([BPGDM])-(\d{8})-(\d{2,})\z/
  FRONT_MATTER = /\A---[ \t]*\r?\n(.*?)^---[ \t]*(?:\r?\n|\z)/m

  def initialize(root)
    @root = File.expand_path(root)
  end

  def sync(dry_run: false)
    entries = content_paths.map { |path| read_entry(path) }
    by_id = {}
    entries.each do |entry|
      id = entry[:id]
      raise "#{entry[:path]}: duplicate reference-id #{id}" if by_id.key?(id)

      by_id[id] = entry
    end

    additions = Hash.new { |hash, key| hash[key] = [] }
    entries.each do |entry|
      entry[:references].each do |target_id|
        target = by_id[target_id]
        raise "#{entry[:path]}: unknown reference #{target_id.inspect}" unless target

        unless target[:references].include?(entry[:id]) || additions[target_id].include?(entry[:id])
          additions[target_id] << entry[:id]
        end
      end
    end

    changes = additions.filter_map do |id, ids|
      next if ids.empty?

      entry = by_id.fetch(id)
      [entry[:path], updated_text(entry, ids), ids]
    end

    changes.each do |path, text, ids|
      puts "#{dry_run ? 'Would update' : 'Updating'} #{path}: #{ids.join(', ')}"
      File.binwrite(File.join(@root, path), text) unless dry_run
    end
    puts "#{dry_run ? 'Would update' : 'Updated'} #{changes.size} files."
  end

  private

  def content_paths
    Dir.chdir(@root) do
      Dir.glob("{_posts/*,_portfolio/*,_memos/*,wiki/**/*.{md,markdown,html}}").select do |path|
        File.file?(path) && path.match?(/\.(md|markdown|html)\z/i) &&
          !(path.start_with?("wiki/") && File.basename(path).match?(/\Aindex[.-]/i))
      end.sort
    end
  end

  def read_entry(path)
    text = File.binread(File.join(@root, path)).force_encoding(Encoding::UTF_8)
    raise "#{path}: invalid UTF-8" unless text.valid_encoding?

    match = FRONT_MATTER.match(text)
    raise "#{path}: missing or invalid front matter" unless match

    front = match[1]
    document = Psych.parse(front)
    mapping = document&.root
    raise "#{path}: front matter must be a YAML mapping" unless mapping.is_a?(Psych::Nodes::Mapping)
    raise "#{path}: flow-style front matter is not supported" unless mapping.style == Psych::Nodes::Mapping::BLOCK

    keys = mapping.children.each_slice(2).to_a
    %w[reference-id references].each do |name|
      raise "#{path}: duplicate #{name} field" if keys.count { |key, _| key.value == name } > 1
    end
    data = Psych.safe_load(front, permitted_classes: [Date, Time], aliases: true)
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
    id_match = id.is_a?(String) && ID_PATTERN.match(id)
    unless id_match && id_match[1] == type && format("%02d", id_match[3].to_i) == id_match[3]
      raise "#{path}: missing or invalid #{type} reference-id #{id.inspect}"
    end
    Date.strptime(id_match[2], "%Y%m%d")

    references = data["references"]
    references = [] if references.nil?
    unless references.is_a?(Array) && references.all? { |value| value.is_a?(String) }
      raise "#{path}: references must be a YAML array of IDs"
    end
    field = keys.find { |key, _| key.value == "references" }
    {
      path: path, text: text, front: front, front_start: match.begin(1),
      id: id, references: references, field: field, data: data
    }
  rescue Psych::Exception, Date::Error => e
    raise "#{path}: #{e.message}"
  end

  def updated_text(entry, ids)
    front = entry[:front]
    newline = entry[:text].include?("\r\n") ? "\r\n" : "\n"
    field = entry[:field]
    if field.nil?
      raise "#{entry[:path]}: inherited references are not supported" unless entry[:references].empty?

      updated = front + "references:#{newline}" + ids.map { |id| "  - #{id}#{newline}" }.join
    else
      key, value = field
      lines = front.lines
      raise "#{entry[:path]}: references key must be at the top level" unless key.start_column.zero?

      case value
      when Psych::Nodes::Sequence
        if value.style == Psych::Nodes::Sequence::FLOW
          raise "#{entry[:path]}: multiline flow references are not supported" unless value.start_line == value.end_line

          line = lines.fetch(value.end_line)
          position = value.end_column - 1
          existing = line[value.start_column...position].rstrip
          separator = if entry[:references].empty?
                        ""
                      elsif existing.end_with?(",")
                        " "
                      else
                        ", "
                      end
          line.insert(position, separator + ids.join(", "))
        else
          unless value.children.all? { |child| child.is_a?(Psych::Nodes::Scalar) && child.start_line == child.end_line }
            raise "#{entry[:path]}: references must contain single-line scalar IDs"
          end
          last = value.children.last
          raise "#{entry[:path]}: unsupported empty block references" unless last

          indent = lines.fetch(last.start_line)[/\A[ ]*(?=-[ \t])/, 0]
          raise "#{entry[:path]}: unsupported references list formatting" unless indent

          insertion = ids.map { |id| "#{indent}- #{id}#{newline}" }.join
          lines.insert(last.end_line + 1, insertion)
        end
        updated = lines.join
      when Psych::Nodes::Scalar
        raise "#{entry[:path]}: unsupported references value" unless entry[:references].empty? && value.start_line == value.end_line

        line = lines.fetch(value.start_line)
        replacement = "[#{ids.join(', ')}]"
        replacement = " #{replacement}" if value.start_column.positive? && line[value.start_column - 1] == ":"
        line[value.start_column...value.end_column] = replacement
        updated = lines.join
      else
        raise "#{entry[:path]}: references aliases are not supported"
      end
    end
    data = Psych.safe_load(updated, permitted_classes: [Date, Time], aliases: true)
    unless data == entry[:data].merge("references" => entry[:references] + ids)
      raise "#{entry[:path]}: updating references would change other YAML data"
    end
    entry[:text][0...entry[:front_start]] + updated + entry[:text][entry[:front_start] + front.length..]
  rescue Psych::Exception => e
    raise "#{entry[:path]}: cannot update references: #{e.message}"
  end
end

if $PROGRAM_NAME == __FILE__
  dry_run = false
  OptionParser.new do |options|
    options.banner = "Usage: ruby _scripts/sync_references.rb [--dry-run]"
    options.on("--dry-run", "Show changes without writing files") { dry_run = true }
  end.parse!
  abort "Unexpected arguments: #{ARGV.join(' ')}" unless ARGV.empty?

  begin
    ReferenceSynchronizer.new(File.expand_path("..", __dir__)).sync(dry_run: dry_run)
  rescue RuntimeError, SystemCallError => e
    warn "ERROR: #{e.message}"
    exit 1
  end
end
