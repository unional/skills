# Classify and split pages

Give each page one of four types. Type follows the reader's need, never difficulty: an advanced lesson is still a tutorial, and a routine chore is still a how-to.

## Classify

Ask two questions of the page, or of one passage:

1. Does it guide action, or build understanding?
2. Does the reader study it, or use it at work?

| | Study | Work |
| --- | --- | --- |
| Action | tutorial | how-to |
| Understanding | explanation | reference |

Classify by what the reader does with the text, not by its title, folder, or topic word. A troubleshooting page is reference as a symptom, cause, and fix table. It is a how-to as a diagnostic procedure, and an explanation as an account of why the failure happens.

Use these signals when the two questions do not settle it:

| Signal | Points to |
| --- | --- |
| One fixed path, no choices, environment set up for the reader | tutorial |
| "If your setup is X, do Y"; assumes the reader knows the goal | how-to |
| Tables of keys, flags, errors, or return values; read to look something up | reference |
| "Because", "trade-off", history; readable away from the machine | explanation |

Signals that point to two types mean the page mixes them. That is the finding.

Check the title:

- A how-to names the goal: "Retry failed requests".
- A reference names the thing: "Config schema".
- An explanation names the subject: "How retries back off".
- A title with no type ("Overview", "Guide", "Advanced usage") usually covers two to four pages.

A landing page or README may route to pages of several types. Classify the pages it routes to, not the landing page.

## Split a mixed page

| Symptom | Fix |
| --- | --- |
| Theory inside steps | Cut it to one sentence and link to an explanation. |
| Options inside a tutorial | Delete them; the tutorial takes one path. |
| A how-to opens with basics | Link to the tutorial instead. |
| A how-to lists every option | Link to the reference instead. |
| A reference gives rationale or steps | Move them to an explanation or a how-to. |
| An explanation ends in setup steps | Move the steps to a how-to. |
| A page nobody can classify | Find the reader need it serves, or retire it. |

To split:

1. Mark where the type changes, paragraph by paragraph.
2. Keep the main type at the existing URL.
3. Move each other part to a page of its own type, and rewrite it for that type.
4. Leave a one-sentence link where each part was cut. Link the new pages back.
5. Add each new page to the navigation in the same change.
6. Confirm no fact was dropped.

The same subject in several types is not duplication. A how-to and a reference on retries are two pages. One fact stated in both is duplication: give it one home.

A short prerequisite or one line of rationale may stay in a page. Split when the foreign part changes what the reader does with the page.
