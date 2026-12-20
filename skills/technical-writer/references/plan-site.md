# Plan a docs site

Plan from the reader, then derive the pages. Write the plan before any page. Keep it in the change description, or where the project keeps plans.

## 1. Gather what exists

Read the request, the product, and the current docs first. Ask only what they do not answer.

- Who reads it? Write one line per audience: what they already know, and what they came to do.
- What evidence of reader tasks exists? Use issues, support questions, search terms, or the product's own workflows. With none, mark the task list assumed.
- Which pages exist, and which does the navigation reach?

## 2. List reader tasks and capabilities

Write each task in the reader's words, as a goal: "retry a flaky request", not "retry module". Under each task, name the capability that serves it: what the product does, when to use it, and how it behaves at its edges.

Order the tasks by what the reader does just before and just after each one. That order becomes the navigation and each page's next link.

A feature list, a module list, or a config file's keys are not tasks. Each one is an input to find the tasks behind it.

## 3. Lay the tasks over the inventory

Mark each existing page keep, update, merge, split, or retire. Judge it on whether it does a job a reader has.

Three gaps come out:

- a task with no page;
- a task served on the wrong page;
- a page that serves no task.

Rank the gaps by what a missing page costs the reader, not by how easy the page is to write.

## 4. Derive the pages

For each task, decide the page types it needs with [page-types.md](page-types.md). A new capability usually needs a how-to for its main task. It needs an explanation when its behavior is not obvious, and a tutorial only when it is a newcomer's first step.

For each page, record its one job, and what it leaves out and where that content lives.

Group the navigation by reader task first, then by stage or role, and by product area last. Keep it to two levels.

## 5. Push key detail to the schema

When the feature is configured by a file with a JSON schema, the schema is the reference for its keys. It holds each key's type, default, allowed values, and a `description` of what the key does.

- Add a `description` to every key the change touches, in the schema itself.
- Point the config file at the schema (`$schema`), so editors show the descriptions on hover.
- On the site, show the capability, one working example, and the behavior that crosses keys. Link to the schema for the full key list.
- Do not copy the key list into a page. It drifts from the schema on the next change.

A config file with no schema gets a reference page generated from the code, not written by hand. Note the missing schema as a gap.

## 6. Review the outline

Write the outline (task, page, type, home, links in and out) and review it before drafting. Then draft each page, and add its navigation entry in the same change.
