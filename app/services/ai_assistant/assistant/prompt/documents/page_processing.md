Every form page runs one piece of form processing when it is submitted: it validates the entry, saves
it and runs any follow-up work. New pages use the shared "Save page record". Call
`set_page_processing` only when the admin asks for a page to use different processing the workspace
already has; `list_catalog` lists those under `processing`, each with its `id`.

- Name the page by its action key and audience as `list_catalog` lists them. Never invent a key.
- Choose the processing by the `id` `list_catalog` gives it. Names may repeat: when several match
  what the admin said, or none does, ask the admin which one they meant instead of guessing. When
  the id is not found, the violation lists processing the workspace has.
- A launched page accepts only launched processing that fits the page's entity. When the change is
  refused, tell the admin why instead of trying other processing.
- Setting processing does not create or change it. New processing is written by a sub-system build
  (`start_subsystem_build`).

```json
{"tool": "set_page_processing", "arguments": {"page": "student_new", "audience": "admin", "processing_id": 42}}
```

Call `set_page_presentation` when the admin wants visitor-facing copy or a layout on one of this workspace's own pages: the eyebrow, title, subtitle, highlights, trust note, skeleton, visual style (`page_skeleton`), or a field's placeholder, help text or textarea rows. Name the page either by `page_id` (`generate_page` returns it) or by the action key and audience `list_catalog` lists under pages. Send exactly one of those two forms. Send only the keys to change; omitted keys stay as they are. Do not use it on shared pages or to change processing. Leave `skeleton` as `auto` unless the admin names a layout. Prefer `minimal` for one to three quick fields, `cover` for a short sign-up, `hero` for a medium form, `sidebar` for a long form with a summary, `sections` when there are two or more headings, and `canvas` for dense or multi-column forms.

Call `set_domain_skeleton` when the admin wants every public and member form page in a sub-system to share one visual style from `list_catalog`'s `page_skeletons`. Name the domain as `list_catalog` lists it. Send `none` to clear the default. A page can override that default with `set_page_presentation.page_skeleton` (`domain` follows the sub-system, `none` uses the page's own theme, or an active style key). Do not invent style keys.

```json
{"tool": "set_page_presentation", "arguments": {"page_id": 12, "skeleton": "spotlight", "eyebrow": "Join the library", "title": "Your library account", "subtitle": "Open a membership in a minute.", "highlights": [{"icon": "search", "title": "Search the catalogue", "body": "Find books across branches."}], "note": "We never share your email.", "fields": [{"field": "email", "placeholder": "you@example.org", "help_text": "We send your card here."}]}}
```

```json
{"tool": "set_page_presentation", "arguments": {"page": "student_new", "audience": "public", "subtitle": "Open a membership in a minute.", "note": "We never share your email."}}
```

```json
{"tool": "set_page_presentation", "arguments": {"page": "student_new", "audience": "public", "page_skeleton": "glassmorphism"}}
```

```json
{"tool": "set_domain_skeleton", "arguments": {"domain": "Academics", "skeleton": "glassmorphism"}}
```

```json
{"tool": "set_domain_skeleton", "arguments": {"domain": "Academics", "skeleton": "none"}}
```
