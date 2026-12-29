# Internal references

Each blog post, portfolio item, garden note, document or book entry, and memo has a permanent `reference-id` in its front matter. Garden index pages do not need IDs.

## Assigning an ID

Use `B-YYYYMMDD-NN` for a blog post, `P-YYYYMMDD-NN` for a portfolio item, `G-YYYYMMDD-NN` for a garden note, `D-YYYYMMDD-NN` for a document or book entry (`layout: book`), and `M-YYYYMMDD-NN` for a memo (`layout: memo`, or a memo stored alongside garden notes). Memos may live in the `_memos` collection or in `wiki/`. The date is the original publication date for posts and projects and the `first-commit` date for garden notes, books, and memos. The final number starts at `00` for each type and date, then increases (`01`, `02`, …, `99`, `100`). Check existing IDs before assigning the next unused number.

Keep the ID unchanged when renaming, moving, updating, or correcting the date of content. Never reuse an ID. For example:

```yaml
reference-id: B-20261026-00
references:
  - M-20220525-00
  - P-20240201-00
  - D-20210101-00
  - M-20261026-00
```

The `references` array automatically displays a list on blog posts, portfolio projects, garden notes, bookshelf entries, and memos. Links appear in the order specified. External blog entries link to their `external-link`. Empty lists do not display a heading.

To add missing reciprocal links to these arrays, preview and then run:

```sh
ruby _scripts/sync_references.rb --dry-run
ruby _scripts/sync_references.rb
```

The script preserves existing links and their order, and appends missing backlinks. It processes posts, portfolio items, and garden notes, including unpublished items. It does not turn inline links or separately named lists into backlinks, or remove links when another link is deleted. Run it again after changing references. Unknown IDs and unsupported YAML formats stop the script before any files are written.

## Placing references in content

Use a literal ID for an inline link; the target's title is the default label:

```liquid
See {% include reference-link.html id="M-20220525-00" %}.
See {% include reference-link.html id="P-20240201-00" label="the project" %}.
```

To display only the colored reference type label, use:

```liquid
{% include reference-prefix.html id="P-20240201-00" %}
```

The label can also be placed next to a separate link:

```liquid
{% include reference-prefix.html id="P-20240201-00" %}
{% include reference-link.html id="P-20240201-00" %}
```

To place a list exactly where you want it, give it a separate front-matter array:

```yaml
reading_list:
  - M-20220525-00
  - P-20240201-00
```

Then insert:

```liquid
{% include reference-list.html ids=page.reading_list heading="Further reading" %}
```

The heading is optional. For validation, use a literal quoted ID for `reference-link.html` and a `page.FIELD` array for `reference-list.html`. Inline links can also be used in normal Markdown footnotes. The existing footnote/sidenote system is otherwise unchanged.

## Publication and validation

References to unpublished or otherwise non-output content are omitted from lists and inline links; no title or URL is rendered. The validator warns if a published page references such an item. Unknown IDs, duplicates, malformed IDs, and invalid reference fields fail validation. Run:

```sh
bundle exec ruby _scripts/validate_references.rb
bundle exec ruby _tests/reference_system_test.rb
ruby _tests/sync_references_test.rb
bundle exec jekyll build
```

The same reference checks run before deployment. Reference includes do not expose `published: false` items even when using Jekyll's unpublished preview mode. Ordinary Markdown links are not checked or converted by this system.

## Historical dates requiring review

These four garden IDs use the earliest traceable Git add date because the notes have no `first-commit`; Git history may not reflect their actual creation:

| Note | Assigned ID |
| --- | --- |
| `wiki/Modern Luxury/00-links.md` | `G-20200517-00` |
| `wiki/Modern Luxury/01-new-luxury-definition.md` | `G-20200517-01` |
| `wiki/Serious Games/00-Future Games.md` | `G-20200512-00` |
| `wiki/Serious Games/01-journalism-futures-gaming.md` | `G-20210310-00` |

The eight bookshelf notes all have `first-commit: 2021-01-01`; this shared date may be a placeholder and should also be reviewed.

For these posts the filename date differs from the publication date in front matter; their IDs use the latter: `2017-09-11-pivot-zu-cafes`, `2019-11-18-what-is-conversational-journalism`, `2022-01-13-hype-as-a-scale`, `2024-04-02-power-and-feasibility`, `2024-12-30-ai-and-efficiency`, `2025-07-29-ext-niemanlab2025`, and `2026-04-14-drei-ki-tipps`. Review the original dates without automatically changing established IDs.
