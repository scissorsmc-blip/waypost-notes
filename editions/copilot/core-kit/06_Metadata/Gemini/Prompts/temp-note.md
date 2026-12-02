# Temp Note (`/temp-note`)

Eliminate copy-paste friction by saving requested drafts, social posts, emails, messages, or snippets into a clean temporary Obsidian note in `00_Inbox/` formatted for one-click copying and scheduled for automatic deletion during tonight's `/daily-review`.

## Execution Sequence

1. **Identify Content & Destination Format**:
   * Locate the text to capture (usually the draft, message, or snippet just created or requested).
   * Check whether the destination expects **plain text** (social media, SMS, web forms, plain email) or **formatted Markdown / code** (Obsidian, GitHub, terminal scripts).
   * For plain-text destinations, **strip Markdown syntax** (`**bold**`, `*italic*`, `[[WikiLinks]]`) inside the copy block so stray asterisks or brackets do not paste into external apps.
   * Follow the voice and formatting preferences in `AGENTS.md`.

2. **Create a Cloud-Safe Temp Note**:
   * Save directly to `00_Inbox/YYYY-MM-DD - <Short Topic> (Temp).md` (cloud-safe filename).
   * Include lifecycle frontmatter so `/daily-review` automatically deletes it that evening (and `/midday-check` leaves it untouched):
     ```yaml
     ---
     type: scratch
     status: temp
     created: YYYY-MM-DD
     delete_after: YYYY-MM-DD
     tags:
       - temp
       - scratch
     ---
     ```
   * Wrap each copyable item in its own fenced `text` code block so Obsidian shows a one-click **Copy** button in the top-right corner.

3. **Confirm & Link**:
   * Return a clickable `[[WikiLink]]` to the temp note so the user can open and copy immediately.

---
*Follow `AGENTS.md` and `06_Metadata/Gemini/System-Prompts/Waypost Operating Rules.md`. Include `[[WikiLinks]]` to referenced notes and keep `06_Metadata/Gemini/` updated.*
