require "fileutils"
require "tmpdir"
require_relative "../_scripts/validate_references"

class ReferenceSystemTest
  def setup
    @root = Dir.mktmpdir("reference-test-")
    write("_config.yml", "baseurl: /preview\ncollections:\n  portfolio:\n    output: true\n  memos:\n    output: true\n")
    FileUtils.mkdir_p(File.join(@root, "_includes"))
    %w[reference-link.html reference-list.html reference-prefix.html].each do |name|
      FileUtils.cp(File.expand_path("../_includes/#{name}", __dir__), File.join(@root, "_includes", name))
    end
    write("_layouts/test.html", <<~LIQUID)
      {{ content }}
      {% include reference-list.html ids=page.references heading="Linked references" %}
    LIQUID
    write("_posts/2020-01-01-example.md", <<~POST)
      ---
      layout: test
      title: Example
      date: 2020-01-01
      reference-id: B-20200101-00
      references:
        - G-20200101-00
        - P-20200101-00
        - G-20200101-01
        - B-29990101-00
        - B-20200102-00
      block_refs:
        - P-20200101-00
        - G-20200101-00
      ---
      See {% include reference-link.html id="P-20200101-00" label="custom label" %}.[^note]

      {% include reference-list.html ids=page.block_refs %}

      [^note]: {% include reference-link.html id="G-20200101-00" %}
    POST
    write("_posts/2020-01-02-external.md", <<~POST)
      ---
      layout: test
      title: External Article
      date: 2020-01-02
      reference-id: B-20200102-00
      external-link: https://example.org/article
      ---
    POST
    write("_posts/2999-01-01-future.md", <<~POST)
      ---
      layout: test
      title: Future Secret
      date: 2999-01-01
      reference-id: B-29990101-00
      ---
    POST
    write("_portfolio/project.md", <<~PROJECT)
      ---
      layout: test
      title: Project Title
      date: 2020-01-01
      reference-id: P-20200101-00
      ---
    PROJECT
    write("wiki/note.md", <<~NOTE)
      ---
      layout: test
      title: Garden Note
      first-commit: 2020-01-01
      reference-id: G-20200101-00
      ---
    NOTE
    write("wiki/draft.md", <<~NOTE)
      ---
      layout: test
      title: Hidden Secret
      published: false
      first-commit: 2020-01-01
      reference-id: G-20200101-01
      ---
    NOTE
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def test_rendered_links_lists_and_publication
    validator = ReferenceValidator.new(@root).validate
    assert_empty validator.errors
    assert_equal 2, validator.warnings.size
    site = Jekyll::Site.new(Jekyll.configuration(
      "source" => @root,
      "destination" => File.join(@root, "_site"),
      "config" => File.join(@root, "_config.yml"),
      "quiet" => true
    ))
    site.process
    output = File.read(File.join(@root, "_site/2020/01/01/example.html"))
    assert_includes output, '<p>See <a href="/preview/portfolio/project.html">custom label</a>.'
    assert_includes output, '<a href="https://example.org/article">External Article</a>'
    assert_includes output, '<div class="footnotes"'
    refute_includes output, "Hidden Secret"
    refute_includes output, "Future Secret"
    lists = output.scan(%r{<section class="reference-list".*?</section>}m)
    assert_equal 2, lists.size
    assert_includes lists[0], '<sup class="color-purple uppercase">Project</sup>'
    assert_includes lists[0], '<sup class="color-green uppercase">Note</sup>'
    assert_operator lists[0].index("Project Title"), :<, lists[0].index("Garden Note")
    assert_operator lists[1].index("Garden Note"), :<, lists[1].index("Project Title")
    assert_operator lists[1].index("Project Title"), :<, lists[1].index("External Article")
  end

  def test_reports_duplicate_invalid_and_missing_ids
    write("wiki/duplicate.md", "---\ntitle: Duplicate\nreference-id: G-20200101-00\n---\n")
    write("wiki/invalid.md", "---\ntitle: Invalid\nreference-id: G-20200230-00\nreferences:\n  - P-20200101-99\n---\n")
    validator = ReferenceValidator.new(@root).validate
    assert validator.errors.any? { |error| error.include?("duplicate ID G-20200101-00") }
    assert validator.errors.any? { |error| error.include?("invalid date in reference-id") }
    assert validator.errors.any? { |error| error.include?("unknown reference \"P-20200101-99\"") }
  end

  def test_accepts_book_ids_as_reference_targets
    write("wiki/book.md", "---\nlayout: book\nreference-id: D-20200101-00\n---\n")
    write("wiki/source.md", "---\nlayout: wikicrumb\nreference-id: G-20200101-02\nreferences:\n  - D-20200101-00\n---\n")

    validator = ReferenceValidator.new(@root).validate

    assert_empty validator.errors
  end

  def test_validates_include_arguments_and_named_lists
    write("wiki/invalid.md", <<~NOTE)
      ---
      title: Invalid
      reference-id: G-20200102-00
      picks:
        - G-20200101-99
      ---
      {% include reference-list.html ids=page.picks %}
      {% include reference-link.html id=page.dynamic %}
    NOTE
    validator = ReferenceValidator.new(@root).validate
    assert validator.errors.any? { |error| error.include?("unknown reference \"G-20200101-99\"") }
    assert validator.errors.any? { |error| error.include?("requires a literal quoted id") }
  end

  def test_checks_reference_includes_on_other_site_pages
    write("index.html", <<~PAGE)
      ---
      title: Home
      ---
      {% include reference-link.html id="G-20200101-99" %}
    PAGE
    validator = ReferenceValidator.new(@root).validate
    assert validator.errors.any? { |error| error.include?("index.html: unknown reference \"G-20200101-99\"") }
  end

  def test_unpublished_targets_remain_hidden_in_preview
    site = Jekyll::Site.new(Jekyll.configuration(
      "source" => @root,
      "destination" => File.join(@root, "_site"),
      "config" => File.join(@root, "_config.yml"),
      "unpublished" => true,
      "quiet" => true
    ))
    site.process
    output = File.read(File.join(@root, "_site/2020/01/01/example.html"))
    refute_includes output, "Hidden Secret"
    refute_includes output, "/wiki/draft.html"
  end

  def test_real_content_layouts_render_yaml_lists
    %w[post portfolio special-project wikicrumb book].each do |name|
      FileUtils.cp(File.expand_path("../_layouts/#{name}.html", __dir__), File.join(@root, "_layouts", "#{name}.html"))
    end
    %w[default_head post_head portfolio_head wiki_head header header_wiki wikibreadcrumb footer sidenotes].each do |name|
      write("_includes/#{name}.html", "")
    end
    sources = {
      "_posts/2020-01-01-example.md" => ["post", "B-20200101-00", "2020/01/01/example.html"],
      "_portfolio/project.md" => ["portfolio", "P-20200101-00", "portfolio/project.html"],
      "_portfolio/special.html" => ["special-project", "P-20200101-01", "portfolio/special.html"],
      "wiki/note.md" => ["wikicrumb", "G-20200101-00", "wiki/note.html"],
      "wiki/book.md" => ["book", "D-20200101-02", "wiki/book.html"]
    }
    sources.each do |path, (layout, id, _)|
      write(path, "---\nlayout: #{layout}\ntitle: #{id == 'P-20200101-00' ? 'Project Title' : 'Source'}\nreference-id: #{id}\nreferences:\n  - P-20200101-00\n---\nContent\n")
    end
    validator = ReferenceValidator.new(@root).validate
    assert_empty validator.errors

    site = Jekyll::Site.new(Jekyll.configuration(
      "source" => @root,
      "destination" => File.join(@root, "_site"),
      "config" => File.join(@root, "_config.yml"),
      "quiet" => true
    ))
    site.process
    sources.each_value do |(layout, _, output_path)|
      next unless %w[post portfolio].include?(layout)

      output = File.read(File.join(@root, "_site", output_path))
      assert_includes output, '<a href="/preview/portfolio/project.html">Project Title</a>'
    end
  end

  private

  def assert(value)
    raise "Assertion failed" unless value
  end

  def assert_empty(value)
    assert(value.empty?)
  end

  def assert_equal(expected, actual)
    raise "Expected #{expected.inspect}, got #{actual.inspect}" unless expected == actual
  end

  def assert_includes(value, expected)
    raise "Expected #{value.inspect} to include #{expected.inspect}" unless value.include?(expected)
  end

  def refute_includes(value, unexpected)
    raise "Expected output not to include #{unexpected.inspect}" if value.include?(unexpected)
  end

  def assert_operator(left, operator, right)
    raise "Expected #{left.inspect} #{operator} #{right.inspect}" unless left.public_send(operator, right)
  end

  def write(path, content)
    absolute = File.join(@root, path)
    FileUtils.mkdir_p(File.dirname(absolute))
    File.write(absolute, content)
  end
end

tests = ReferenceSystemTest.public_instance_methods(false).grep(/^test_/).sort
tests.each do |name|
  test = ReferenceSystemTest.new
  begin
    test.setup
    test.public_send(name)
    puts "PASS #{name}"
  ensure
    test.teardown
  end
end
