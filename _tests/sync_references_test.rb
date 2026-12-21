require "fileutils"
require "minitest/autorun"
require "tmpdir"
require_relative "../_scripts/sync_references"

class ReferenceSynchronizerTest < Minitest::Test
  def setup
    @root = Dir.mktmpdir("sync-references-")
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def write(path, content)
    absolute = File.join(@root, path)
    FileUtils.mkdir_p(File.dirname(absolute))
    File.binwrite(absolute, content)
  end

  def read(path)
    File.binread(File.join(@root, path))
  end

  def sync(dry_run: false)
    capture_io { ReferenceSynchronizer.new(@root).sync(dry_run: dry_run) }
  end

  def test_adds_missing_backlinks_preserving_format_and_is_idempotent
    write("_posts/a.md", "---\nreference-id: B-20200101-00\nreferences:\n  - G-20200101-00\n  - P-20200101-00\n---\nBody\n")
    write("_portfolio/a.md", "---\r\nreference-id: P-20200101-00\r\nreferences: [G-20200101-00] # keep\r\n---\r\nProject\r\n")
    write("wiki/note.md", "---\nreference-id: G-20200101-00\nreferences:\n    - P-20200101-00 # keep\n# next field\nlayout: wiki\n---\nNote\n")

    sync
    assert_equal "---\nreference-id: B-20200101-00\nreferences:\n  - G-20200101-00\n  - P-20200101-00\n---\nBody\n", read("_posts/a.md")
    assert_equal "---\r\nreference-id: P-20200101-00\r\nreferences: [G-20200101-00, B-20200101-00] # keep\r\n---\r\nProject\r\n", read("_portfolio/a.md")
    assert_equal "---\nreference-id: G-20200101-00\nreferences:\n    - P-20200101-00 # keep\n    - B-20200101-00\n# next field\nlayout: wiki\n---\nNote\n", read("wiki/note.md")
    before = read("wiki/note.md")
    output, = sync
    assert_equal before, read("wiki/note.md")
    assert_includes output, "Updated 0 files."
  end

  def test_adds_new_empty_and_null_reference_fields
    write("_posts/a.md", "---\nreference-id: B-20200101-00\nreferences: [G-20200101-00, G-20200101-01, G-20200101-02, G-20200101-03]\n---\n")
    write("wiki/a.md", "---\nreference-id: G-20200101-00\n---\n")
    write("wiki/b.md", "---\nreference-id: G-20200101-01\nreferences: [] # empty\n---\n")
    write("wiki/c.md", "---\nreference-id: G-20200101-02\nreferences: # empty\n---\n")
    write("wiki/d.md", "---\nreference-id: G-20200101-03\nreferences: null # empty\n---\n")

    sync
    assert_includes read("wiki/a.md"), "references:\n  - B-20200101-00\n"
    assert_includes read("wiki/b.md"), "references: [B-20200101-00] # empty"
    assert_includes read("wiki/c.md"), "references: [B-20200101-00] # empty"
    assert_includes read("wiki/d.md"), "references: [B-20200101-00] # empty"
  end

  def test_recognizes_book_ids_and_adds_backlinks
    write("_posts/a.md", "---\nreference-id: B-20200101-00\nreferences:\n  - D-20200101-00\n---\n")
    write("wiki/book.md", "---\nlayout: book\nreference-id: D-20200101-00\n---\n")

    sync

    assert_includes read("wiki/book.md"), "references:\n  - B-20200101-00\n"
  end

  def test_dry_run_does_not_write
    write("_posts/a.md", "---\nreference-id: B-20200101-00\nreferences: [G-20200101-00]\n---\n")
    note = "---\nreference-id: G-20200101-00\n---\n"
    write("wiki/a.md", note)

    output, = sync(dry_run: true)
    assert_equal note, read("wiki/a.md")
    assert_includes output, "Would update wiki/a.md"
  end

  def test_flow_list_with_trailing_comma
    write("_posts/a.md", "---\nreference-id: B-20200101-00\nreferences: [G-20200101-00]\n---\n")
    write("wiki/a.md", "---\nreference-id: G-20200101-00\nreferences: [G-20200101-01,]\n---\n")
    write("wiki/b.md", "---\nreference-id: G-20200101-01\nreferences: [G-20200101-00]\n---\n")

    sync
    assert_includes read("wiki/a.md"), "references: [G-20200101-01, B-20200101-00]"
  end

  def test_does_not_change_other_yaml_through_an_anchor
    write("_posts/a.md", "---\nreference-id: B-20200101-00\nreferences: [G-20200101-00]\n---\n")
    note = "---\nreference-id: G-20200101-00\nreferences: &links [G-20200101-01]\nother: *links\n---\n"
    write("wiki/a.md", note)
    write("wiki/b.md", "---\nreference-id: G-20200101-01\nreferences: [G-20200101-00]\n---\n")

    error = assert_raises(RuntimeError) { sync }
    assert_includes error.message, "would change other YAML data"
    assert_equal note, read("wiki/a.md")
  end

  def test_invalid_references_abort_before_any_write
    write("_posts/a.md", "---\nreference-id: B-20200101-00\nreferences: [G-20200101-00, G-20200101-99]\n---\n")
    note = "---\nreference-id: G-20200101-00\n---\n"
    write("wiki/a.md", note)

    error = assert_raises(RuntimeError) { sync }
    assert_includes error.message, "unknown reference"
    assert_equal note, read("wiki/a.md")
  end

  def test_unsupported_format_aborts_before_any_write
    write("_posts/a.md", "---\nreference-id: B-20200101-00\nreferences: [G-20200101-00, G-20200101-01]\n---\n")
    note = "---\nreference-id: G-20200101-00\n---\n"
    write("wiki/a.md", note)
    write("wiki/b.md", "---\nreference-id: G-20200101-01\nreferences: [\n  B-20200101-01\n]\n---\n")
    write("_posts/b.md", "---\nreference-id: B-20200101-01\nreferences: [G-20200101-01]\n---\n")
    write("_posts/c.md", "---\nreference-id: B-20200101-02\nreferences: [G-20200101-01]\n---\n")

    error = assert_raises(RuntimeError) { sync }
    assert_includes error.message, "multiline flow references"
    assert_equal note, read("wiki/a.md")
  end
end
